part of 'openidconnect.dart';

/// High-level client wrapper that manages discovery, persisted identity,
/// refresh handling, and auth lifecycle events.
class OpenIdConnectClient {
  /// How many times a transiently failed token refresh is retried
  /// automatically (when [autoRefresh] is enabled) before giving up. With the
  /// default delays the last retry runs about four minutes after the failure.
  static const int maxRefreshRetries = 7;

  /// Delay before the first automatic refresh retry. It doubles on every
  /// further retry (2s, 4s, 8s, ... 128s by default).
  @visibleForTesting
  static Duration refreshRetryBaseDelay = const Duration(seconds: 2);

  /// Scope automatically added when refresh-token based renewal is enabled.
  static const OFFLINE_ACCESS_SCOPE = "offline_access";

  /// Default scopes requested when none are supplied by the caller.
  static const DEFAULT_SCOPES = ["openid", "profile", "email"];

  final _eventStreamController = StreamController<AuthEvent>.broadcast();

  final String discoveryDocumentUrl;
  final String clientId;
  final String? clientSecret;
  final String? tenantId;
  final String? redirectUrl;
  final bool autoRefresh;
  final bool webUseRefreshTokens;
  final List<String> scopes;
  final List<String>? audiences;

  OpenIdConfiguration? configuration;
  Timer? _autoRenewTimer;
  OpenIdIdentity? _identity;
  int _sessionGeneration = 0;
  bool _disposed = false;
  int _refreshRetryAttempt = 0;
  Exception? _transientStartupFailure;
  OpenIdIdentity? _rotatedTokensForRevocation;
  String? _rotatedFromRefreshToken;

  /// Identifies the login [_identity] belongs to. It is stored with the
  /// identity and does not change when the tokens are refreshed.
  String? get _sessionId => _currentSessionId;
  set _sessionId(String? value) {
    _currentSessionId = value;
    if (value != null) _ownSessionIds.add(value);
  }

  String? _currentSessionId;

  /// Every login this client has held. Any other login found in storage was
  /// made by someone else and is not this client's to clear.
  final _ownSessionIds = <String>{};

  /// Refresh tokens the provider has replaced. A failed save can leave one in
  /// storage.
  final _usedRefreshTokens = <String>{};

  /// Clients that have not been disposed.
  static final _liveClients = <WeakReference<OpenIdConnectClient>>[];

  /// How long startup and refresh wait for the discovery document.
  static const _discoveryTimeout = Duration(seconds: 15);
  bool _isInitializationComplete = false;

  /// The most recently raised authentication event, if any.
  AuthEvent? currentEvent;

  OpenIdConnectClient._({
    required this.discoveryDocumentUrl,
    required this.clientId,
    this.tenantId,
    this.redirectUrl,
    this.clientSecret,
    this.autoRefresh = true,
    this.webUseRefreshTokens = true,
    this.scopes = DEFAULT_SCOPES,
    this.audiences,
  });

  /// Creates and initializes an [OpenIdConnectClient], including any pending
  /// web startup authentication state and previously persisted identity.
  ///
  /// The outcome is reported through [currentEvent]:
  ///
  /// - [AuthEventTypes.Success]: a stored identity was loaded and its access
  ///   token is usable.
  /// - [AuthEventTypes.NotLoggedIn]: there is no usable session. A stored
  ///   identity whose access token has expired is cleared when the authorization
  ///   server rejects its refresh token, or when it has no refresh token.
  /// - [AuthEventTypes.Error]: the access token has expired and refreshing it
  ///   failed for a temporary reason (see [refresh]). The stored identity is
  ///   kept, [hasTokenExpired] stays `true`, and with [autoRefresh] the refresh
  ///   is retried in the background. A retry that succeeds raises
  ///   [AuthEventTypes.Refresh] on [changes].
  ///
  /// With [autoRefresh] disabled nothing is refreshed once the access token has
  /// expired: the identity is kept and [AuthEventTypes.NotLoggedIn] is raised.
  /// The same happens when refreshing a token that is about to expire takes
  /// longer than 15 seconds.
  ///
  /// A refresh or a pending web redirect login made here waits its turn behind
  /// any login, logout or refresh already running, including in other tabs, so
  /// this method can take as long as those do.
  ///
  /// Startup and refresh do not wait out the retries for the discovery document
  /// (the web still makes up to three quick attempts at startup), so an offline
  /// device does not hold this method up. A request that hangs is abandoned
  /// after 15 seconds, which can happen twice when the stored token has expired.
  /// A request that fails while refreshing counts as a temporary refresh
  /// failure.
  ///
  /// When [redirectUrl] is set the document is also requested before the stored
  /// identity is loaded. On native platforms startup carries on if that request
  /// fails. On the web it is needed to complete a redirect login, so this method
  /// throws and leaves the stored identity untouched. A successful response
  /// without the required discovery fields, such as a captive portal page, makes
  /// it throw on every platform.
  static Future<OpenIdConnectClient> create({
    required String discoveryDocumentUrl,
    required String clientId,
    required String encryptionKey,
    String? tenantId,
    String? redirectUrl,
    String? clientSecret,
    bool autoRefresh = true,
    bool webUseRefreshTokens = true,
    List<String> scopes = DEFAULT_SCOPES,
    List<String>? audiences,
  }) async {
    await OpenIdConnect.initalizeEncryption(encryptionKey);

    final client = OpenIdConnectClient._(
      discoveryDocumentUrl: discoveryDocumentUrl,
      clientId: clientId,
      tenantId: tenantId,
      clientSecret: clientSecret,
      redirectUrl: redirectUrl,
      scopes: scopes,
      webUseRefreshTokens: webUseRefreshTokens,
      autoRefresh: autoRefresh,
      audiences: audiences,
    );

    _liveClients.add(WeakReference(client));
    try {
      await client._processStartup();
    } catch (_) {
      client.dispose();
      rethrow;
    }

    return client;
  }

