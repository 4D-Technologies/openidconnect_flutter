part of '../../openidconnect.dart';

/// Represents a persisted OpenID Connect identity and its decoded ID token
/// claims.
class OpenIdIdentity extends AuthorizationResponse {
  static const String _AUTHENTICATION_TOKEN_KEY = "ACCESS_TOKEN";
  static const String _ID_TOKEN_KEY = "ID_TOKEN";
  static const String _REFRESH_TOKEN_KEY = "REFRESH_TOKEN";
  static const String _TOKEN_TYPE_KEY = "TOKEN_TYPE";
  static const String _EXPIRES_ON_KEY = "EXPIRES_ON";
  static const String _STATE_KEY = "STATE";
  static const String _SESSION_ID_KEY = "SESSION_ID";
  static const String _ENDED_SESSIONS_KEY = "ENDED_SESSIONS";

  /// How many logged out session ids are remembered.
  static const int _endedSessionsKept = 20;

  late Map<String, dynamic> claims;
  late String sub;

  /// Creates an identity from tokens returned by the provider.
  OpenIdIdentity({
    required super.accessToken,
    required super.expiresAt,
    required String idToken,
    required super.tokenType,
    super.refreshToken,
    super.state,
  }) : super(idToken: idToken) {
    claims = _decodeJwtPayload(idToken);
    final subject = claims["sub"]?.toString();
    if (subject == null || subject.isEmpty) {
      throw const FormatException('Missing sub claim');
    }

    sub = subject;
  }

  /// Creates an identity from an [AuthorizationResponse].
  factory OpenIdIdentity.fromAuthorizationResponse(
    AuthorizationResponse response,
  ) => OpenIdIdentity(
    accessToken: response.accessToken,
    expiresAt: response.expiresAt,
    idToken: response.idToken,
    tokenType: response.tokenType,
    refreshToken: response.refreshToken,
    state: response.state,
  );

  /// Held while the stored identity is read or written, so that other tabs and
  /// isolates never see half of it. Not reentrant: code that holds it uses
  /// [_load], [_save] and [_clear].
  static Future<T> _locked<T>(String? tenantId, Future<T> Function() action) =>
      withStorageLock('openidconnect-storage-${tenantId ?? ''}', action);

  /// Held for the whole of every login, logout, refresh and clear, so that
  /// they run one at a time, in the order asked for, across clients, tabs and
  /// isolates. Not reentrant.
  static Future<T> _exclusive<T>(
    String? tenantId,
    Future<T> Function() operation,
  ) => withStorageLock('openidconnect-operation-${tenantId ?? ''}', operation);

  /// Loads a previously persisted identity from secure storage.
  static Future<OpenIdIdentity?> load({String? tenantId}) =>
      _locked(tenantId, () => _load(tenantId: tenantId));

  static Future<OpenIdIdentity?> _load({
    String? tenantId,
    bool clearIfUnreadable = true,
  }) async {
    try {
      late String? accessToken;
      late String? refreshToken;
      late int expiresOn;
      late String tokenType;
      late String? idToken;
      late String? state;

      accessToken = await _OpenIdConnectSecureStorage.getString(
        _storageKey(_AUTHENTICATION_TOKEN_KEY, tenantId),
      );
      idToken = await _OpenIdConnectSecureStorage.getString(
        _storageKey(_ID_TOKEN_KEY, tenantId),
      );
      expiresOn =
          await _OpenIdConnectSecureStorage.getInt(
            _storageKey(_EXPIRES_ON_KEY, tenantId),
          ) ??
          0;
      tokenType =
          await _OpenIdConnectSecureStorage.getString(
            _storageKey(_TOKEN_TYPE_KEY, tenantId),
          ) ??
          "bearer";
      state = await _OpenIdConnectSecureStorage.getString(
        _storageKey(_STATE_KEY, tenantId),
      );
      refreshToken = await _OpenIdConnectSecureStorage.getString(
        _storageKey(_REFRESH_TOKEN_KEY, tenantId),
      );

      if (accessToken == null || idToken == null) return null;

      return OpenIdIdentity(
        accessToken: accessToken,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(expiresOn),
        idToken: idToken,
        tokenType: tokenType,
        refreshToken: refreshToken,
        state: state,
      );
    } on Object catch (e, stackTrace) {
      if (e is UnsupportedError) {
        rethrow;
      }
      logOpenIdConnectWarning(
        'Persisted identity could not be loaded',
        e,
        stackTrace,
      );
      if (!clearIfUnreadable) return null;
      await _clear(tenantId: tenantId)
          .onError<Object>((Object error, StackTrace clearStackTrace) {
            logOpenIdConnectWarning(
              'Failed to clear invalid persisted identity',
              error,
              clearStackTrace,
            );
            return null;
          });
      return null; //Invalid values, flush.
    }
  }

  /// Persists this identity to secure storage.
  Future<void> save({String? tenantId}) =>
      _locked(tenantId, () => _save(tenantId: tenantId));

