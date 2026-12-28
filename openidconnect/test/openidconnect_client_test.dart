import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:openidconnect/openidconnect.dart';
import 'package:openidconnect_platform_interface/openidconnect_platform_interface.dart';

const _secureStorageChannel = MethodChannel(
  'plugins.concerti.io/openidconnect_secure_storage',
);
const _testIdToken =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJjbGllbnQtdGVzdC1zdWJqZWN0IiwibmFtZSI6IkNsaWVudCBUZXN0ZXIiLCJpYXQiOjE1MTYyMzkwMjJ9.c2ln';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final storage = <String, String>{};
  String? writeFailureKey;
  String? deleteFailureKey;
  var storageDelay = Duration.zero;
  // Holds the next write until completed, and then fails it.
  Completer<void>? failingWriteGate;

  setUp(() {
    OpenIdConnectClient.lockOperations = true;
    storage.clear();
    writeFailureKey = null;
    deleteFailureKey = null;
    storageDelay = Duration.zero;
    failingWriteGate = null;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, (call) async {
          final arguments = Map<Object?, Object?>.from(
            (call.arguments as Map?) ?? const {},
          );
          final key = arguments['key'] as String?;
          if (storageDelay > Duration.zero) {
            await Future<void>.delayed(storageDelay);
          }

          switch (call.method) {
            case 'initialize':
              return null;
            case 'write':
              final gate = failingWriteGate;
              failingWriteGate = null;
              await gate?.future;
              if (gate != null || key == writeFailureKey) {
                throw PlatformException(
                  code: 'secure_storage_error',
                  message: 'write failed for $key',
                );
              }
              storage[key!] = arguments['value'] as String;
              return null;
            case 'read':
              return storage[key];
            case 'delete':
              if (key == deleteFailureKey) {
                throw PlatformException(
                  code: 'secure_storage_error',
                  message: 'delete failed for $key',
                );
              }
              storage.remove(key);
              return null;
            case 'containsKey':
              return storage.containsKey(key);
            default:
              throw UnimplementedError('Unhandled method ${call.method}');
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, null);
  });

  group('OpenIdConnectClient', () {
    test('reports not logged in when storage is empty', () async {
      final client = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        autoRefresh: false,
      );
      addTearDown(client.dispose);

      expect(client.initializationComplete, isTrue);
      expect(client.identity, isNull);
      expect(client.currentEvent, const AuthEvent(AuthEventTypes.NotLoggedIn));
      expect(await client.verifyToken(), isFalse);
      expect(await client.isLoggedIn(), isFalse);
    });

    test('loads a persisted identity and reports success', () async {
      await _saveIdentity(
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );

      final client = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        autoRefresh: false,
      );
      addTearDown(client.dispose);

      expect(client.identity, isNotNull);
      expect(client.currentEvent, const AuthEvent(AuthEventTypes.Success));
      expect(await client.isLoggedIn(), isTrue);
    });

    test(
      'treats expired persisted identities as logged out when auto refresh is disabled',
      () async {
        await _saveIdentity(
          expiresAt: DateTime.now().toUtc().subtract(
            const Duration(minutes: 1),
          ),
        );

        final client = await OpenIdConnectClient.create(
          discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
          clientId: 'client-id',
          encryptionKey: 'unused',
          autoRefresh: false,
        );
        addTearDown(client.dispose);

        expect(
          client.currentEvent,
          const AuthEvent(AuthEventTypes.NotLoggedIn),
        );
        expect(await client.isLoggedIn(), isFalse);
      },
    );

    test('clears persisted identity data', () async {
      await _saveIdentity(
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );

      final client = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        autoRefresh: false,
      );
      addTearDown(client.dispose);

      await client.clearIdentity();

      expect(client.identity, isNull);
      expect(await OpenIdIdentity.load(), isNull);
    });

    test('loads isolated identities for different tenant ids', () async {
      await _saveIdentity(
        accessToken: 'tenant-a-access-token',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        tenantId: 'tenant-a',
      );
      await _saveIdentity(
        accessToken: 'tenant-b-access-token',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        tenantId: 'tenant-b',
      );

      final tenantAClient = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        tenantId: 'tenant-a',
        autoRefresh: false,
      );
      final tenantBClient = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        tenantId: 'tenant-b',
        autoRefresh: false,
      );
      addTearDown(tenantAClient.dispose);
      addTearDown(tenantBClient.dispose);

      expect(tenantAClient.identity?.accessToken, 'tenant-a-access-token');
      expect(tenantBClient.identity?.accessToken, 'tenant-b-access-token');
    });

    test('clearIdentity clears only the matching tenant namespace', () async {
      await _saveIdentity(
        accessToken: 'tenant-a-access-token',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        tenantId: 'tenant-a',
      );
      await _saveIdentity(
        accessToken: 'tenant-b-access-token',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        tenantId: 'tenant-b',
      );

      final tenantAClient = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        tenantId: 'tenant-a',
        autoRefresh: false,
      );
      addTearDown(tenantAClient.dispose);

      await tenantAClient.clearIdentity();

      expect(await OpenIdIdentity.load(tenantId: 'tenant-a'), isNull);
      expect(await OpenIdIdentity.load(tenantId: 'tenant-b'), isNotNull);
    });

    test('publishes reported errors to the event stream', () async {
      final client = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        autoRefresh: false,
      );
      addTearDown(client.dispose);

      final nextEvent = client.changes.firstWhere(
        (event) => event.type == AuthEventTypes.Error,
      );
      client.reportError('boom');

      expect(
        await nextEvent,
        isA<AuthEvent>()
            .having((event) => event.type, 'type', AuthEventTypes.Error)
            .having((event) => event.message, 'message', 'boom'),
      );
      expect(
        client.currentEvent,
        isA<AuthEvent>()
            .having((event) => event.type, 'type', AuthEventTypes.Error)
            .having((event) => event.message, 'message', 'boom'),
      );
    });

    test('delivers the same event to multiple listeners', () async {
      final client = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        autoRefresh: false,
      );
      addTearDown(client.dispose);

      final firstEvent = client.changes.first;
      final secondEvent = client.changes.first;

      client.reportError('shared');

      const expected = AuthEvent(AuthEventTypes.Error, message: 'shared');
      expect(await firstEvent, expected);
      expect(await secondEvent, expected);
    });

    test('listening after dispose completes without throwing', () async {
      final client = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        autoRefresh: false,
      );

      client.dispose();

      await expectLater(client.changes, emitsDone);
    });

    test('executes queued requests when the identity is valid', () async {
      await _saveIdentity(
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );

      final client = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        autoRefresh: false,
      );
      addTearDown(client.dispose);

      var executed = false;
      await client.sendRequests(
        () => <Future<void>>[
          Future<void>.sync(() {
            executed = true;
          }),
        ],
      );

      expect(executed, isTrue);
    });

    test('throws when queued requests run without an identity', () async {
      final client = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        autoRefresh: false,
      );
      addTearDown(client.dispose);

      await expectLater(
        () async =>
            client.sendRequests(() => <Future<void>>[Future<void>.value()]),
        throwsA(isA<AuthenticationException>()),
      );
    });

    test('dispose cancels auto renew state cleanly', () async {
      await _saveIdentity(
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 2)),
      );

      final client = await OpenIdConnectClient.create(
        discoveryDocumentUrl: 'https://issuer.example.com/.well-known/openid',
        clientId: 'client-id',
        encryptionKey: 'unused',
        autoRefresh: true,
      );

      expect(client.currentEvent, const AuthEvent(AuthEventTypes.Success));
      expect(() => client.dispose(), returnsNormally);
    });

    test(
      'loginWithPassword preserves the original storage failure when cleanup also fails',
      () async {
        final baseUri = Uri.parse('https://issuer.example.com');

        writeFailureKey = 'ID_TOKEN';
        deleteFailureKey = 'ACCESS_TOKEN';

        final client = await OpenIdConnectClient.create(
          discoveryDocumentUrl: baseUri
              .resolve('/.well-known/openid-configuration')
              .toString(),
          clientId: 'client-id',
          clientSecret: 'secret',
          encryptionKey: 'unused',
          autoRefresh: false,
        );
        addTearDown(client.dispose);

        client.configuration = OpenIdConfiguration.fromJson({
          'issuer': baseUri.toString(),
          'jwks_uri': baseUri.resolve('/jwks').toString(),
          'authorization_endpoint': baseUri.resolve('/authorize').toString(),
          'token_endpoint': baseUri.resolve('/token').toString(),
          'response_types_supported': ['code'],
          'response_modes_supported': ['query'],
          'token_endpoint_auth_methods_supported': ['client_secret_basic'],
          'id_token_signing_alg_values_supported': ['RS256'],
          'subject_types_supported': ['public'],
          'code_challenge_methods_supported': ['S256'],
          'request_uri_parameter_supported': false,
        });

        await HttpOverrides.runZoned(() async {
          await expectLater(
            () =>
                client.loginWithPassword(userName: 'alice', password: 'secret'),
            throwsA(
              isA<AuthenticationException>().having(
                (error) => error.toString(),
                'message',
                contains('write failed for ID_TOKEN'),
              ),
            ),
          );
        }, createHttpClient: (_) => _FakeTokenHttpClient());

        expect(client.currentEvent?.type, AuthEventTypes.Error);
        expect(
          client.currentEvent?.message,
          contains('write failed for ID_TOKEN'),
        );
        expect(client.identity, isNull);
      },
    );
  });

  group('refresh failures after the access token expired', () {
    late HttpServer server;
    late Uri baseUri;
    late int refreshAttempts;
    late int discoveryStatus;
    String? discoveryBody;
    late FutureOr<void> Function(HttpRequest) tokenHandler;
    late FutureOr<void> Function(HttpRequest) revokeHandler;

    setUp(() async {
      // The test binding installs an HttpClient that answers 400 to everything.
      final previousOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      OpenIdConnectClient.refreshRetryBaseDelay = const Duration(milliseconds: 10);
      addTearDown(() {
        HttpOverrides.global = previousOverrides;
        OpenIdConnectClient.refreshRetryBaseDelay = const Duration(seconds: 2);
      });
      refreshAttempts = 0;
      discoveryStatus = HttpStatus.ok;
      discoveryBody = null;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUri = Uri.parse('http://${server.address.address}:${server.port}');
      server.listen((request) async {
        if (request.uri.path == '/.well-known/openid-configuration') {
          request.response.statusCode = discoveryStatus;
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            discoveryBody ??
                jsonEncode(_discoveryDocument(baseUri.toString())),
          );
          await request.response.close();
        } else if (request.uri.path == '/token') {
          refreshAttempts++;
          await tokenHandler(request);
          await request.response.close();
        } else if (request.uri.path == '/revoke') {
          await revokeHandler(request);
          await request.response.close();
        } else {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
        }
      });
      await _saveIdentity(
        expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
      );
    });

    tearDown(() async {
      await server.close(force: true);
    });

    Future<({OpenIdConnectClient client, List<AuthEvent> events})>
    createClient({
      bool autoRefresh = false,
      String? tenantId,
      bool webUseRefreshTokens = true,
    }) async {
      final client = await OpenIdConnectClient.create(
        discoveryDocumentUrl: baseUri
            .resolve('/.well-known/openid-configuration')
            .toString(),
        clientId: 'client-id',
        encryptionKey: 'unused',
        autoRefresh: autoRefresh,
        tenantId: tenantId,
        webUseRefreshTokens: webUseRefreshTokens,
      );
      addTearDown(client.dispose);
      final events = <AuthEvent>[];
      client.changes.listen(events.add);
      return (client: client, events: events);
    }

    Future<void> until(bool Function() condition) async {
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (!condition()) {
        if (DateTime.now().isAfter(deadline)) fail('condition not met in time');
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    test('keeps the identity when the token endpoint is unreachable', () async {
      final (:client, :events) = await createClient();

      final refreshed = await http.runWithClient(
        client.refresh,
        () => _RefusingTokenClient(http.Client()),
      );
      await pumpEventQueue();

      expect(refreshed, isFalse);
      expect(client.identity, isNotNull);
      expect(client.identity!.refreshToken, 'refresh-token');
      expect(await OpenIdIdentity.load(), isNotNull);
      expect(events.map((e) => e.type), [AuthEventTypes.Error]);
    });

    test('keeps the identity on a 500 with a non-JSON body', () async {
      tokenHandler = (request) {
        request.response.statusCode = HttpStatus.internalServerError;
        request.response.headers.contentType = ContentType.html;
        request.response.write('<!DOCTYPE html><html>boom</html>');
      };
      final (:client, :events) = await createClient();

      expect(await client.refresh(), isFalse);
      await pumpEventQueue();

      expect(client.identity, isNotNull);
      expect(events.map((e) => e.type), [AuthEventTypes.Error]);
    });

    test('keeps the identity on a 200 with a malformed token body', () async {
      tokenHandler = (request) {
        request.response.headers.contentType = ContentType.json;
        request.response.write('{"unexpected": true}');
      };
      final (:client, :events) = await createClient();

      expect(await client.refresh(), isFalse);
      await pumpEventQueue();

      expect(client.identity, isNotNull);
      expect(events.map((e) => e.type), [AuthEventTypes.Error]);
    });

    test('keeps the identity on an OAuth server_error response', () async {
      tokenHandler = (request) {
        request.response.statusCode = HttpStatus.internalServerError;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'error': 'server_error'}));
      };
      final (:client, :events) = await createClient();

      expect(await client.refresh(), isFalse);
      await pumpEventQueue();

      expect(client.identity, isNotNull);
      expect(events.map((e) => e.type), [AuthEventTypes.Error]);
    });

    test(
      'a later refresh retries and succeeds after a transient failure',
      () async {
        var failing = true;
        tokenHandler = (request) {
          request.response.headers.contentType = ContentType.json;
          if (failing) {
            request.response.statusCode = HttpStatus.internalServerError;
            request.response.write('<!DOCTYPE html><html>boom</html>');
            return;
          }
          request.response.write(
            jsonEncode({
              'access_token': 'new-access-token',
              'token_type': 'Bearer',
              'expires_in': 3600,
              'id_token': _testIdToken,
              'refresh_token': 'new-refresh-token',
            }),
          );
        };
        final (:client, :events) = await createClient();

        expect(await client.refresh(), isFalse);
        expect(client.identity, isNotNull);

        failing = false;
        expect(await client.refresh(), isTrue);
        expect(refreshAttempts, 2);
        expect(client.identity!.accessToken, 'new-access-token');
        expect(client.hasTokenExpired, isFalse);
      },
    );


    // 401 is "not authorized": never transient, whatever the body is.
    for (final body in ['<html>unauthorized</html>', '', '{"error":"invalid_token"}']) {
      test('clears the identity on a 401 with body "$body"', () async {
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.unauthorized;
          request.response.write(body);
        };
        final (:client, :events) = await createClient();

        expect(await client.refresh(), isFalse);
        await pumpEventQueue();

        expect(client.identity, isNull);
        expect(events.map((e) => e.type), [AuthEventTypes.NotLoggedIn]);
      });
    }

    // A 400 is a rejection only when it carries an OAuth error code.
    for (final body in ['<html>bad request</html>', 'Bad Request', '']) {
      test('keeps the identity on a 400 with body "$body"', () async {
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.badRequest;
          request.response.write(body);
        };
        final (:client, :events) = await createClient();

        expect(await client.refresh(), isFalse);
        await pumpEventQueue();

        expect(client.identity, isNotNull);
        expect(events.map((e) => e.type), [AuthEventTypes.Error]);
      });
    }

    for (final error in ['temporarily_unavailable', 'server_error']) {
      test('keeps the identity on a 400 $error', () async {
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.badRequest;
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'error': error}));
        };
        final (:client, :events) = await createClient();

        expect(await client.refresh(), isFalse);
        await pumpEventQueue();

        expect(client.identity, isNotNull);
        expect(events.map((e) => e.type), [AuthEventTypes.Error]);
      });
    }

    for (final status in [HttpStatus.forbidden, HttpStatus.tooManyRequests, HttpStatus.requestTimeout]) {
      test('keeps the identity on a $status with an OAuth error body', () async {
        tokenHandler = (request) {
          request.response.statusCode = status;
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        };
        final (:client, :events) = await createClient();

        expect(await client.refresh(), isFalse);
        await pumpEventQueue();

        expect(client.identity, isNotNull);
        expect(events.map((e) => e.type), [AuthEventTypes.Error]);
      });
    }

    test('keeps the identity on a 500 even if the body says invalid_grant', () async {
      tokenHandler = (request) {
        request.response.statusCode = HttpStatus.internalServerError;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'error': 'invalid_grant'}));
      };
      final (:client, :events) = await createClient();

      expect(await client.refresh(), isFalse);
      await pumpEventQueue();

      expect(client.identity, isNotNull);
      expect(events.map((e) => e.type), [AuthEventTypes.Error]);
    });

    for (final (name, status, body) in [
      ('answers 401', HttpStatus.unauthorized, null),
      ('returns a captive portal page', HttpStatus.ok, '<html>Sign in</html>'),
    ]) {
      test('keeps the identity when the discovery request $name', () async {
        discoveryStatus = status;
        discoveryBody = body;
        final (:client, :events) = await createClient();

        expect(await client.refresh(), isFalse);
        await pumpEventQueue();

        expect(refreshAttempts, 0);
        expect(client.identity, isNotNull);
        expect(await OpenIdIdentity.load(), isNotNull);
        expect(events.map((e) => e.type), [AuthEventTypes.Error]);
      });
    }

    for (final (name, answer) in <(String, Future<void> Function(HttpRequest))>[
      for (final status in [502, 503, 504])
        ('answers $status', (request) async => request.response.statusCode = status),
      (
        'drops the connection after reading the request',
        (request) async {
          await request.drain<void>();
          (await request.response.detachSocket(writeHeaders: false)).destroy();
        },
      ),
    ]) {
      test('sends the refresh token only once when the server $name', () async {
        // Single-use refresh token: the server redeems it, then the response is
        // lost, so sending it again would be answered with invalid_grant.
        tokenHandler = (request) async {
          if (refreshAttempts == 1) return answer(request);
          request.response.statusCode = HttpStatus.badRequest;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        };
        final (:client, :events) = await createClient();

        expect(await client.refresh(), isFalse);
        await pumpEventQueue();

        expect(refreshAttempts, 1);
        expect(client.identity, isNotNull);
        expect(await OpenIdIdentity.load(), isNotNull);
        expect(events.map((e) => e.type), [AuthEventTypes.Error]);
      });
    }

    for (final disposed in [true, false]) {
      test('a failed login ${disposed ? 'keeps' : 'clears'} the stored identity '
          'when the client was ${disposed ? '' : 'not '}disposed', () async {
        final received = Completer<void>();
        final release = Completer<void>();
        tokenHandler = (request) async {
          received.complete();
          await release.future;
          request.response.statusCode = HttpStatus.badRequest;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        };
        final (:client, events: _) = await createClient();
        final login = expectLater(
          client.loginWithPassword(userName: 'alice', password: 'wrong'),
          throwsA(isA<AuthenticationException>()),
        );
        await received.future;
        if (disposed) client.dispose();
        release.complete();
        await login;

        expect(await OpenIdIdentity.load(), disposed ? isNotNull : isNull);
      });
    }

    for (final revokeStatus in [HttpStatus.ok, HttpStatus.internalServerError]) {
      for (final (name, newerRefreshToken, kept) in [
        ('keeps an identity stored since for another session', 'newer', true),
        ('clears an identity stored since for the same session', 'refresh-token', false),
        ('clears its own stored identity', null, false),
      ]) {
        test('a logout in flight when the client is disposed $name '
            '(revocation answers $revokeStatus)', () async {
          discoveryBody = jsonEncode({
            ..._discoveryDocument(baseUri.toString()),
            'revocation_endpoint': '$baseUri/revoke',
          });
          final received = Completer<void>();
          final release = Completer<void>();
          revokeHandler = (request) async {
            received.complete();
            await release.future;
            request.response.statusCode = revokeStatus;
          };
          final (:client, events: _) = await createClient();
          final logout = client.logout();
          await received.future;
          client.dispose();
          if (newerRefreshToken != null) {
            await OpenIdIdentity(
              accessToken: 'newer-access-token',
              expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
              idToken: _testIdToken,
              tokenType: 'Bearer',
              refreshToken: newerRefreshToken,
            ).save();
          }
          release.complete();
          final result = await logout;

          expect(
            result.status,
            revokeStatus == HttpStatus.ok
                ? LogoutStatus.success
                : LogoutStatus.remoteFailure,
          );
          expect(client.identity, isNull);
          expect(client.currentEvent!.type, AuthEventTypes.NotLoggedIn);
          final stored = await OpenIdIdentity.load();
          expect(stored?.accessToken, kept ? 'newer-access-token' : isNull);
        });
      }
    }

    group('a logout in flight when the client is disposed clears its own', () {
      late Completer<void> revokeReceived;
      late Completer<void> releaseRevoke;

      setUp(() {
        // As between separate processes, which do not share the lock.
        OpenIdConnectClient.lockOperations = false;
        discoveryBody = jsonEncode({
          ..._discoveryDocument(baseUri.toString()),
          'revocation_endpoint': '$baseUri/revoke',
        });
        revokeReceived = Completer<void>();
        releaseRevoke = Completer<void>();
        revokeHandler = (request) async {
          if (!revokeReceived.isCompleted) revokeReceived.complete();
          await releaseRevoke.future;
        };
      });

      for (final gap in [0, 5, 10, 20, 40, 80]) {
        test('identity while a refresh is being saved (gap $gap ms)', () async {
          final tokenReceived = Completer<void>();
          final releaseToken = Completer<void>();
          tokenHandler = (request) async {
            tokenReceived.complete();
            await releaseToken.future;
            _writeRecoveredTokens(request);
          };
          final (:client, events: _) = await createClient();
          final logout = client.logout();
          await revokeReceived.future;
          final refresh = client.refresh();
          await tokenReceived.future;
          client.dispose();

          storageDelay = const Duration(milliseconds: 5);
          releaseToken.complete();
          await Future<void>.delayed(Duration(milliseconds: gap));
          releaseRevoke.complete();
          await Future.wait([logout, refresh]);

          expect(await OpenIdIdentity.load(), isNull);
        });
      }

      for (final failedSaves in [1, 2]) {
        test('old tokens after $failedSaves failed saves', () async {
          tokenHandler = (request) =>
              _writeRecoveredTokens(request, refreshToken: 'r$refreshAttempts');
          final (:client, events: _) = await createClient();
          writeFailureKey = 'ACCESS_TOKEN';
          for (var i = 0; i < failedSaves; i++) {
            await client.refresh();
          }
          writeFailureKey = null;
          expect(client.identity!.refreshToken, 'r$failedSaves');
          expect((await OpenIdIdentity.load())!.refreshToken, 'refresh-token');

          final logout = client.logout();
          await revokeReceived.future;
          client.dispose();
          releaseRevoke.complete();
          await logout;

          expect(await OpenIdIdentity.load(), isNull);
        });
      }

      test('old tokens after a failed save and a refresh across dispose', () async {
        final tokenReceived = Completer<void>();
        final releaseToken = Completer<void>();
        tokenHandler = (request) async {
          if (refreshAttempts == 2) {
            tokenReceived.complete();
            await releaseToken.future;
          }
          _writeRecoveredTokens(request, refreshToken: 'r$refreshAttempts');
        };
        final (:client, events: _) = await createClient();
        writeFailureKey = 'ACCESS_TOKEN';
        await client.refresh();
        writeFailureKey = null;

        final logout = client.logout();
        await revokeReceived.future;
        final refresh = client.refresh();
        await tokenReceived.future;
        client.dispose();
        releaseToken.complete();
        await refresh;
        releaseRevoke.complete();
        await logout;

        expect(await OpenIdIdentity.load(), isNull);
      });
    });

    test('a logout already waiting to clear storage when the client is disposed '
        'keeps an identity stored since', () async {
      // As between separate processes, which do not share the lock.
      OpenIdConnectClient.lockOperations = false;
      discoveryBody = jsonEncode({
        ..._discoveryDocument(baseUri.toString()),
        'revocation_endpoint': '$baseUri/revoke',
      });
      final revokeReceived = Completer<void>();
      final releaseRevoke = Completer<void>();
      revokeHandler = (request) async {
        if (!revokeReceived.isCompleted) revokeReceived.complete();
        await releaseRevoke.future;
      };
      tokenHandler = _writeRecoveredTokens;
      // What a writer that does not take the lock would store.
      final seeded = Map.of(storage);
      await _saveIdentity(
        accessToken: 'newer-access-token',
        refreshToken: 'newer-refresh-token',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );
      final newer = Map.of(storage);
      storage
        ..clear()
        ..addAll(seeded);
      final (:client, events: _) = await createClient();
      final logout = client.logout();
      await revokeReceived.future;

      // The clear has to wait for the save of a refresh that is still running.
      final gate = failingWriteGate = Completer<void>();
      final refresh = client.refresh();
      await until(() => failingWriteGate == null);
      releaseRevoke.complete();
      // Let the logout get as far as waiting for storage.
      await Future<void>.delayed(const Duration(milliseconds: 100));

      client.dispose();
      storage
        ..removeWhere((key, _) => key.endsWith('SESSION_ID'))
        ..addAll(newer);
      gate.complete();
      await Future.wait([logout, refresh]);

      expect((await OpenIdIdentity.load())?.accessToken, 'newer-access-token');
    });

    group('clients sharing storage', () {
      late Completer<void> revokeReceived;
      late Completer<void> releaseRevoke;

      setUp(() {
        // As between separate processes, which do not share the lock.
        OpenIdConnectClient.lockOperations = false;
        discoveryBody = jsonEncode({
          ..._discoveryDocument(baseUri.toString()),
          'revocation_endpoint': '$baseUri/revoke',
        });
        revokeReceived = Completer<void>();
        releaseRevoke = Completer<void>();
        revokeHandler = (request) async {
          if (!revokeReceived.isCompleted) revokeReceived.complete();
          await releaseRevoke.future;
        };
        tokenHandler = _writeRecoveredTokens;
      });

      for (final disposed in [true, false]) {
        test('logout ends a session another client has refreshed, when the '
            'first was ${disposed ? '' : 'not '}disposed', () async {
          final (client: first, events: _) = await createClient();
          final logout = first.logout();
          await revokeReceived.future;
          if (disposed) first.dispose();

          final (client: second, :events) = await createClient();
          expect(await second.refresh(), isTrue);
          releaseRevoke.complete();
          await logout;
          await pumpEventQueue();

          expect(await OpenIdIdentity.load(), isNull);
          expect(second.identity, isNull);
          expect(events.last.type, AuthEventTypes.NotLoggedIn);
        });
      }

      test('a refresh in flight elsewhere does not store a logged out session',
          () async {
        final tokenReceived = Completer<void>();
        final releaseToken = Completer<void>();
        tokenHandler = (request) async {
          tokenReceived.complete();
          await releaseToken.future;
          _writeRecoveredTokens(request);
        };
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        final refresh = second.refresh();
        await tokenReceived.future;
        releaseRevoke.complete();
        await first.logout();
        releaseToken.complete();

        expect(await refresh, isFalse);
        expect(second.identity, isNull);
        expect(await OpenIdIdentity.load(), isNull);
      });

      test('logout leaves clients of another tenant alone', () async {
        await _saveIdentity(
          tenantId: 'other',
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
        final (client: first, events: _) = await createClient();
        final (client: other, events: _) = await createClient(tenantId: 'other');
        releaseRevoke.complete();
        await first.logout();

        expect(other.identity, isNotNull);
        expect(await OpenIdIdentity.load(tenantId: 'other'), isNotNull);
      });

      for (var gap = 0; gap <= 120; gap += 8) {
        test('a new login saved while the old logout finishes is kept '
            '(gap $gap ms)', () async {
          final (client: first, events: _) = await createClient();
          final (client: second, events: _) = await createClient();
          final logout = first.logout();
          await revokeReceived.future;
          first.dispose();

          storageDelay = const Duration(milliseconds: 5);
          releaseRevoke.complete();
          await Future<void>.delayed(Duration(milliseconds: gap));
          final login = second.loginWithPassword(userName: 'a', password: 'b');
          await Future.wait([logout, login]);
          storageDelay = Duration.zero;

          expect(second.identity!.accessToken, 'recovered-access-token');
          final stored = await OpenIdIdentity.load();
          expect(stored?.refreshToken, 'recovered-refresh-token');
          expect(stored?.accessToken, 'recovered-access-token');
        });
      }

      for (final rejected in [true, false]) {
        test('a ${rejected ? 'rejected' : 'successful'} refresh of an older '
            'login leaves a newer one stored', () async {
          final (client: first, :events) = await createClient();
          final (client: second, events: _) = await createClient();
          tokenHandler = (request) =>
              _writeRecoveredTokens(request, refreshToken: 'newer');
          await second.loginWithPassword(userName: 'a', password: 'b');
          if (rejected) {
            tokenHandler = (request) {
              request.response.statusCode = HttpStatus.badRequest;
              request.response.write(jsonEncode({'error': 'invalid_grant'}));
            };
          }

          expect(await first.refresh(), isFalse);
          await pumpEventQueue();

          expect(first.identity, isNull);
          expect(events.map((e) => e.type), [AuthEventTypes.NotLoggedIn]);
          expect((await OpenIdIdentity.load())!.refreshToken, 'newer');
        });
      }

      test('logout also revokes a token another client refreshed', () async {
        final revoked = <String>[];
        revokeHandler = (request) async {
          final body = await utf8.decoder.bind(request).join();
          revoked.add(Uri.splitQueryString(body)['token']!);
        };
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        await second.refresh();
        await first.logout();

        expect(revoked, ['refresh-token', 'recovered-refresh-token']);
      });

      for (var gap = 0; gap <= 60; gap += 6) {
        test('a login made while the same client finishes logging out is kept '
            '(gap $gap ms)', () async {
          final (:client, events: _) = await createClient();
          releaseRevoke.complete();
          storageDelay = const Duration(milliseconds: 5);
          final logout = client.logout();
          await revokeReceived.future;
          await Future<void>.delayed(Duration(milliseconds: gap));
          await client.loginWithPassword(userName: 'a', password: 'b');
          await logout;
          storageDelay = Duration.zero;

          expect(client.identity!.accessToken, 'recovered-access-token');
          expect(
            (await OpenIdIdentity.load())?.accessToken,
            'recovered-access-token',
          );
        });
      }

      test('a login made while the other client\'s token is revoked is kept',
          () async {
        final secondRevoke = Completer<void>();
        final releaseSecond = Completer<void>();
        var revocations = 0;
        revokeHandler = (request) async {
          if (++revocations == 2) {
            secondRevoke.complete();
            await releaseSecond.future;
          }
        };
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        await second.refresh();
        final logout = first.logout();
        await secondRevoke.future;
        await first.loginWithPassword(userName: 'a', password: 'b');
        releaseSecond.complete();
        await logout;

        expect(first.identity, isNotNull);
        expect(await OpenIdIdentity.load(), isNotNull);
      });

      test('logout still ends its login when its refresh is rejected meanwhile',
          () async {
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        await second.refresh();
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.badRequest;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        };
        final logout = first.logout();
        await revokeReceived.future;
        expect(await first.refresh(), isFalse);
        releaseRevoke.complete();
        await logout;

        expect(await OpenIdIdentity.load(), isNull);
        expect(second.identity, isNull);
      });

      test('logout ends its login when a refresh already running is rejected',
          () async {
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        await second.refresh();
        final tokenReceived = Completer<void>();
        final releaseToken = Completer<void>();
        tokenHandler = (request) async {
          tokenReceived.complete();
          await releaseToken.future;
          request.response.statusCode = HttpStatus.badRequest;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        };
        releaseRevoke.complete();
        final refresh = first.refresh();
        await tokenReceived.future;
        final logout = first.logout();
        releaseToken.complete();
        await Future.wait([refresh, logout]);

        expect(await OpenIdIdentity.load(), isNull);
        expect(second.identity, isNull);
      });

      for (final ending in ['logout', 'clearIdentity']) {
        test('$ending in another tab or isolate stops a refresh storing the '
            'login again, and revokes its token', () async {
          final revoked = <String>[];
          revokeHandler = (request) async {
            final body = await utf8.decoder.bind(request).join();
            revoked.add(Uri.splitQueryString(body)['token']!);
          };
          final (:client, :events) = await createClient();
          final tokenReceived = Completer<void>();
          final releaseToken = Completer<void>();
          tokenHandler = (request) async {
            tokenReceived.complete();
            await releaseToken.future;
            _writeRecoveredTokens(request);
          };
          final refresh = client.refresh();
          await tokenReceived.future;
          // What another tab leaves behind: the marker and an empty store, but
          // nothing that reaches this client in memory.
          storage['ENDED_SESSIONS'] = storage['SESSION_ID']!;
          await OpenIdIdentity.clear();
          releaseToken.complete();

          expect(await refresh, isFalse);
          await pumpEventQueue();
          expect(client.identity, isNull);
          expect(events.map((e) => e.type), [AuthEventTypes.NotLoggedIn]);
          expect(await OpenIdIdentity.load(), isNull);
          expect(revoked, ['recovered-refresh-token']);
        });
      }

      test('a token received by another client during logout is revoked',
          () async {
        final revoked = <String>[];
        revokeHandler = (request) async {
          final body = await utf8.decoder.bind(request).join();
          revoked.add(Uri.splitQueryString(body)['token']!);
        };
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        final tokenReceived = Completer<void>();
        final releaseToken = Completer<void>();
        tokenHandler = (request) async {
          tokenReceived.complete();
          await releaseToken.future;
          _writeRecoveredTokens(request);
        };
        final refresh = second.refresh();
        await tokenReceived.future;
        await first.logout();
        releaseToken.complete();

        expect(await refresh, isFalse);
        expect(revoked, ['refresh-token', 'recovered-refresh-token']);
        expect(await OpenIdIdentity.load(), isNull);
      });

      for (final (name, act) in <(String, Future<void> Function(OpenIdConnectClient))>[
        ('clearIdentity', (client) => client.clearIdentity()),
        (
          'a failed login',
          (client) async {
            tokenHandler = (request) {
              request.response.statusCode = HttpStatus.badRequest;
              request.response.write(jsonEncode({'error': 'invalid_grant'}));
            };
            await expectLater(
              client.loginWithPassword(userName: 'a', password: 'b'),
              throwsA(isA<AuthenticationException>()),
            );
          },
        ),
      ]) {
        test('$name keeps a newer login another client stored', () async {
          final (client: first, events: _) = await createClient();
          final (client: second, events: _) = await createClient();
          tokenHandler = (request) =>
              _writeRecoveredTokens(request, refreshToken: 'newer');
          await second.loginWithPassword(userName: 'a', password: 'b');

          await act(first);

          expect(first.identity, isNull);
          expect(second.identity, isNotNull);
          expect((await OpenIdIdentity.load())!.refreshToken, 'newer');
        });
      }

      test('a failed login by a client that dropped a shared login keeps it',
          () async {
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        // The first client's refresh is under way when the second one rotates
        // the token, so it is rejected.
        final sent = Completer<void>();
        final reject = Completer<void>();
        tokenHandler = (request) async {
          sent.complete();
          await reject.future;
          request.response.statusCode = HttpStatus.badRequest;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        };
        final dropping = first.refresh();
        await sent.future;
        tokenHandler = (request) =>
            _writeRecoveredTokens(request, refreshToken: 'newer');
        expect(await second.refresh(), isTrue);
        reject.complete();
        expect(await dropping, isFalse);
        expect(first.identity, isNull);

        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.badRequest;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        };
        await expectLater(
          first.loginWithPassword(userName: 'a', password: 'b'),
          throwsA(isA<AuthenticationException>()),
        );

        expect(second.identity, isNotNull);
        expect((await OpenIdIdentity.load())!.refreshToken, 'newer');
        tokenHandler = (request) =>
            _writeRecoveredTokens(request, refreshToken: 'newest');
        expect(await second.refresh(), isTrue);
      });

      test('clearIdentity by a client that had dropped the login still ends it',
          () async {
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        // The first client's refresh is under way when the second one rotates
        // the token, so it is rejected.
        final sent = Completer<void>();
        final reject = Completer<void>();
        tokenHandler = (request) async {
          sent.complete();
          await reject.future;
          request.response.statusCode = HttpStatus.badRequest;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        };
        final dropping = first.refresh();
        await sent.future;
        tokenHandler = _writeRecoveredTokens;
        expect(await second.refresh(), isTrue);
        final tokenReceived = Completer<void>();
        final releaseToken = Completer<void>();
        tokenHandler = (request) async {
          tokenReceived.complete();
          await releaseToken.future;
          _writeRecoveredTokens(request, refreshToken: 'rt2');
        };
        final refresh = second.refresh();
        await tokenReceived.future;
        reject.complete();
        expect(await dropping, isFalse);
        expect(await OpenIdIdentity.load(), isNotNull);

        releaseRevoke.complete();
        await first.clearIdentity();
        releaseToken.complete();

        expect(await refresh, isFalse);
        expect(second.identity, isNull);
        expect(await OpenIdIdentity.load(), isNull);
      });

      for (final ending in ['clearIdentity', 'logout']) {
        test('a token from a refresh overlapping the client\'s own $ending is '
            'revoked', () async {
          final revoked = <String>[];
          revokeHandler = (request) async {
            final body = await utf8.decoder.bind(request).join();
            revoked.add(Uri.splitQueryString(body)['token']!);
            if (!revokeReceived.isCompleted) revokeReceived.complete();
            await releaseRevoke.future;
          };
          final (:client, events: _) = await createClient();
          final tokenReceived = Completer<void>();
          final releaseToken = Completer<void>();
          tokenHandler = (request) async {
            tokenReceived.complete();
            await releaseToken.future;
            _writeRecoveredTokens(request);
          };
          Future<bool> refresh;
          if (ending == 'logout') {
            // Started while the logout is already revoking.
            final logout = client.logout();
            await revokeReceived.future;
            refresh = client.refresh();
            await tokenReceived.future;
            releaseRevoke.complete();
            await logout;
          } else {
            releaseRevoke.complete();
            refresh = client.refresh();
            await tokenReceived.future;
            await client.clearIdentity();
          }
          releaseToken.complete();

          expect(await refresh, isFalse);
          expect(revoked, contains('recovered-refresh-token'));
        });
      }

      test('clearIdentity removes a partly stored login', () async {
        final (client: first, events: _) = await createClient();
        storage['SESSION_ID'] = 'unknown';
        storage.remove('ID_TOKEN');

        await first.clearIdentity();

        expect(storage['REFRESH_TOKEN'], isNull);
        expect(storage['ACCESS_TOKEN'], isNull);
      });

      test('a refresh request that hangs is abandoned and keeps the identity',
          () async {
        OpenIdConnect.tokenRequestTimeout = const Duration(milliseconds: 200);
        addTearDown(
          () => OpenIdConnect.tokenRequestTimeout = const Duration(seconds: 30),
        );
        final release = Completer<void>();
        addTearDown(release.complete);
        tokenHandler = (request) => release.future;
        final (:client, :events) = await createClient();

        expect(await client.refresh(), isFalse);
        await pumpEventQueue();

        expect(refreshAttempts, 1);
        expect(client.identity, isNotNull);
        expect(events.map((e) => e.type), [AuthEventTypes.Error]);
      });

      test('clearIdentity stops another client storing the session again',
          () async {
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        await first.clearIdentity();

        expect(second.identity, isNull);
        expect(await second.refresh(), isFalse);
        expect(await OpenIdIdentity.load(), isNull);
      });

      test('logout clears a login picked up without web refresh tokens',
          () async {
        final (client: first, events: _) = await createClient(
          webUseRefreshTokens: false,
        );
        // Stored by someone else, as the web implementation or another tab does.
        await _saveIdentity(
          refreshToken: 'elsewhere',
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
        await first.refresh();
        releaseRevoke.complete();
        await first.logout();

        expect(await OpenIdIdentity.load(), isNull);
      });
    });

    group('a refresh in flight when the client is disposed', () {
      late Completer<void> release;
      late Completer<void> received;

      // Starts a refresh, disposes the client once the server has the request,
      // and then lets the server answer.
      Future<bool> refreshAcrossDispose(
        FutureOr<void> Function(HttpRequest) answer, {
        Future<void> Function()? afterDispose,
      }) async {
        release = Completer<void>();
        received = Completer<void>();
        tokenHandler = (request) async {
          received.complete();
          await release.future;
          await answer(request);
        };
        final (:client, events: _) = await createClient();
        final pending = client.refresh();
        await received.future;
        client.dispose();
        await afterDispose?.call();
        release.complete();
        return pending;
      }

      test('does not clear the stored identity when rejected', () async {
        final refreshed = await refreshAcrossDispose((request) {
          request.response.statusCode = HttpStatus.badRequest;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        });

        expect(refreshed, isFalse);
        expect(await OpenIdIdentity.load(), isNotNull);
      });

      test('saves the rotated tokens', () async {
        await refreshAcrossDispose(_writeRecoveredTokens);

        final stored = await OpenIdIdentity.load();
        expect(stored!.refreshToken, 'recovered-refresh-token');
      });

      for (final (name, refreshToken) in [
        ('a rotated', 'newer-refresh-token'),
        ('the same', 'refresh-token'),
      ]) {
        test('does not overwrite an identity stored since with $name refresh token', () async {
          await refreshAcrossDispose(
            _writeRecoveredTokens,
            afterDispose: () => OpenIdIdentity(
              accessToken: 'newer-access-token',
              expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
              idToken: _testIdToken,
              tokenType: 'Bearer',
              refreshToken: refreshToken,
            ).save(),
          );

          final stored = await OpenIdIdentity.load();
          expect(stored!.accessToken, 'newer-access-token');
          expect(stored.refreshToken, refreshToken);
        });
      }

      for (final succeeds in [true, false]) {
        test('does not refresh again when the retry ${succeeds ? 'succeeds' : 'fails'}', () async {
          final retryReceived = Completer<void>();
          final releaseRetry = Completer<void>();
          tokenHandler = (request) async {
            if (refreshAttempts == 2) {
              retryReceived.complete();
              await releaseRetry.future;
            }
            if (refreshAttempts < 2 || !succeeds) {
              request.response.statusCode = HttpStatus.internalServerError;
              return;
            }
            // Expires at once, so a client that is still live renews at once.
            _writeRecoveredTokens(request, expiresIn: 1);
          };
          final (:client, events: _) = await createClient(autoRefresh: true);
          await retryReceived.future;
          client.dispose();
          releaseRetry.complete();

          await Future<void>.delayed(const Duration(milliseconds: 300));
          expect(refreshAttempts, 2);
          expect(await OpenIdIdentity.load(), isNotNull);
        });
      }
    });

    test('clearIdentity waits for a refresh already asked for', () async {
      final release = Completer<void>();
      tokenHandler = (request) async {
        await release.future;
        _writeRecoveredTokens(request);
      };
      final (:client, events: _) = await createClient();

      final pending = client.refresh();
      var cleared = false;
      final clearing = client.clearIdentity().then((_) => cleared = true);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(cleared, isFalse);
      release.complete();

      expect(await pending, isTrue);
      await clearing;
      expect(client.identity, isNull);
      expect(await OpenIdIdentity.load(), isNull);
    });

    group('one operation at a time', () {
      late List<String> sent;
      late List<String> revoked;
      late Completer<void> firstSent;
      late Completer<void> release;

      setUp(() {
        sent = [];
        revoked = [];
        firstSent = Completer<void>();
        release = Completer<void>();
        discoveryBody = jsonEncode({
          ..._discoveryDocument(baseUri.toString()),
          'revocation_endpoint': '$baseUri/revoke',
        });
        revokeHandler = (request) async {
          final body = await utf8.decoder.bind(request).join();
          revoked.add(Uri.splitQueryString(body)['token']!);
        };
        tokenHandler = (request) async {
          final body = await utf8.decoder.bind(request).join();
          final form = Uri.splitQueryString(body);
          sent.add(form['refresh_token'] ?? form['grant_type']!);
          final number = sent.length;
          if (number == 1) {
            firstSent.complete();
            await release.future;
          }
          _writeRecoveredTokens(request, refreshToken: 'rt$number');
        };
      });

      test('operations run in the order called, across clients', () async {
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        final done = <String>[];
        final refresh = first.refresh().then((_) => done.add('refresh'));
        await firstSent.future;
        final other = second.refresh().then((_) => done.add('other refresh'));
        final clear = OpenIdIdentity.clear().then((_) => done.add('clear'));
        final login = second
            .loginWithPassword(userName: 'a', password: 'b')
            .then((_) => done.add('login'));
        final forget = first.clearIdentity().then(
          (_) => done.add('clearIdentity'),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(done, isEmpty);
        expect(sent, ['refresh-token']);
        release.complete();
        await Future.wait([refresh, other, clear, login, forget]);

        expect(done, [
          'refresh',
          'other refresh',
          'clear',
          'login',
          'clearIdentity',
        ]);
      });

      test('a queued refresh sends the token the one before it got', () async {
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        final one = first.refresh();
        final two = second.refresh();
        await firstSent.future;
        release.complete();

        expect(await one, isTrue);
        expect(await two, isTrue);
        expect(sent, ['refresh-token', 'rt1']);
      });

      test('logging out an old identity during a login keeps the new timer',
          () async {
        await _saveIdentity(
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
        final (:client, events: _) = await createClient(autoRefresh: true);
        final old = client.identity;
        final answer = tokenHandler;
        tokenHandler = (request) async {
          sent.add('request');
          if (sent.length == 1) {
            firstSent.complete();
            await release.future;
          }
          // About to expire two seconds from now.
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({
              'access_token': 'access-${sent.length}',
              'token_type': 'Bearer',
              'expires_in': sent.length == 1 ? 62 : 3600,
              'id_token': _testIdToken,
              'refresh_token': 'rt${sent.length}',
            }),
          );
        };
        addTearDown(() => tokenHandler = answer);
        final login = client.loginWithPassword(userName: 'a', password: 'b');
        await firstSent.future;
        final logout = client.logout(identity: old);
        release.complete();
        await Future.wait([login, logout]);

        await until(() => client.identity?.accessToken == 'access-2');
      });

      test('a newer token with a shorter lifetime is still taken up', () async {
        final (client: first, events: _) = await createClient();
        final (client: second, events: _) = await createClient();
        release.complete();
        await first.refresh();
        final answer = tokenHandler;
        tokenHandler = (request) async {
          final body = await utf8.decoder.bind(request).join();
          sent.add(Uri.splitQueryString(body)['refresh_token']!);
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({
              'access_token': 'short-lived',
              'token_type': 'Bearer',
              'expires_in': 600,
              'id_token': _testIdToken,
              'refresh_token': 'short-rt',
            }),
          );
        };
        await second.refresh();
        tokenHandler = answer;
        await first.refresh();

        expect(sent, ['refresh-token', 'rt1', 'short-rt']);
      });

      test('a refresh does not go back to tokens a failed save left', () async {
        final (:client, events: _) = await createClient();
        release.complete();
        writeFailureKey = 'REFRESH_TOKEN';
        await client.refresh();
        writeFailureKey = null;

        expect(await client.refresh(), isTrue);
        expect(sent, ['refresh-token', 'rt1']);
      });

      test('a login still waiting when the client is disposed is given up',
          () async {
        final (:client, events: _) = await createClient();
        final refresh = client.refresh();
        await firstSent.future;
        final login = expectLater(
          client.loginWithPassword(userName: 'a', password: 'b'),
          throwsStateError,
        );
        client.dispose();
        release.complete();

        await refresh;
        await login;
        expect(sent, ['refresh-token']);
      });

      test('logout waits for a refresh and revokes what it received', () async {
        final (:client, events: _) = await createClient();
        final refresh = client.refresh();
        await firstSent.future;
        final logout = client.logout();
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(revoked, isEmpty);
        release.complete();

        expect(await refresh, isTrue);
        await logout;
        expect(revoked, ['rt1']);
        expect(await OpenIdIdentity.load(), isNull);
      });
    });

    group('automatic retry (autoRefresh)', () {
      // Access token valid for 30s: inside the 1 minute "about to expire"
      // window (so startup refreshes) but not expired.
      Future<void> saveAboutToExpire() => _saveIdentity(
        expiresAt: DateTime.now().toUtc().add(const Duration(seconds: 30)),
      );

      test('retries with backoff after a transient failure and recovers', () async {
        await saveAboutToExpire();
        tokenHandler = (request) {
          request.response.headers.contentType = ContentType.json;
          if (refreshAttempts < 3) {
            request.response.statusCode = HttpStatus.internalServerError;
            request.response.write('<!DOCTYPE html><html>boom</html>');
            return;
          }
          request.response.write(
            jsonEncode({
              'access_token': 'recovered-access-token',
              'token_type': 'Bearer',
              'expires_in': 3600,
              'id_token': _testIdToken,
              'refresh_token': 'recovered-refresh-token',
            }),
          );
        };
        final (:client, :events) = await createClient(autoRefresh: true);

        // Startup attempt + 2 failed retries, then the 3rd attempt succeeds.
        await until(() => client.identity?.accessToken == 'recovered-access-token');
        expect(refreshAttempts, 3);
        expect(events.map((e) => e.type), contains(AuthEventTypes.Refresh));
      });

      test('gives up after maxRefreshRetries and keeps the identity', () async {
        OpenIdConnectClient.refreshRetryBaseDelay = const Duration(milliseconds: 2);
        await saveAboutToExpire();
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.internalServerError;
          request.response.write('<!DOCTYPE html><html>boom</html>');
        };
        final (:client, :events) = await createClient(autoRefresh: true);

        const retries = OpenIdConnectClient.maxRefreshRetries;
        await until(() => refreshAttempts > retries);
        // Longer than the delay before one more retry would be (256 ms).
        await Future<void>.delayed(const Duration(milliseconds: 500));

        // 1 startup attempt + the retries.
        expect(refreshAttempts, 1 + retries);
        expect(client.identity, isNotNull);
        expect(
          events.where((e) => e.type == AuthEventTypes.Error),
          hasLength(retries),
        );
      });

      test('does not retry a rejected refresh token', () async {
        await saveAboutToExpire();
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.badRequest;
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        };
        await createClient(autoRefresh: true);

        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(refreshAttempts, 1);
      });

      test('does not retry when autoRefresh is off', () async {
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.internalServerError;
          request.response.write('<!DOCTYPE html><html>boom</html>');
        };
        final (:client, :events) = await createClient();

        expect(await client.refresh(), isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(refreshAttempts, 1);
      });
    });

    group('startup with an expired token', () {
      test('keeps the identity and reports Error on a transient failure', () async {
        OpenIdConnectClient.refreshRetryBaseDelay = const Duration(milliseconds: 2);
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.internalServerError;
          request.response.write('<!DOCTYPE html><html>boom</html>');
        };
        final (:client, :events) = await createClient(autoRefresh: true);

        expect(client.currentEvent!.type, AuthEventTypes.Error);
        expect(client.currentEvent!.message, isNotEmpty);
        expect(client.identity!.refreshToken, 'refresh-token');
        expect(client.hasTokenExpired, isTrue);
        expect((await OpenIdIdentity.load())!.refreshToken, 'refresh-token');

        // 1 startup attempt + the retries, each reporting an Error.
        const retries = OpenIdConnectClient.maxRefreshRetries;
        await until(() => refreshAttempts > retries);
        // Longer than the delay before one more retry would be (256 ms).
        await Future<void>.delayed(const Duration(milliseconds: 500));
        expect(refreshAttempts, 1 + retries);
        expect(
          events.map((e) => e.type),
          List.filled(retries, AuthEventTypes.Error),
        );
        expect(await OpenIdIdentity.load(), isNotNull);
      });

      test('recovers when a retry succeeds', () async {
        tokenHandler = (request) {
          if (refreshAttempts < 2) {
            request.response.statusCode = HttpStatus.internalServerError;
            return;
          }
          _writeRecoveredTokens(request);
        };
        final (:client, :events) = await createClient(autoRefresh: true);
        expect(client.currentEvent!.type, AuthEventTypes.Error);

        await until(() => events.isNotEmpty);
        expect(events.map((e) => e.type), [AuthEventTypes.Refresh]);
        expect(client.identity!.accessToken, 'recovered-access-token');
        expect(client.hasTokenExpired, isFalse);
        final stored = await OpenIdIdentity.load();
        expect(stored!.accessToken, 'recovered-access-token');
        expect(stored.refreshToken, 'recovered-refresh-token');
      });

      test('a new client recovers the session after a failed startup', () async {
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.internalServerError;
        };
        final (client: first, events: _) = await createClient(autoRefresh: true);
        first.dispose();

        tokenHandler = _writeRecoveredTokens;
        final (:client, events: _) = await createClient(autoRefresh: true);
        expect(client.currentEvent, const AuthEvent(AuthEventTypes.Success));
        expect(client.identity!.accessToken, 'recovered-access-token');
      });

      test('clears the identity when a retry is rejected', () async {
        tokenHandler = (request) {
          if (refreshAttempts < 2) {
            request.response.statusCode = HttpStatus.internalServerError;
            return;
          }
          request.response.statusCode = HttpStatus.badRequest;
          request.response.write(jsonEncode({'error': 'invalid_grant'}));
        };
        final (:client, :events) = await createClient(autoRefresh: true);
        expect(client.identity, isNotNull);

        await until(() => events.isNotEmpty);
        expect(events.map((e) => e.type), [AuthEventTypes.NotLoggedIn]);
        expect(client.identity, isNull);
        expect(await OpenIdIdentity.load(), isNull);
      });

      test('clears an identity that has no refresh token', () async {
        storage.removeWhere((key, _) => key.contains('REFRESH_TOKEN'));
        final (:client, events: _) = await createClient(autoRefresh: true);

        expect(refreshAttempts, 0);
        expect(client.currentEvent, const AuthEvent(AuthEventTypes.NotLoggedIn));
        expect(client.identity, isNull);
        expect(await OpenIdIdentity.load(), isNull);
      });

      test('keeps the identity when the discovery request answers 401', () async {
        discoveryStatus = HttpStatus.unauthorized;
        final (:client, events: _) = await createClient(autoRefresh: true);
        client.dispose();

        expect(refreshAttempts, 0);
        expect(client.currentEvent!.type, AuthEventTypes.Error);
        expect(client.identity, isNotNull);
        expect(await OpenIdIdentity.load(), isNotNull);
      });

      test('retries after a captive portal page and then recovers', () async {
        discoveryBody = '<html>Sign in</html>';
        tokenHandler = _writeRecoveredTokens;
        final (:client, :events) = await createClient(autoRefresh: true);
        expect(client.currentEvent!.type, AuthEventTypes.Error);
        expect(client.identity, isNotNull);

        await until(() => events.isNotEmpty);
        expect(events.first.type, AuthEventTypes.Error);
        discoveryBody = null;
        await until(() => events.last.type == AuthEventTypes.Refresh);
        expect(client.identity!.accessToken, 'recovered-access-token');
      });

      test('stays logged in when the token is still valid and refresh fails transiently', () async {
        await _saveIdentity(
          expiresAt: DateTime.now().toUtc().add(const Duration(seconds: 30)),
        );
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.internalServerError;
          request.response.write('<!DOCTYPE html><html>boom</html>');
        };
        final (:client, :events) = await createClient(autoRefresh: true);

        expect(client.currentEvent, const AuthEvent(AuthEventTypes.Success));
        expect(client.identity, isNotNull);
      });

      for (final (status, body) in [
        (HttpStatus.unauthorized, ''),
        (HttpStatus.badRequest, '{"error": "invalid_grant"}'),
      ]) {
        test('clears the identity on a $status rejection', () async {
          tokenHandler = (request) {
            request.response.statusCode = status;
            request.response.write(body);
          };
          final (:client, :events) = await createClient(autoRefresh: true);
          await Future<void>.delayed(const Duration(milliseconds: 300));

          expect(client.currentEvent, const AuthEvent(AuthEventTypes.NotLoggedIn));
          expect(client.identity, isNull);
          expect(await OpenIdIdentity.load(), isNull);
          expect(refreshAttempts, 1, reason: 'a rejection is not retried');
          expect(events, isEmpty);
        });
      }
    });

    for (final code in [
      'invalid_request',
      'invalid_client',
      'invalid_grant',
      'unauthorized_client',
      'unsupported_grant_type',
      'invalid_scope',
      'interaction_required',
    ]) {
      test('clears the identity when the server rejects with $code', () async {
        tokenHandler = (request) {
          request.response.statusCode = HttpStatus.badRequest;
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'error': code}));
        };
        final (:client, :events) = await createClient();

        expect(await client.refresh(), isFalse);
        await pumpEventQueue();

        expect(client.identity, isNull);
        expect(await OpenIdIdentity.load(), isNull);
        expect(events.map((e) => e.type), [AuthEventTypes.NotLoggedIn]);
      });
    }
  });

  // Runs on fake time, so a wait inside create() shows up as a failure and the
  // real retry delay costs nothing.
  group('startup with an expired token', () {
    for (final (name, fail) in <(String, http.Response Function())>[
      (
        'the token endpoint refuses the connection',
        () => throw const SocketException('Connection refused'),
      ),
      (
        'a proxy answers 502 with an HTML body',
        () => http.Response('<html>Bad Gateway</html>', HttpStatus.badGateway),
      ),
    ]) {
      testWidgets('keeps the identity and recovers when $name', (tester) async {
        await _saveIdentity(
          expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
        );
        var available = false;
        var tokenRequests = 0;
        final httpClient = MockClient((request) async {
          if (request.url.path != '/token') {
            return http.Response(
              jsonEncode(_discoveryDocument('https://idp.example')),
              HttpStatus.ok,
            );
          }
          tokenRequests++;
          if (!available) return fail();
          return http.Response(
            jsonEncode({
              'access_token': 'recovered-access-token',
              'token_type': 'Bearer',
              'expires_in': 3600,
              'id_token': _testIdToken,
              'refresh_token': 'recovered-refresh-token',
            }),
            HttpStatus.ok,
          );
        });

        OpenIdConnectClient? client;
        final events = <AuthEvent>[];
        unawaited(
          http.runWithClient(() async {
            client = await OpenIdConnectClient.create(
              discoveryDocumentUrl:
                  'https://idp.example/.well-known/openid-configuration',
              clientId: 'client-id',
              encryptionKey: 'unused',
            );
            client!.changes.listen(events.add);
          }, () => httpClient),
        );
        for (var i = 0; client == null && i < 100; i++) {
          await tester.pump();
        }

        expect(client, isNotNull, reason: 'create() must not wait');
        expect(tokenRequests, 1, reason: 'the refresh token is sent once');
        expect(client!.currentEvent!.type, AuthEventTypes.Error);
        expect(client!.identity!.refreshToken, 'refresh-token');
        expect(client!.hasTokenExpired, isTrue);
        expect((await OpenIdIdentity.load())!.refreshToken, 'refresh-token');

        // The outage lasts two minutes; the client recovers without help.
        await tester.pump(const Duration(minutes: 2));
        expect(events.map((e) => e.type), everyElement(AuthEventTypes.Error));
        available = true;
        await tester.pump(const Duration(minutes: 3));
        expect(events.last.type, AuthEventTypes.Refresh);
        expect(client!.identity!.accessToken, 'recovered-access-token');
        expect(
          (await OpenIdIdentity.load())!.refreshToken,
          'recovered-refresh-token',
        );
        client!.dispose();
      });
    }
  });

  group('offline startup with a redirect url', () {
    for (final (name, expiresIn, event) in [
      ('a valid token', const Duration(hours: 1), AuthEventTypes.Success),
      ('an expired token', const Duration(minutes: -5), AuthEventTypes.Error),
    ]) {
      testWidgets('does not wait, with $name', (tester) async {
        await _saveIdentity(expiresAt: DateTime.now().toUtc().add(expiresIn));
        var requests = 0;
        final (client, error) = await _createOffline(
          tester,
          MockClient((request) async {
            requests++;
            throw const SocketException('Network is unreachable');
          }),
        );

        expect(error, isNull);
        expect(client, isNotNull, reason: 'create() must not wait');
        // An expired token adds the request made for its refresh.
        expect(requests, expiresIn.isNegative ? 2 : 1);
        expect(client!.currentEvent!.type, event);
        expect(client.identity, isNotNull);
        expect(await OpenIdIdentity.load(), isNotNull);
        client.dispose();
      });
    }

    testWidgets('gives up on a discovery request that hangs', (tester) async {
      await _saveIdentity(
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );
      final (client, error) = await _createOffline(
        tester,
        MockClient((request) => Completer<http.Response>().future),
        limit: const Duration(seconds: 16),
      );

      expect(error, isNull);
      expect(client!.currentEvent!.type, AuthEventTypes.Success);
      client.dispose();
    });
  });
}