  Future<void> _processStartup() async {
    if (redirectUrl != null && await _discoverAtStartup()) {
      // Only a pending redirect login waits for the lock.
      final url = await OpenIdConnect._pendingStartupUrl();
      if (url != null) {
        await _exclusive(() async {
          final response = await OpenIdConnect._completeStartup(
            url,
            clientId: clientId,
            clientSecret: clientSecret,
            configuration: configuration!,
            redirectUrl: redirectUrl!,
            scopes: scopes,
            autoRefresh: autoRefresh,
          );
          if (response != null) {
            await _completeLogin(response, beginSession: true);
          }
        });
      }
    }

    if (_identity == null) await _loadStoredIdentity();
    _isInitializationComplete = true;

    if (_identity != null) {
      if (autoRefresh && !await _setupAutoRenew(startup: true)) {
        await _finishStartupAfterFailedRefresh();
        return;
      } else if (_identity == null || hasTokenExpired) {
        // Null when another client logged the session out in the meantime.
        _raiseEvent(AuthEvent(AuthEventTypes.NotLoggedIn));
        return;
      } else {
        if (isTokenAboutToExpire) {
          try {
            final isRefreshed = await _exclusive(
              () => _refresh(raiseEvents: false, startup: true),
            ).timeout(Duration(seconds: 15));

            if (isRefreshed) {
              _raiseEvent(AuthEvent(AuthEventTypes.Success));
            } else {
              await _finishStartupAfterFailedRefresh();
            }
            return;
          } on TimeoutException {
            _raiseEvent(AuthEvent(AuthEventTypes.NotLoggedIn));
            return;
          }
        }

        _raiseEvent(AuthEvent(AuthEventTypes.Success));
      }
    } else {
      _raiseEvent(AuthEvent(AuthEventTypes.NotLoggedIn));
    }
  }

  /// Settles the identity and raises the single startup event after a refresh
  /// that failed.
  ///
  /// A still-valid identity is kept. An expired one is kept when the failure was
  /// transient (a retry is already scheduled if [autoRefresh] is enabled), and
  /// discarded otherwise so the app starts cleanly logged out.
  Future<void> _finishStartupAfterFailedRefresh() async {
    if (_identity != null && !hasTokenExpired) {
      _raiseEvent(AuthEvent(AuthEventTypes.Success));
      return;
    }

    final failure = _transientStartupFailure;
    if (_identity != null && failure != null) {
      _raiseEvent(AuthEvent(AuthEventTypes.Error, message: failure.toString()));
      return;
    }

    // Null when the identity has already been dealt with; whatever is stored
    // now is not ours to clear.
    if (_identity != null) {
      await _clearIdentityIgnoringErrors(onlyOwnTokens: true);
    }
    _raiseEvent(AuthEvent(AuthEventTypes.NotLoggedIn));
  }

  /// Returns `false` when the document could not be requested and startup can
  /// carry on without it.
  Future<bool> _discoverAtStartup() async {
    try {
      // The web cannot carry on without it, so allow for a brief failure there.
      await _verifyDiscoveryDocument(maxAttempts: kIsWeb ? 3 : 1);
      return true;
    } on Exception catch (e, stackTrace) {
      // A pending web redirect login cannot be completed without it.
      if (kIsWeb) rethrow;
      logOpenIdConnectWarning(
        'Discovery failed during startup; it is requested again when needed',
        e,
        stackTrace,
      );
      return false;
    }
  }

  /// Turned off by tests to overlap operations the way separate processes,
  /// which share storage but no lock, can.
  @visibleForTesting
  static bool lockOperations = true;

  Future<T> _exclusive<T>(Future<T> Function() operation) => lockOperations
      ? OpenIdIdentity._exclusive(tenantId, operation)
      : operation();

  /// A login still waiting its turn is given up if the client is disposed.
  Future<OpenIdIdentity> _exclusiveLogin(
    Future<OpenIdIdentity> Function() login,
  ) {
    final wasDisposed = _disposed;
    return _exclusive(() {
      if (_disposed && !wasDisposed) {
        throw StateError('The client was disposed before the login started.');
      }
      return login();
    });
  }

  Future<void> _loadStoredIdentity() => _enqueueIdentityWrite(() async {
    final identity = await OpenIdIdentity._load(tenantId: tenantId);
    if (identity == null) {
      _identity = null;
      return;
    }
    var sessionId = await OpenIdIdentity._loadSessionId(tenantId);
    if (sessionId == null) {
      // Stored by an earlier version of this package. Derived from the token so
      // that everything loading it at the same time agrees on the id.
      sessionId = base64Url.encode(
        crypto.sha256
            .convert(utf8.encode(identity.refreshToken ?? identity.accessToken))
            .bytes,
      );
      try {
        await OpenIdIdentity._saveSessionId(sessionId, tenantId);
      } on Exception catch (e, stackTrace) {
        logOpenIdConnectWarning(
          'Could not store the session id',
          e,
          stackTrace,
        );
      }
    }
    _sessionId = sessionId;
    _identity = identity;
  });

  static String _newSessionId() {
    final random = Random.secure();
    return base64Url.encode(List.generate(16, (_) => random.nextInt(256)));
  }

  void _cancelAutoRenewTimer() {
    _autoRenewTimer?.cancel();
    _autoRenewTimer = null;
  }

  /// Releases timers and closes the auth event stream.
  void dispose() {
    _disposed = true;
    _liveClients.removeWhere(
      (ref) => ref.target == null || identical(ref.target, this),
    );
    _cancelAutoRenewTimer();
    _eventStreamController.close();
  }

  /// Stream of authentication lifecycle events raised by this client.
  ///
  /// This is a broadcast stream, so multiple listeners can subscribe at the
  /// same time. Events are not buffered: listeners only receive events emitted
  /// after they subscribe. Read [currentEvent] for the latest event, including
  /// the startup `Success`, `NotLoggedIn` or `Error` raised during [create].
  Stream<AuthEvent> get changes => _eventStreamController.stream;

  /// The currently loaded identity, if any.
  ///
  /// After a transient refresh failure the identity is kept even though its
  /// access token may have expired, so a non-null value does not mean the
  /// access token is usable. Check [hasTokenExpired], or use [isLoggedIn] /
  /// [verifyToken], before sending the access token.
  OpenIdIdentity? get identity => _identity;

  /// Whether startup processing has completed.
  bool get initializationComplete => _isInitializationComplete;

  /// Whether the current access token is already expired.
  bool get hasTokenExpired =>
      _identity!.expiresAt.difference(DateTime.now().toUtc()).isNegative;

  /// Whether the current access token is close enough to expiry that it should
  /// be refreshed.
  bool get isTokenAboutToExpire {
    var refreshTime = _identity!.expiresAt.difference(DateTime.now().toUtc());
    refreshTime -= Duration(minutes: 1);
    return refreshTime.isNegative;
  }