  Future<void> _save({String? tenantId}) async {
    await Future.wait([
      _OpenIdConnectSecureStorage.setString(
        _storageKey(_AUTHENTICATION_TOKEN_KEY, tenantId),
        accessToken,
      ),
      _OpenIdConnectSecureStorage.setString(
        _storageKey(_ID_TOKEN_KEY, tenantId),
        idToken,
      ),
      _OpenIdConnectSecureStorage.setString(
        _storageKey(_TOKEN_TYPE_KEY, tenantId),
        tokenType,
      ),
      _OpenIdConnectSecureStorage.setInt(
        _storageKey(_EXPIRES_ON_KEY, tenantId),
        expiresAt.millisecondsSinceEpoch,
      ),
    ]);

    refreshToken == null
        ? await _OpenIdConnectSecureStorage.remove(
            _storageKey(_REFRESH_TOKEN_KEY, tenantId),
          )
        : await _OpenIdConnectSecureStorage.setString(
            _storageKey(_REFRESH_TOKEN_KEY, tenantId),
            refreshToken!,
          );

    state == null
        ? await _OpenIdConnectSecureStorage.remove(
            _storageKey(_STATE_KEY, tenantId),
          )
        : await _OpenIdConnectSecureStorage.setString(
            _storageKey(_STATE_KEY, tenantId),
            state!,
          );

    // The stored session id described the identity that was just replaced.
    // OpenIdConnectClient writes it again after saving.
    await _OpenIdConnectSecureStorage.remove(
      _storageKey(_SESSION_ID_KEY, tenantId),
    );
  }

  /// Identifies one login across token refreshes.
  static Future<String?> _loadSessionId(String? tenantId) =>
      _OpenIdConnectSecureStorage.getString(
        _storageKey(_SESSION_ID_KEY, tenantId),
      );

  static Future<List<String>> _loadEndedSessions(String? tenantId) async {
    final value = await _OpenIdConnectSecureStorage.getString(
      _storageKey(_ENDED_SESSIONS_KEY, tenantId),
    );
    return value == null ? <String>[] : value.split('\n');
  }

  /// Whether this login was logged out, possibly by another tab or isolate.
  static Future<bool> _isEnded(String sessionId, String? tenantId) async =>
      (await _loadEndedSessions(tenantId)).contains(sessionId);

  static Future<void> _markEnded(String sessionId, String? tenantId) async {
    final ended = await _loadEndedSessions(tenantId);
    if (ended.contains(sessionId)) return;
    ended.add(sessionId);
    if (ended.length > _endedSessionsKept) ended.removeAt(0);
    await _OpenIdConnectSecureStorage.setString(
      _storageKey(_ENDED_SESSIONS_KEY, tenantId),
      ended.join('\n'),
    );
  }

  static Future<void> _removeSessionId(String? tenantId) =>
      _OpenIdConnectSecureStorage.remove(
        _storageKey(_SESSION_ID_KEY, tenantId),
      );

  static Future<void> _saveSessionId(String sessionId, String? tenantId) =>
      _OpenIdConnectSecureStorage.setString(
        _storageKey(_SESSION_ID_KEY, tenantId),
        sessionId,
      );

  /// Removes any persisted identity from secure storage, after any login,
  /// logout or refresh already asked for has finished.
  static Future<void> clear({String? tenantId}) => _exclusive(
    tenantId,
    () => _locked(tenantId, () => _clear(tenantId: tenantId)),
  );

  static Future<void> _clear({String? tenantId}) async {
    await Future.wait([
      _OpenIdConnectSecureStorage.remove(
        _storageKey(_AUTHENTICATION_TOKEN_KEY, tenantId),
      ),
      _OpenIdConnectSecureStorage.remove(_storageKey(_ID_TOKEN_KEY, tenantId)),
      _OpenIdConnectSecureStorage.remove(
        _storageKey(_REFRESH_TOKEN_KEY, tenantId),
      ),
      _OpenIdConnectSecureStorage.remove(
        _storageKey(_TOKEN_TYPE_KEY, tenantId),
      ),
      _OpenIdConnectSecureStorage.remove(
        _storageKey(_EXPIRES_ON_KEY, tenantId),
      ),
      _OpenIdConnectSecureStorage.remove(_storageKey(_STATE_KEY, tenantId)),
      _OpenIdConnectSecureStorage.remove(
        _storageKey(_SESSION_ID_KEY, tenantId),
      ),
    ]);
  }

  static String _storageKey(String key, String? tenantId) {
    if (tenantId == null || tenantId.isEmpty) return key;
    return '$key-$tenantId';
  }

  /// The `family_name` claim from the ID token, if present.
  String? get familyName => claims["family_name"]?.toString();

  /// The `given_name` claim from the ID token, if present.
  String? get givenName => claims["given_name"]?.toString();

  /// A display-friendly full name derived from the available name claims.
  String? get fullName =>
      claims["name"]?.toString() ??
      (givenName == null ? familyName : "$givenName $familyName");

  /// The preferred user name derived from common username-related claims.
  String? get userName =>
      claims["username"]?.toString() ??
      claims["preferred_username"]?.toString() ??
      claims["sub"]?.toString();

  /// The `email` claim from the ID token, if present.
  String? get email => claims["email"]?.toString();

  /// The `act` claim from the ID token, if present.
  String? get act => claims["act"]?.toString();

  /// Role values extracted from the `role` claim.
  List<String> get roles => claims["role"] == null
      ? List<String>.empty()
      : claims["role"] is String
      ? <String>[claims["role"].toString()]
      : List<String>.from(claims["role"] as Iterable<dynamic>);

  /// The `picture` claim from the ID token, if present.
  String? get picture => claims["picture"]?.toString();

  @override
  operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is OpenIdIdentity &&
        other.accessToken == accessToken &&
        other.idToken == idToken &&
        other.refreshToken == refreshToken &&
        other.state == state &&
        other.tokenType == tokenType &&
        other.claims == claims;
  }

  @override
  int get hashCode =>
      accessToken.hashCode ^
      idToken.hashCode ^
      (refreshToken?.hashCode ?? 0) ^
      (state?.hashCode ?? 0) ^
      tokenType.hashCode ^
      claims.hashCode;
}