/// Runs [create] with a redirect url on fake time against [httpClient], giving
/// it [limit] to complete.
Future<(OpenIdConnectClient?, Object?)> _createOffline(
  WidgetTester tester,
  http.Client httpClient, {
  Duration limit = Duration.zero,
}) async {
  OpenIdConnectClient? client;
  Object? error;
  unawaited(
    http.runWithClient(() async {
      try {
        client = await OpenIdConnectClient.create(
          discoveryDocumentUrl:
              'https://idp.example/.well-known/openid-configuration',
          clientId: 'client-id',
          encryptionKey: 'unused',
          redirectUrl: 'http://localhost:4000/callback',
        );
      } catch (e) {
        error = e;
      }
    }, () => httpClient),
  );
  for (var i = 0; i < 100; i++) {
    await tester.pump();
  }
  if (limit > Duration.zero) await tester.pump(limit);
  for (var i = 0; i < 100; i++) {
    await tester.pump();
  }
  return (client, error);
}

void _writeRecoveredTokens(
  HttpRequest request, {
  int expiresIn = 3600,
  String refreshToken = 'recovered-refresh-token',
}) {
  request.response.headers.contentType = ContentType.json;
  request.response.write(
    jsonEncode({
      'access_token': 'recovered-access-token',
      'token_type': 'Bearer',
      'expires_in': expiresIn,
      'id_token': _testIdToken,
      'refresh_token': refreshToken,
    }),
  );
}