  /// Logs in with the password grant and persists the resulting identity.
  Future<OpenIdIdentity> loginWithPassword({
    required String userName,
    required String password,
    Iterable<String>? prompts,
    Map<String, String>? additionalParameters,
  }) => _exclusiveLogin(
    () => _loginWithPassword(
      userName: userName,
      password: password,
      prompts: prompts,
      additionalParameters: additionalParameters,
    ),
  );

  Future<OpenIdIdentity> _loginWithPassword({
    required String userName,
    required String password,
    Iterable<String>? prompts,
    Map<String, String>? additionalParameters,
  }) async {
    _cancelAutoRenewTimer();

    try {
      //Make sure we have the discovery information
      await _verifyDiscoveryDocument();

      final request = PasswordAuthorizationRequest(
        configuration: configuration!,
        password: password,
        scopes: _getScopes(scopes),
        clientId: clientId,
        userName: userName,
        clientSecret: clientSecret,
        prompts: prompts,
        additionalParameters: additionalParameters,
        autoRefresh: autoRefresh,
      );

      final response = await OpenIdConnect.authorizePassword(request: request);

      //Load the idToken here
      await _completeLogin(response, beginSession: true);

      if (autoRefresh) _setupAutoRenew();

      _raiseEvent(AuthEvent(AuthEventTypes.Success));

      return _identity!;
    } on Exception catch (e, stackTrace) {
      logOpenIdConnectError('Password login failed', e, stackTrace);
      await _clearIdentityAfterFailedLogin();
      _raiseEvent(AuthEvent(AuthEventTypes.Error, message: e.toString()));
      throw AuthenticationException(e.toString());
    }
  }

  /// Logs in with the device authorization flow.
  Future<OpenIdIdentity> loginWithDeviceCode() =>
      _exclusiveLogin(_loginWithDeviceCode);

  Future<OpenIdIdentity> _loginWithDeviceCode() async {
    _cancelAutoRenewTimer();

    //Make sure we have the discovery information
    await _verifyDiscoveryDocument();

    //Get the token information and prompt for login if necessary.
    try {
      final response = await OpenIdConnect.authorizeDevice(
        request: DeviceAuthorizationRequest(
          clientId: clientId,
          scopes: _getScopes(scopes),
          audience: audiences?.join(" "),
          configuration: configuration!,
        ),
      );
      //Load the idToken here
      await _completeLogin(response, beginSession: true);

      if (autoRefresh) _setupAutoRenew();

      _raiseEvent(AuthEvent(AuthEventTypes.Success));
      return _identity!;
    } on Exception catch (e, stackTrace) {
      logOpenIdConnectError('Device-code login failed', e, stackTrace);
      await _clearIdentityAfterFailedLogin();
      _raiseEvent(AuthEvent(AuthEventTypes.Error, message: e.toString()));
      throw AuthenticationException(e.toString());
    }
  }

  /// Starts an interactive login flow and persists the resulting identity.
  Future<OpenIdIdentity> loginInteractive({
    required BuildContext context,
    required String title,
    String? userNameHint,
    Map<String, String>? additionalParameters,
    Iterable<String>? prompts,
    bool useWebPopup = true,
    int popupWidth = 640,
    int popupHeight = 600,
  }) => _exclusiveLogin(
    () => _loginInteractive(
      context: context,
      title: title,
      userNameHint: userNameHint,
      additionalParameters: additionalParameters,
      prompts: prompts,
      useWebPopup: useWebPopup,
      popupWidth: popupWidth,
      popupHeight: popupHeight,
    ),
  );

  Future<OpenIdIdentity> _loginInteractive({
    required BuildContext context,
    required String title,
    String? userNameHint,
    Map<String, String>? additionalParameters,
    Iterable<String>? prompts,
    required bool useWebPopup,
    required int popupWidth,
    required int popupHeight,
  }) async {
    if (redirectUrl == null) {
      throw StateError(
        "When using login interactive, you must create the client with a redirect url.",
      );
    }

    _cancelAutoRenewTimer();

    //Make sure we have the discovery information
    await _verifyDiscoveryDocument();

    //Get the token information and prompt for login if necessary.
    try {
      final request = await InteractiveAuthorizationRequest.create(
        configuration: configuration!,
        clientId: clientId,
        redirectUrl: redirectUrl!,
        clientSecret: clientSecret,
        loginHint: userNameHint,
        additionalParameters: additionalParameters,
        scopes: _getScopes(scopes),
        autoRefresh: autoRefresh,
        prompts: prompts,
        useWebPopup: useWebPopup,
        popupHeight: popupHeight,
        popupWidth: popupWidth,
      );

      if (!context.mounted) throw StateError(ERROR_USER_CLOSED);

      final response = await OpenIdConnect.authorizeInteractive(
        context: context,
        title: title,
        request: request,
      );

      if (response == null) {
        // Nothing changed, so a user already signed in keeps being refreshed.
        if (autoRefresh && _identity != null) unawaited(_setupAutoRenew());
        throw StateError(ERROR_USER_CLOSED);
      }

      //Load the idToken here
      await _completeLogin(response, beginSession: true);

      if (autoRefresh) _setupAutoRenew();

      _raiseEvent(AuthEvent(AuthEventTypes.Success));

      return _identity!;
    } on Exception catch (e, stackTrace) {
      logOpenIdConnectError('Interactive login failed', e, stackTrace);
      await _clearIdentityAfterFailedLogin();
      _raiseEvent(AuthEvent(AuthEventTypes.Error, message: e.toString()));
      throw AuthenticationException(e.toString());
    }
  }

  /// Revokes tokens for the current or supplied identity, then clears local
  /// state for that same session.
  ///
  /// Pass [identity] to revoke a previously captured snapshot after
  /// [clearIdentity], or while a newer login is in progress. When omitted, the
  /// currently loaded identity is snapshotted at call time.
  ///
  /// Local identity is cleared only when it still belongs to the session that
  /// started this logout. Remote logout/revocation failures are logged and
  /// returned as [LogoutStatus.remoteFailure] instead of blocking local
  /// cleanup. RFC 7009 `unsupported_token_type` is treated as a successful
  /// skip for that token.
  Future<LogoutResult> logout({OpenIdIdentity? identity}) {
    final ownedSessionId = _sessionIdOf(identity);
    return _exclusive(() => _logout(identity, ownedSessionId));
  }

  Future<LogoutResult> _logout(
    OpenIdIdentity? identity,
    String? ownedSessionId,
  ) async {
    final sessionId = ownedSessionId ?? _sessionId;
    final ownedAtCall = ownedSessionId != null;
    final snapshot = _identitySnapshot(identity);
    if (snapshot == null) {
      const result = LogoutResult(
        status: LogoutStatus.skipped,
        message: 'Logout skipped because no identity is loaded.',
      );
      openIdConnectLogger.i(result.message);
      return result;
    }

    final shouldClearLocal = ownedAtCall || _shouldClearIdentity(snapshot);
    // Not the timer of a login made since this one was asked to be logged out.
    if (shouldClearLocal && sessionId == _sessionId) {
      _cancelAutoRenewTimer();
    }

    return _completeLogout(
      sessionId: sessionId,
      snapshot: snapshot,
      shouldClearLocal: shouldClearLocal,
      remoteLogout: () async {
        await _verifyDiscoveryDocument();
        await _revokeTokens(identity: snapshot);
        return null;
      },
    );
  }

  /// Performs RP-initiated logout when supported, while also revoking tokens
  /// and clearing persisted identity state for that session.
  ///
  /// Pass [identity] to use a previously captured snapshot. When omitted, the
  /// currently loaded identity is snapshotted at call time.
  ///
  /// Local identity is cleared only when it still belongs to the session that
  /// started this logout. Remote logout/revocation failures are logged and
  /// returned as [LogoutStatus.remoteFailure] instead of blocking local
  /// cleanup. RFC 7009 `unsupported_token_type` is treated as a successful
  /// skip for that token.
  Future<LogoutResult> logoutInteractive({
    required BuildContext context,
    required String title,
    OpenIdIdentity? identity,
    String? userNameHint,
    Map<String, String>? additionalParameters,
    Iterable<String>? prompts,
    bool useWebPopup = true,
    int popupWidth = 640,
    int popupHeight = 600,
    String? postLogoutRedirectUri,
    bool useBasicAuth = true,
  }) {
    final ownedSessionId = _sessionIdOf(identity);
    return _exclusive(
      () => _logoutInteractive(
        context: context,
        title: title,
        identity: identity,
        ownedSessionId: ownedSessionId,
        userNameHint: userNameHint,
        additionalParameters: additionalParameters,
        prompts: prompts,
        useWebPopup: useWebPopup,
        popupWidth: popupWidth,
        popupHeight: popupHeight,
        postLogoutRedirectUri: postLogoutRedirectUri,
        useBasicAuth: useBasicAuth,
      ),
    );
  }

  Future<LogoutResult> _logoutInteractive({
    required BuildContext context,
    required String title,
    required OpenIdIdentity? identity,
    required String? ownedSessionId,
    String? userNameHint,
    Map<String, String>? additionalParameters,
    Iterable<String>? prompts,
    required bool useWebPopup,
    required int popupWidth,
    required int popupHeight,
    String? postLogoutRedirectUri,
    required bool useBasicAuth,
  }) async {
    final sessionId = ownedSessionId ?? _sessionId;
    final ownedAtCall = ownedSessionId != null;
    final snapshot = _identitySnapshot(identity);
    if (snapshot == null) {
      const result = LogoutResult(
        status: LogoutStatus.skipped,
        message: 'Interactive logout skipped because no identity is loaded.',
      );
      openIdConnectLogger.i(result.message);
      return result;
    }

    final shouldClearLocal = ownedAtCall || _shouldClearIdentity(snapshot);
    // Not the timer of a login made since this one was asked to be logged out.
    if (shouldClearLocal && sessionId == _sessionId) {
      _cancelAutoRenewTimer();
    }

    return _completeLogout(
      sessionId: sessionId,
      snapshot: snapshot,
      shouldClearLocal: shouldClearLocal,
      remoteLogout: () async {
        await _verifyDiscoveryDocument();
        final endSession = configuration?.endSessionEndpoint;

        if (endSession == null) {
          openIdConnectLogger.i(
            'Provider does not advertise an end-session endpoint; revoking tokens locally.',
          );
          await _revokeTokens(identity: snapshot, useBasicAuth: useBasicAuth);
          return null;
        }

        final request = InteractiveLogoutRequest(
          configuration: configuration!,
          postLogoutRedirectUrl:
              postLogoutRedirectUri ??
              redirectUrl ??
              (throw StateError(
                'When using logout interactive, you must provide a postLogoutRedirectUri or create the client with a redirect url.',
              )),
          useWebPopup: useWebPopup,
          popupHeight: popupHeight,
          popupWidth: popupWidth,
          idToken: snapshot.idToken,
        );

        if (!context.mounted) {
          throw StateError(
            'Interactive logout aborted because the calling context is no longer mounted.',
          );
        }

        if (kIsWeb) {
          final response = await OpenIdConnect.logoutInteractive(
            context: context,
            title: title,
            request: request,
          );
          await _revokeTokens(identity: snapshot, useBasicAuth: useBasicAuth);
          // The popup was closed or blocked, so the provider may still have a
          // session.
          if (response == null) throw StateError(ERROR_USER_CLOSED);
          return response;
        }

        await _revokeTokens(identity: snapshot, useBasicAuth: useBasicAuth);
        if (!context.mounted) {
          throw StateError(
            'Interactive logout aborted after token revocation because the calling context is no longer mounted.',
          );
        }

        return OpenIdConnect.logoutInteractive(
          context: context,
          title: title,
          request: request,
        );
      },
    );
  }

  Future<LogoutResult> _completeLogout({
    required String? sessionId,
    required OpenIdIdentity snapshot,
    required bool shouldClearLocal,
    required Future<String?> Function() remoteLogout,
  }) async {
    String? redirectUrl;
    Object? remoteError;
    var didClearLocal = false;

    try {
      if (shouldClearLocal) {
        _raiseEvent(AuthEvent(AuthEventTypes.LoggingOut));
      }
      redirectUrl = await remoteLogout();
    } on Object catch (e, stackTrace) {
      remoteError = e;
      logOpenIdConnectError(
        'Remote logout or token revocation failed; continuing with local cleanup',
        e,
        stackTrace,
      );
      _raiseEvent(
        AuthEvent(
          AuthEventTypes.Error,
          message:
              'Remote logout or token revocation failed; local identity will still be cleared: ${e.toString()}',
        ),
      );
    } finally {
      if (shouldClearLocal) {
        final (:cleared, :refreshedElsewhere) = await _endLogin(
          sessionId,
          snapshot,
        );
        didClearLocal = cleared;
        // Not when a newer login has already taken the old one's place.
        if (didClearLocal && _identity == null) {
          _raiseEvent(AuthEvent(AuthEventTypes.NotLoggedIn));
        }
        await _revokeQuietly(refreshedElsewhere);
      }
    }

    if (remoteError != null) {
      return LogoutResult(
        status: LogoutStatus.remoteFailure,
        message: didClearLocal
            ? 'Local identity was cleared, but remote logout or token revocation failed: $remoteError'
            : 'Remote logout or token revocation failed: $remoteError',
        redirectUrl: redirectUrl,
      );
    }

    return LogoutResult(
      status: LogoutStatus.success,
      message: redirectUrl == null
          ? (didClearLocal
                ? 'Logout completed and local identity was cleared.'
                : 'Logout completed.')
          : (didClearLocal
                ? 'Logout completed and local identity was cleared with redirect: $redirectUrl'
                : 'Logout completed with redirect: $redirectUrl'),
      redirectUrl: redirectUrl,
    );
  }