/// Delegates discovery to a real client but fails token requests the way a
/// refused connection does.
class _RefusingTokenClient extends http.BaseClient {
  _RefusingTokenClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request.url.path == '/token') {
      throw http.ClientException(
        'SocketException: Connection refused',
        request.url,
      );
    }
    return _inner.send(request);
  }
}

Map<String, Object?> _discoveryDocument(String issuer) => {
  'issuer': issuer,
  'jwks_uri': '$issuer/jwks',
  'authorization_endpoint': '$issuer/authorize',
  'token_endpoint': '$issuer/token',
  'userinfo_endpoint': '$issuer/userinfo',
};

Future<void> _saveIdentity({
  required DateTime expiresAt,
  String accessToken = 'access-token',
  String refreshToken = 'refresh-token',
  String? tenantId,
}) {
  return OpenIdIdentity(
    accessToken: accessToken,
    expiresAt: expiresAt,
    idToken: _testIdToken,
    tokenType: 'Bearer',
    refreshToken: refreshToken,
  ).save(tenantId: tenantId);
}

class _FakeTokenHttpClient extends Fake implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _FakeTokenHttpClientRequest(method: method, uri: url);
  }

  @override
  void close({bool force = false}) {}
}

class _FakeTokenHttpClientRequest extends Fake implements HttpClientRequest {
  _FakeTokenHttpClientRequest({required this.method, required this.uri});