  /// Revokes the refresh token when available, otherwise the access token,
  /// using RFC 7009 token types only.
  ///
  /// Pass [identity] to revoke a snapshot after local identity has been
  /// cleared. ID tokens are never sent to the revocation endpoint. When the
  /// authorization server returns `unsupported_token_type`, revocation of that
  /// token is treated as successful.
  Future<void> revokeTokens({
    OpenIdIdentity? identity,
    bool useBasicAuth = true,
  }) => _exclusive(
    () => _revokeTokens(identity: identity, useBasicAuth: useBasicAuth),
  );

  Future<void> _revokeTokens({
    OpenIdIdentity? identity,
    bool useBasicAuth = true,
  }) async {
    final snapshot = _identitySnapshot(identity);
    if (snapshot == null) return;
    if (_shouldClearIdentity(snapshot)) {
      _cancelAutoRenewTimer();
    }

    try {
      await _verifyDiscoveryDocument();

      final revocable = _revocableToken(snapshot);
      if (revocable == null) {
        openIdConnectLogger.i(
          'Token revocation skipped because no refresh or access token is available.',
        );
        return;
      }

      await OpenIdConnect.revokeToken(
        request: RevokeTokenRequest(
          clientId: clientId,
          clientSecret: clientSecret,
          configuration: configuration!,
          token: revocable.token,
          tokenType: revocable.type,
        ),
        useBasicAuth: useBasicAuth,
      );
    } on Exception catch (e, stackTrace) {
      logOpenIdConnectError('Token revocation failed', e, stackTrace);
      _raiseEvent(AuthEvent(AuthEventTypes.Error, message: e.toString()));
      rethrow;
    }
  }

  /// Returns whether the client is currently logged in, refreshing first when
  /// necessary and enabled.
  FutureOr<bool> isLoggedIn() async {
    if (!_isInitializationComplete) {
      throw StateError(
        'You must call processStartupAuthentication before using this library.',
      );
    }

    if (_identity == null) return false;

    if (!isTokenAboutToExpire) return true;

    if (autoRefresh) await refresh();

    // refresh() may have cleared the identity (rejected refresh token).
    return _identity != null && !hasTokenExpired;
  }

  /// Raises an explicit error event on the auth event stream.
  void reportError(String errorMessage) {
    currentEvent = AuthEvent(AuthEventTypes.Error, message: errorMessage);

    _eventStreamController.add(currentEvent!);
  }

  /// Ensures authentication is valid before executing a batch of asynchronous
  /// requests.
  Future<void> sendRequests<T>(Iterable<Future<T>> Function() requests) async {
    if ((_identity == null || isTokenAboutToExpire) &&
        (!autoRefresh || !await refresh(raiseEvents: true))) {
      throw AuthenticationException();
    }

    await Future.wait(requests());
  }

  /// Verifies that the current token is still usable, refreshing when needed.
  FutureOr<bool> verifyToken() async {
    if (_identity == null) return false;

    if (isTokenAboutToExpire && !await refresh(raiseEvents: true)) return false;

    return true;
  }

  /// Refreshes the current identity using the stored refresh token.
  ///
  /// Returns `false` when refresh is not possible or fails.
  ///
  /// The stored identity is cleared (raising [AuthEventTypes.NotLoggedIn]) only
  /// when the access token has expired and the authorization server rejects the
  /// refresh token: a 401, or a 400 carrying an OAuth error such as
  /// `invalid_grant`. Any other failure (network errors, timeouts, 5xx, 429,
  /// unparseable bodies, a 400 without an OAuth error) keeps the identity and
  /// refresh token and raises [AuthEventTypes.Error]. When [autoRefresh] is
  /// enabled, such transient failures are retried automatically up to
  /// [maxRefreshRetries] times with exponential backoff (2s, 4s, 8s, ... 128s).
  Future<bool> refresh({bool raiseEvents = true}) =>
      _exclusive(() => _refresh(raiseEvents: raiseEvents));

  /// Takes up newer tokens another client stored for this login, since the
  /// refresh token held here may already be used up.
  Future<void> _adoptStoredTokens() => _enqueueIdentityWrite(() async {
    if (_identity == null) return;
    final stored = await OpenIdIdentity._load(
      tenantId: tenantId,
      clearIfUnreadable: false,
    );
    if (stored == null || _usedRefreshTokens.contains(stored.refreshToken)) {
      return;
    }
    // With the same refresh token, only a later access token is newer.
    if (stored.refreshToken == _identity!.refreshToken &&
        !stored.expiresAt.isAfter(_identity!.expiresAt)) {
      return;
    }
    if (await OpenIdIdentity._loadSessionId(tenantId) != _sessionId) return;
    _identity = stored;
  });

  Future<bool> _refresh({
    bool raiseEvents = true,
    bool startup = false,
    bool retry = false,
  }) async {
    if (!webUseRefreshTokens) {
      //Web has a special case where it will use a hidden iframe. This just returns true because the iframe does it.
      //In this case we simply load from storage because the web implementation just stores the new values in storage for us.
      await _loadStoredIdentity();
      return true;
    }

    if (_disposed) return false;

    final generation = _sessionGeneration;
    final sessionId = _sessionId;
    var refreshTokenSent = false;
    try {
      _cancelAutoRenewTimer();
      if (!retry && !startup) _refreshRetryAttempt = 0;
      await _adoptStoredTokens();
      final refreshToken = _identity?.refreshToken;
      final idToken = _identity?.idToken;
      if (refreshToken == null || refreshToken.isEmpty || idToken == null) {
        return false;
      }
      try {
        await _verifyDiscoveryDocument(maxAttempts: 1);
      } on ArgumentError catch (e) {
        // Not a discovery document, e.g. a captive portal page. Handle it as a
        // transient failure like any other unusable response.
        throw FormatException(e.message.toString());
      }
      if (_disposed || _sessionGeneration != generation) {
        return false;
      }

      refreshTokenSent = true;
      final response = await OpenIdConnect.refreshToken(
        request: RefreshRequest(
          clientId: clientId,
          clientSecret: clientSecret,
          scopes: _getScopes(scopes),
          refreshToken: refreshToken,
          currentIdToken: idToken,
          configuration: configuration!,
        ),
      );

      final rotated = OpenIdIdentity.fromAuthorizationResponse(response);
      _rotatedFromRefreshToken = refreshToken;
      if (rotated.refreshToken != null &&
          rotated.refreshToken != refreshToken) {
        _usedRefreshTokens.add(refreshToken);
      }
      _rotatedTokensForRevocation = rotated;
      if (_sessionGeneration != generation) {
        await _revokeIfLoggedOut(rotated, refreshToken, sessionId);
        return false;
      }

      // Another client may have stored a newer login in the meantime; leave that
      // one alone. After dispose() the rotated tokens must still be saved,
      // because the old refresh token may be used up, but only over the tokens
      // that were refreshed.
      final previousAccessToken = _identity?.accessToken;
      final saved = await _completeLogin(
        response,
        onlyIf: () async {
          final stored = await OpenIdIdentity._load(tenantId: tenantId);
          if (_disposed) {
            return stored?.refreshToken == refreshToken &&
                stored?.accessToken == previousAccessToken;
          }
          if (stored == null) return true;
          final storedSessionId = await OpenIdIdentity._loadSessionId(tenantId);
          return storedSessionId == null || storedSessionId == _sessionId;
        },
      );
      if (!saved && _sessionGeneration == generation) {
        // A disposed client keeps what it has, so that a logout still in flight
        // can recognise its own login.
        if (!_disposed) {
          _sessionGeneration++;
          _identity = null;
          if (!startup) _raiseEvent(AuthEvent(AuthEventTypes.NotLoggedIn));
        }
        await _revokeIfLoggedOut(rotated, refreshToken, sessionId);
        return false;
      }

      if (_sessionGeneration != generation || _identity == null) {
        await _revokeIfLoggedOut(rotated, refreshToken, sessionId);
        return false;
      }

      _refreshRetryAttempt = 0;

      if (autoRefresh && !_disposed) {
        var refreshTime = _identity!.expiresAt.difference(
          DateTime.now().toUtc(),
        );
        refreshTime -= Duration(minutes: 1);

        _autoRenewTimer = Timer(refreshTime, refresh);
      }

      if (raiseEvents) _raiseEvent(AuthEvent(AuthEventTypes.Refresh));

      return true;
    } on Exception catch (e, stackTrace) {
      // A logout, new login or dispose() happened while this refresh was in
      // flight; the failure belongs to a session that no longer exists, so
      // leave the current one (possibly another client's) alone.
      if (_disposed || _sessionGeneration != generation) {
        return false;
      }

      // A 401 or 400 for the discovery document says nothing about the refresh
      // token.
      final rejected = refreshTokenSent && _isRefreshTokenRejection(e);
      final expired = identity == null || hasTokenExpired;

      if (startup) {
        // Startup raises its own single event, see
        // _finishStartupAfterFailedRefresh. The same rule as below applies: an
        // expired identity is discarded only when the server rejected it.
        logOpenIdConnectWarning(
          'Token refresh failed during startup',
          e,
          stackTrace,
        );
        if (!rejected) {
          _transientStartupFailure = e;
          _scheduleRefreshRetry();
        } else if (expired) {
          await _clearIdentityIgnoringErrors(onlyOwnTokens: true);
        }
        return false;
      }

      // Keep the identity and raise an error event (the app decides whether to
      // route to login) when either:
      //  - the access token has not expired yet, so the identity is still
      //    usable whatever the failure was; or
      //  - the failure says nothing about the refresh token - a refused
      //    connection, timeout, 5xx, 429, or a body we cannot interpret. Only
      //    an authorization server rejection (see _isRefreshTokenRejection)
      //    means the user must sign in again. Transient failures are retried
      //    with exponential backoff.
      if (!expired || !rejected) {
        logOpenIdConnectWarning(
          'Token refresh failed; keeping the local identity (not a refresh '
          'token rejection, or the access token has not expired)',
          e,
          stackTrace,
        );
        _raiseEvent(AuthEvent(AuthEventTypes.Error, message: e.toString()));
        if (!rejected) _scheduleRefreshRetry();
        return false;
      }

      // The server rejected the refresh token, so the user must log in again.
      logOpenIdConnectError(
        'Token refresh was rejected and the identity has expired; clearing local identity',
        e,
        stackTrace,
      );
      await _clearIdentityIgnoringErrors(onlyOwnTokens: true);
      _raiseEvent(AuthEvent(AuthEventTypes.NotLoggedIn, message: e.toString()));
      return false;
    }
  }

  static final _oauthErrorCode = RegExp(r'^[a-z][a-z0-9_]*$');

  /// OAuth error codes a server may return with a 400 to say "try again
  /// later" rather than "this request is wrong".
  static const _transientOAuthErrors = <String>{
    'temporarily_unavailable',
    'server_error',
  };

  /// Whether the authorization server definitively refused the refresh request
  /// (as opposed to being unreachable or failing).
  ///
  /// - 401 is always a rejection: the credentials are not authorized.
  /// - 400 is a rejection only when the body carries an OAuth error code
  ///   (RFC 6749 §5.2: `invalid_grant`, `invalid_client`, `invalid_scope`, ...
  ///   or OIDC codes such as `interaction_required`), because that means the
  ///   server understood the request and refused it. A 400 without one (a
  ///   proxy or WAF page, plain text) cannot be attributed to the refresh
  ///   token, and `temporarily_unavailable` / `server_error` are explicitly
  ///   "try again".
  /// - Everything else (5xx, 429, 408, network and parse errors) is transient.
  static bool _isRefreshTokenRejection(Exception e) {
    if (e is! _HttpStatusResponseException) return false;
    switch (e.statusCode) {
      case 401:
        return true;
      case 400:
        final error = e.error;
        return error != null &&
            _oauthErrorCode.hasMatch(error) &&
            !_transientOAuthErrors.contains(error);
      default:
        return false;
    }
  }