  @override
  final String method;

  @override
  final Uri uri;

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  int contentLength = -1;

  final BytesBuilder _body = BytesBuilder();

  @override
  void add(List<int> data) {
    _body.add(data);
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _body.add(chunk);
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    expect(method, 'POST');
    expect(uri.path, '/token');

    final body = utf8.decode(_body.takeBytes());
    final values = Uri.splitQueryString(body);
    expect(values['grant_type'], 'password');
    expect(values['username'], 'alice');
    expect(values['password'], 'secret');
    expect(values['client_id'], 'client-id');

    return _FakeTokenHttpClientResponse(
      jsonEncode({
        'access_token': 'access-token',
        'token_type': 'Bearer',
        'expires_in': 3600,
        'id_token': _testIdToken,
        'refresh_token': 'refresh-token',
      }),
    );
  }
}

class _FakeTokenHttpClientResponse extends Fake implements HttpClientResponse {
  _FakeTokenHttpClientResponse(String body)
    : _bytes = utf8.encode(body),
      headers = _FakeHttpHeaders(contentType: ContentType.json);

  final List<int> _bytes;

  @override
  final HttpHeaders headers;

  @override
  int get statusCode => HttpStatus.ok;

  @override
  int get contentLength => _bytes.length;

  @override
  bool get persistentConnection => false;

  @override
  X509Certificate? get certificate => null;

  @override
  HttpConnectionInfo? get connectionInfo => null;

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  bool get isRedirect => false;

  @override
  String get reasonPhrase => 'OK';

  @override
  Future<Socket> detachSocket() {
    throw UnsupportedError('detachSocket is not supported in tests');
  }

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
}

class _FakeHttpHeaders extends Fake implements HttpHeaders {
  _FakeHttpHeaders({this._contentType});

  final Map<String, List<String>> _values = <String, List<String>>{};
  ContentType? _contentType;

  @override
  ContentType? get contentType => _contentType;

  @override
  set contentType(ContentType? value) {
    _contentType = value;
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name.toLowerCase()] = <String>[value.toString()];
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _values.forEach(action);
  }

  @override
  String? value(String name) {
    final values = _values[name.toLowerCase()];
    if (values == null || values.isEmpty) {
      return null;
    }

    return values.single;
  }
}