  /// Schedules the next automatic refresh attempt after a transient failure,
  /// with exponential backoff, until [maxRefreshRetries] is exhausted.
  void _scheduleRefreshRetry() {
    if (_disposed || !autoRefresh || _identity == null) return;
    if (_refreshRetryAttempt >= maxRefreshRetries) {
      logOpenIdConnectWarning(
        'Giving up automatic token refresh retries after $maxRefreshRetries '
        'attempts; the next refresh() call will try again',
      );
      return;
    }
    final delay = refreshRetryBaseDelay * (1 << _refreshRetryAttempt);
    _refreshRetryAttempt++;
    _cancelAutoRenewTimer();
    _autoRenewTimer = Timer(
      delay,
      () => _exclusive(() => _refresh(retry: true)),
    );
  }

  /// Clears the persisted identity from storage and memory. A newer login that
  /// another client stored is left alone.
  ///
  /// Increments the session generation so an in-flight [logout] for the
  /// previous identity will not clear a later login.
  Future<void> clearIdentity() => _exclusive(_clearCurrentIdentity);

  /// Removes a logged out login from this client, from shared storage and from
  /// other clients. It goes by the login, not by what this client holds now, so
  /// a newer login is left alone however long the logout took.
  ///
  /// [revoked] holds the tokens the logout revoked. If storage held a different
  /// refresh token for the same login, it is returned as `refreshedElsewhere`.
  Future<({bool cleared, String? refreshedElsewhere})> _endLogin(
    String? sessionId,
    OpenIdIdentity revoked,
  ) async {
    var cleared = false;
    String? refreshedElsewhere;
    try {
      await _enqueueIdentityWrite(() async {
        if (_sessionId == sessionId && _identity != null) {
          _sessionGeneration++;
          _cancelAutoRenewTimer();
          _identity = null;
          cleared = true;
        }
        _dropFromOtherClients(sessionId);
        await _markEnded(sessionId);

        OpenIdIdentity? stored;
        try {
          stored = await OpenIdIdentity._load(tenantId: tenantId);
          if (stored != null) {
            final storedId = await OpenIdIdentity._loadSessionId(tenantId);
            final ownLogin = storedId == null
                ? _sameSessionTokens(revoked, stored)
                : storedId == sessionId;
            if (!ownLogin) return;
          }
        } on Exception catch (e, stackTrace) {
          // Unable to tell whose it is: a logout must not leave it behind.
          logOpenIdConnectWarning(
            'Could not read the stored identity during logout',
            e,
            stackTrace,
          );
        }
        if (stored != null) {
          cleared = true;
          if (stored.refreshToken != revoked.refreshToken) {
            refreshedElsewhere = stored.refreshToken;
          }
        }
        await OpenIdIdentity._clear(tenantId: tenantId);
      });
    } on Exception catch (e, stackTrace) {
      logOpenIdConnectWarning(
        'Best-effort identity cleanup failed; discarding in-memory identity',
        e,
        stackTrace,
      );
    }
    return (cleared: cleared, refreshedElsewhere: refreshedElsewhere);
  }

  /// Records the logout in storage, where other tabs and isolates see it.
  Future<void> _markEnded(String? sessionId) async {
    if (sessionId == null) return;
    try {
      await OpenIdIdentity._markEnded(sessionId, tenantId);
    } on Exception catch (e, stackTrace) {
      logOpenIdConnectWarning('Could not record the logout', e, stackTrace);
    }
  }

  /// Revokes a refresh token that arrived after its login was logged out,
  /// instead of just discarding it.
  Future<void> _revokeIfLoggedOut(
    OpenIdIdentity refreshed,
    String usedToken,
    String? sessionId,
  ) async {
    final token = refreshed.refreshToken;
    if (sessionId == null || token == null || token == usedToken) return;
    try {
      final ended = await _enqueueIdentityWrite(
        () => OpenIdIdentity._isEnded(sessionId, tenantId),
      );
      if (!ended) return;
    } on Exception catch (e, stackTrace) {
      logOpenIdConnectWarning('Could not check for a logout', e, stackTrace);
      return;
    }
    await _revokeQuietly(token);
  }

  /// Revokes a refresh token of a logged out login. Best effort. A token
  /// another client refreshed is not the one the logout revoked.
  Future<void> _revokeQuietly(String? token) async {
    // Without a configuration the logout could not reach the provider anyway.
    if (token == null || configuration == null) return;
    try {
      await OpenIdConnect.revokeToken(
        request: RevokeTokenRequest(
          clientId: clientId,
          clientSecret: clientSecret,
          configuration: configuration!,
          token: token,
          tokenType: TokenType.refreshToken,
        ),
      );
    } on Object catch (e, stackTrace) {
      logOpenIdConnectWarning(
        'Could not revoke a refresh token of a logged out session',
        e,
        stackTrace,
      );
    }
  }

  /// Clears the identity from memory and storage.
  ///
  /// A login this client never held is left in storage: someone else made it.
  ///
  /// [onlyOwnTokens] is for tokens that were rejected or are unusable, which
  /// says nothing about tokens another client stored: those are left alone, and
  /// so are other clients. Otherwise this login is logged out: other clients
  /// holding it drop it.
  Future<bool> _clearCurrentIdentity({bool onlyOwnTokens = false}) async {
    final cleared = _identity;
    final sessionId = _sessionId;
    final generation = _identity == null
        ? _sessionGeneration
        : ++_sessionGeneration;
    if (_identity != null) {
      _cancelAutoRenewTimer();
      _identity = null;
    }
    await _enqueueIdentityWrite(() async {
      if (_sessionGeneration != generation || _identity != null) return;
      if (onlyOwnTokens) {
        if (cleared == null) return;
        final stored = await OpenIdIdentity._load(tenantId: tenantId);
        if (stored != null && !_sameSessionTokens(cleared, stored)) return;
      } else {
        final storedId = await _storedLoginId();
        final anothers = storedId != null && !_ownSessionIds.contains(storedId);
        // The login is logged out even if this client had already dropped it.
        for (final id in {sessionId, if (!anothers) storedId}) {
          await _markEnded(id);
          _dropFromOtherClients(id);
        }
        if (anothers) return;
      }
      await OpenIdIdentity._clear(tenantId: tenantId);
    });
    return _sessionGeneration == generation && _identity == null;
  }

  /// Makes other clients on the same storage forget a logged out session, so
  /// that they cannot store it again.
  void _dropFromOtherClients(String? sessionId) {
    if (sessionId == null) return;
    for (final ref in [..._liveClients]) {
      final other = ref.target;
      if (other == null ||
          identical(other, this) ||
          other._storageNamespace != _storageNamespace ||
          other._sessionId != sessionId ||
          other._identity == null) {
        continue;
      }
      other._sessionGeneration++;
      other._cancelAutoRenewTimer();
      other._identity = null;
      other._raiseEvent(AuthEvent(AuthEventTypes.NotLoggedIn));
    }
  }

  String get _storageNamespace => tenantId ?? '';

  /// The session id of the stored login, or null when there is no complete
  /// login stored or it cannot be told, in which case clearing goes ahead.
  Future<String?> _storedLoginId() async {
    try {
      if (await OpenIdIdentity._load(tenantId: tenantId) == null) return null;
      return await OpenIdIdentity._loadSessionId(tenantId);
    } on Exception catch (e, stackTrace) {
      logOpenIdConnectWarning('Could not read the session id', e, stackTrace);
      return null;
    }
  }

  /// Discards the identity after a failed login, unless the client was disposed
  /// while the login was running: the stored identity may then belong to a newer
  /// client. A client that holds no identity has nothing to discard, and what is
  /// stored may be a newer login of the session it dropped.
  Future<void> _clearIdentityAfterFailedLogin() async {
    if (_disposed || _identity == null) return;
    await _clearIdentityIgnoringErrors();
  }

  Future<bool> _clearIdentityIgnoringErrors({
    bool onlyOwnTokens = false,
  }) async {
    try {
      return await _clearCurrentIdentity(onlyOwnTokens: onlyOwnTokens);
    } on Exception catch (e, stackTrace) {
      logOpenIdConnectWarning(
        'Best-effort identity cleanup failed; discarding in-memory identity',
        e,
        stackTrace,
      );
      return _identity == null;
    }
  }

  void _raiseEvent(AuthEvent evt) {
    currentEvent = evt;
    if (_disposed) return;
    _eventStreamController.sink.add(evt);
  }

  /// Returns `false` when the identity was not saved because the session has
  /// moved on or [onlyIf] refused.
  Future<bool> _completeLogin(
    AuthorizationResponse response, {
    bool beginSession = false,
    Future<bool> Function()? onlyIf,
  }) async {
    final identity = OpenIdIdentity.fromAuthorizationResponse(response);
    if (beginSession) {
      _sessionGeneration++;
    }
    final generation = _sessionGeneration;
    final sessionId = beginSession || _sessionId == null
        ? _newSessionId()
        : _sessionId!;
    _sessionId = sessionId;
    _identity = identity;
    return _enqueueIdentityWrite(() async {
      if (_sessionGeneration != generation) return false;
      if (beginSession) {
        // Should saving fail part way, the mixed tokens must not pass for the
        // previous login.
        await OpenIdIdentity._removeSessionId(tenantId);
      } else if (await OpenIdIdentity._isEnded(sessionId, tenantId)) {
        return false;
      }
      if (onlyIf != null && !await onlyIf()) return false;
      await identity._save(tenantId: tenantId);
      await OpenIdIdentity._saveSessionId(sessionId, tenantId);
      return true;
    });
  }

  /// The session [identity] belongs to if this client holds it when asked to
  /// log it out. A refresh queued ahead of the logout changes the tokens.
  String? _sessionIdOf(OpenIdIdentity? identity) =>
      identity != null && _shouldClearIdentity(identity) ? _sessionId : null;

  /// Tokens to revoke for [identity], or for the current session when omitted.
  /// A refresh may have replaced the ones in an explicit snapshot.
  OpenIdIdentity? _identitySnapshot(OpenIdIdentity? identity) {
    final captured = identity ?? _identity;
    if (captured == null) return null;
    return _rotatedTokensFor(captured) ?? captured;
  }

  OpenIdIdentity? _rotatedTokensFor(OpenIdIdentity snapshot) {
    final from = _rotatedFromRefreshToken;
    final rotated = _rotatedTokensForRevocation;
    if (from == null || rotated == null) return null;
    if (snapshot.refreshToken != from) return null;
    return rotated;
  }

  Future<T> _enqueueIdentityWrite<T>(Future<T> Function() write) =>
      withStorageLock('openidconnect-storage-$_storageNamespace', write);

  bool _shouldClearIdentity(OpenIdIdentity snapshot) {
    final current = _identity;
    if (current == null) return false;
    return _sameSessionTokens(current, snapshot);
  }

  bool _sameSessionTokens(OpenIdIdentity current, OpenIdIdentity snapshot) {
    final snapshotRefresh = snapshot.refreshToken;
    final currentRefresh = current.refreshToken;
    if (snapshotRefresh != null &&
        snapshotRefresh.isNotEmpty &&
        currentRefresh != null &&
        currentRefresh.isNotEmpty) {
      return currentRefresh == snapshotRefresh;
    }
    return current.accessToken == snapshot.accessToken;
  }

  ({String token, TokenType type})? _revocableToken(OpenIdIdentity snapshot) {
    final refreshToken = snapshot.refreshToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      return (token: refreshToken, type: TokenType.refreshToken);
    }
    if (snapshot.accessToken.isNotEmpty) {
      return (token: snapshot.accessToken, type: TokenType.accessToken);
    }
    return null;
  }

  Future<bool> _setupAutoRenew({bool startup = false}) async {
    _cancelAutoRenewTimer();

    if (isTokenAboutToExpire) {
      return await _exclusive(
        () => _refresh(raiseEvents: false, startup: startup),
      ); //This will set the timer itself.
    } else {
      var refreshTime = _identity!.expiresAt.difference(DateTime.now().toUtc());

      refreshTime -= Duration(minutes: 1);

      _autoRenewTimer = Timer(refreshTime, refresh);
      return true;
    }
  }

  /// Startup and refresh limit [maxAttempts] so as not to wait out the HTTP
  /// retries: the client schedules its own.
  Future<void> _verifyDiscoveryDocument({int? maxAttempts}) async {
    if (configuration != null) return;

    // Always with a time limit: this runs while the operation lock is held.
    configuration = await OpenIdConnect._getConfiguration(
      discoveryDocumentUrl,
      maxAttempts: maxAttempts ?? 8,
      timeout: _discoveryTimeout,
    );
  }

  ///Gets the proper scopes and adds offline access if the user has it specified in the configuration for the client.
  Iterable<String> _getScopes(Iterable<String> scopes) {
    if (autoRefresh && !scopes.contains(OFFLINE_ACCESS_SCOPE)) {
      return [OFFLINE_ACCESS_SCOPE, ...scopes];
    }
    return scopes;
  }
}
