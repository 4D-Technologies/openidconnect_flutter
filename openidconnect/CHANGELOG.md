# Change Log

## [3.2.7] - December 29th, 2026

- The project has moved to [Objective Holdings Inc.](https://github.com/Objective-Holdings-Inc/openidconnect_flutter). Links now point there. No code changes.
- The license changed from Apache 2.0 to the Objective Holdings Source-Available License 1.0 (`LicenseRef-Objective-Holdings-SAL-1.0`). It is not an open source license: organizations above US$30,000,000 in revenue or financing need a commercial license, and forks are not allowed. Earlier versions remain under Apache 2.0.

## [3.2.6] - December 28th, 2026

- `login*`, `logout*`, `revokeTokens`, `refresh`, `clearIdentity` and `OpenIdIdentity.clear` now share one lock per tenant. They run one at a time, in the order called, across clients, tabs (secure contexts) and isolates. A call therefore waits for one already running, including a login the user has not finished.
- A refresh first takes up newer tokens another client stored for the same login.
- Discovery requests made by the client are given up after 15 seconds each, so an unanswered one cannot hold the lock.
- A login still waiting for the lock when its client is disposed throws `StateError`.
- `logoutInteractive` on the web reports `remoteFailure` when the popup is closed or blocked.
- Requires `openidconnect_web` 3.1.2, so that closing the web login popup releases the lock.
- `OpenIdIdentity.load`, `save` and `clear` called directly now take the same storage lock as `OpenIdConnectClient`, so they no longer read or overwrite a login that another tab or isolate is part way through storing.
- On native platforms, waiting for the storage lock no longer stalls for 5 seconds when the holder releases it at the same moment, and calls in one isolate get the lock in the order made.

## [3.2.5] - December 28th, 2026

- Storage is now also locked across browser tabs (Web Locks API, secure contexts only) and across isolates. A logout or `clearIdentity()` is recorded in storage, so a refresh running in another tab or isolate cannot store that login again.
- Token, device-authorization and revocation requests are abandoned after 30 seconds. A request that timed out is not sent again. `OpenIdConnect.tokenRequestTimeout` is the limit used, exposed for tests.
- A refresh token that arrives for a login that has since been logged out or cleared is revoked instead of only being discarded.
- `clearIdentity()` and a failed login leave a newer login stored by another client in place.

## [3.2.4] - December 24th, 2026

- Being offline no longer makes `create()` wait about 50 seconds. Startup and refresh request the discovery document once (up to three quick attempts at startup on the web), give up on a request after 15 seconds, and leave retrying to the client. `OpenIdConnect.getConfiguration` and the login and logout methods retry as before.
- On native platforms `create()` with a `redirectUrl` no longer throws when the discovery document cannot be requested: the stored identity is loaded and startup carries on. `configuration` is then `null` until a refresh, login or logout loads it. The web still throws.
- Each login now has a session id, stored with the identity and kept across token refreshes. `logout()` uses it to clear its own session even when another client has refreshed it, and to leave a newer login alone, whether or not the client has been disposed.
- Clients in the same app that share a `tenantId` now take turns using storage. When one logs a session out or calls `clearIdentity()`, the others holding it drop it and raise `AuthEventTypes.NotLoggedIn`.
- A client holding an older login no longer overwrites or clears a newer one when it refreshes. A refresh that finds a newer login stored raises `NotLoggedIn` and returns `false`.
- Logout also revokes the refresh token another client obtained for the same login.
- With `webUseRefreshTokens: false`, logout clears an identity picked up by `refresh()`. This does not reach other browser tabs or isolates.

## [3.2.3] - December 24th, 2026

- `logout()` and `logoutInteractive()` that are still running when their client is disposed no longer clear a different identity (one with other tokens) that a newer client stored in the meantime.

## [3.2.2] - December 24th, 2026

- Fixes [#103](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/103): `OpenIdConnectClient.create()` no longer signs the user out when the stored access token has expired and the refresh fails for a transient reason. The identity and refresh token are kept, `AuthEventTypes.Error` is raised instead of `NotLoggedIn`, and with `autoRefresh` the usual retries are scheduled. A retry that succeeds raises `AuthEventTypes.Refresh`.
- After such a startup `identity` is not null while `hasTokenExpired` is `true`. Check `hasTokenExpired`, `isLoggedIn()` or `verifyToken()` before treating the session as usable.
- A refresh token rejected at startup still clears the identity and raises only `AuthEventTypes.NotLoggedIn`.
- A `400` or `401` response to the discovery request is no longer mistaken for a rejected refresh token, at startup or in `refresh()`.
- A discovery response that is not a discovery document (such as a captive portal page) during a refresh is treated as a transient failure instead of throwing an `ArgumentError` out of `create()`, `refresh()` or the automatic retry. `create()` with a `redirectUrl` still throws when the discovery document cannot be loaded.
- A refresh that is still in flight when the client is disposed no longer clears or overwrites an identity stored by a newer client, schedules further refreshes, or throws `StateError`.
- Fixes [#102](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/102): `OpenIdConnect.refreshToken` sends the refresh request once instead of up to 8 times. A 502/503/504 no longer makes the HTTP layer resend a refresh token that the provider may already have used, and `create()` and `refresh()` no longer wait about 50 seconds while the token endpoint is down. Code that calls `OpenIdConnect.refreshToken` directly, or uses `autoRefresh: false`, now sees such a failure on the first attempt and decides itself when to try again.
- `OpenIdConnectClient.maxRefreshRetries` is now 7 instead of 3 (2s, 4s, 8s, ... 128s), so that with `autoRefresh` the client still recovers by itself from an outage of a few minutes now that the HTTP layer no longer retries.
- A login that fails after its client was disposed no longer clears an identity stored by a newer client.
- Document what `create()` does when the discovery document cannot be loaded.

## [3.2.1] - November 14th, 2026

- Fixes [#98](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/98): `OpenIdConnectClient.refresh()` no longer signs the user out when the access token has expired and the refresh request fails for a transient reason (connection refused, timeout, 5xx / proxy error, 429, non-JSON or malformed token response). The identity and refresh token are kept and `AuthEventTypes.Error` is raised.
- The identity is cleared and `AuthEventTypes.NotLoggedIn` raised only when the authorization server rejects the refresh: any `401`, or a `400` whose body carries an OAuth error code (`invalid_grant`, `invalid_client`, `invalid_scope`, `interaction_required`, ...). A `400` without an OAuth error (proxy/WAF page, plain text) or with `temporarily_unavailable` / `server_error` is treated as transient.
- With `autoRefresh` enabled, a transient refresh failure is retried automatically up to 3 times with exponential backoff (2s, 4s, 8s). `OpenIdConnectClient.maxRefreshRetries` exposes the limit. The next explicit `refresh()` starts a fresh set of retries.
- Startup (`create`) with an expired identity whose refresh fails now discards the expired identity and raises only `AuthEventTypes.NotLoggedIn`; it does not retry or raise `Error`.
- The `identity` getter may return an identity whose access token has expired after a transient failure; check `hasTokenExpired`, `isLoggedIn()` or `verifyToken()` before using it.
- A refresh that was in flight when `logout()` or a new login happened no longer touches the newer session.

## [3.2.0] - November 12th, 2026

- Interactive login on iOS and macOS uses `ASWebAuthenticationSession` through in-repo Dart FFI. macOS `http://localhost` redirects remain on loopback.
- Interactive login on Windows uses a WebView2 window through in-repo Dart FFI. Android Auth Tab and the Linux/Web browser flows are unchanged.
- The example app defaults to the public Duende IdentityServer demo (`interactive.public`, authorization code + PKCE) and can switch or add other IdPs at runtime. A built-in SondaHub playground profile covers password grant, which Duende’s public clients and oidcdebugger.com do not enable.
- Live e2e tests hit the Duende demo for discovery, authorization-code + PKCE, device-code metadata, refresh, userinfo, revocation, and logout, and SondaHub for a successful password grant.
- Device-code responses accept RFC 8628 `verification_uri` in addition to `verification_url`.
- HTML responses that start with `<!DOCTYPE` are treated as empty JSON instead of crashing token/logout parsing.

## [3.1.3] - November 12th, 2026

- Fixes [#94](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/94): `OpenIdConnectClient.changes` is a broadcast stream so multiple listeners can subscribe without throwing `Bad state: Stream has already been listened to`. The stream does not replay past events; use `currentEvent` for the latest event, including startup `NotLoggedIn` / `Success`.

## [3.1.2] - October 21st, 2026

- Fixes [#91](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/91): `OpenIdConnectClient.create` no longer aborts when web secure storage rejects a persisted master key or ciphertext with a browser `DOMException`. Unreadable stored credentials are discarded and the client starts logged out.
- Web secure storage shares in-flight master-key recovery so concurrent identity writes after a corrupt key stay readable.

## [3.1.1] - October 16th, 2026

- Align endorsed platform packages and the platform interface on `3.1.0`.

## [3.1.0] - October 16th, 2026

- Raise the minimum supported SDK to Flutter 3.47 / Dart 3.13 ([#86](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/86)).
- Import `package:flutter/widgets.dart` instead of `package:flutter/material.dart`. The plugin does not depend on `material_ui`.
- Migrate the example app and test harness to `package:material_ui`.
- Endorsed Android, Darwin, and Linux implementations now publish as `openidconnect_flutter_android`, `openidconnect_flutter_darwin`, and `openidconnect_flutter_linux`. Host apps that depend only on `openidconnect` do not need extra dependency changes. The Android callback activity remains `io.concerti.openidconnect_android.OpenIdConnectCallbackReceiverActivity`.

## [3.0.1] - October 16th, 2026

- Fixes [#85](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/85): `logout()`, `logoutInteractive()`, and `revokeTokens()` accept an optional identity snapshot so revocation still runs after `clearIdentity()`.
- In-flight logout clears local identity only when it still belongs to that session, so a detached logout cannot wipe a newer login.
- RFC 7009 revocation sends the refresh token when present, otherwise the access token, and never the ID token. `unsupported_token_type` is treated as a successful skip for that token.
- Refresh responses that omit `refresh_token` keep the original refresh token (RFC 6749).

## [3.0.0] - August 24th, 2026

- Breaking change: `logout()` and `logoutInteractive()` now return a `LogoutResult` with `status` and `message` instead of throwing or returning only a redirect URL.
- Clear persisted identity during `logout()` and `logoutInteractive()` even when remote logout or token revocation fails, logging the remote failure and reporting it as `LogoutStatus.remoteFailure`.
- Route package logging through the shared `openIdConnectLogger`, replacing ad-hoc `debugPrint` usage and covering login, refresh, logout, and HTTP failure paths.
- Depend on `logger` `>=1.0.0 <3.0.0` via the platform interface so host apps can keep either logger 1.x or 2.x.

## [2.0.1] - May 21st, 2026

- Remove the external `native_authentication` dependency from the Darwin package and replace it with an in-repo Apple browser-session bridge while preserving macOS localhost callback support.
- Remove the external `native_authentication` dependency from the Android, Linux, and Windows endorsed packages by moving their interactive-auth support into this repository.
- Update the Android callback receiver documentation and sample manifests to use the in-repo `openidconnect_flutter_android` callback activity.
- Update the endorsed Android, Linux, and Windows dependency constraints to their publish-ready in-repo interactive-auth patch releases.

## [2.0.0] - April 30th, 2026

- Breaking change: migrate interactive native authentication to system-browser/native-agent flows via `native_authentication` instead of embedded web views.
- Breaking change: endorse dedicated Android, Darwin, Linux, Web, and Windows federated platform packages under the 2.x line.
- Breaking change: replace `flutter_secure_storage` with in-repo federated secure storage implementations and require re-login for existing stored sessions under the 2.x line.
- Document platform setup requirements for `2.x`, including Android callback receiver wiring, Apple `CFBundleURLTypes`/Associated Domains notes, web callback handling, and platform minimum version floors.
- Add direct links to the official Apple and Android callback/deep-link setup documentation.
- Add copy-paste Android manifest, Apple `Info.plist`, and macOS entitlement snippets to the README.
- Improve OpenID Connect code-flow correctness by separating authorization request parameters from token-endpoint-only parameters.
- Add request state generation/validation for interactive authorization callbacks and preserve `id_token` across refresh responses when providers omit it.
- Fix interactive logout to honor the requested `postLogoutRedirectUri` and align request construction with RP-Initiated Logout requirements.

## [1.0.47] - April 30th, 2026

- Replace `encrypt_shared_preferences` with `flutter_secure_storage` for token persistence.
- Keep `initalizeEncryption(...)` and the client `encryptionKey` parameter as backward-compatible no-ops during migration.

## [1.0.46] - March 30th, 2026

- Fix error handling issue

## [1.0.45] - March 26th, 2026

- Added timeout handling on refresh

## [1.0.44] - March 12th, 2026

- Update version dependencies.

## [1.0.43] - Nov 12th, 2025

- Enable lookup based on username claim for user name in the client.

## [1.0.42] - Nov 4th, 2025

- Fixes some servers will error if you attempt to revoke both refresh and access tokens. Now only revokes refresh if present. If no refresh token, revokes the access token instead.

## [1.0.41] - Nov 4th, 2025

- Fixes issue with logout revokation of tokens where backend is picky about having dual auth and adds optional parameter to override basic auth and pass as part of the form post if necessary throughout the pipeline.
- Fixes sequencing issue on logoutinteractive on event calling.

## [1.0.40] - Oct 31st, 2025

- Fixes logout in the client so that it works in all cases other than code flow (this replaces the hack for keycloak). Use revokeToken for non-code flow if you aren't using the client library.
- Adds logoutInteractive for code flow in the client (you can do this manually using the new types as well)
- Fixes issue with isLoggedIn() so that it returns correctly when the token isn't expired.
- Fixes cancellation of the renew timer in the client

## [1.0.39] - Oct 31st, 2025

- Enables the logging out event

## [1.0.38] = August 1st, 2025

- Fix issue on logout with timing
- Fix issue with clearing shared storage if there were items with . in them via dependency update.
- Update dependencies

## [1.0.37] = April 1st, 2025

- Update dependencies

## [1.0.36] = Deceimber 9th, 2024

- Refactor client library location

## [1.0.34] = Deceimber 9th, 2024

- Switch to async for shared preferences

## [1.0.33] = Deceimber 9th, 2024

- Require the encryption string in client.

## [1.0.32] = Deceimber 9th, 2024

- Added static initalizeEncryption function on OpenIdConnect if not using the client to setup EncryptedSharedPreferences. You should set this to your app key if you use EncryptedSharedPreferences or generate a new 16 character key for OpenIdConnect.
- Added a parameter to the OpenIdConnectClient to set the encryption key so that there is no conflict for your apps. You should set this and not use the default.
- Cleaned up the example app to use the OpenIdConnectClient and make it more explicit what's going on.

## [1.0.31] - December 4th, 2024

- Add back the picture property on the identity

## [1.0.30] - December 4th, 2024

- Remove Flutter Secure Storage
- Update web support to not use dart:html for wasm support
- Updated crypto library to cryptography_plus as the old package was abandoned
- Enable Device Authorization code flow with code prompt for verification if you so desire. (#17)
- Fixed tokens not being saved when doing interactive without a popup (#30)

## [1.0.27] - February 7th, 2024

- Update dependencies

## [1.0.26] - October 29th, 2023

- Update dependencies

## [1.0.25] - November 16th, 2022

- Revert platform indicator as it was causing problems with windows

## [1.0.24] - November 10th, 2022

- Update example dependencies

## [1.0.23] - November 10th, 2022

- Update dependencies
- Explictly tell pub.dev that this library supports all platforms.

## [1.0.21] - December 10, 2021

- Update to Dart 2.15
- Attempt to use updated Dart functionality for pure dart plugins.

## [1.18-Beta.7] - September 10, 2021

- Update to Dart 2.14
- Add linting
- Fix various issues surfaced by linting

## [1.18-Beta.6] - September 1, 2021

- Update to Flutter Secure Storage Beta 5 which fixes various issues in linux.

## [1.0.18-Beta.5] - August 30, 2021

- Fix issue with retry logic in the case of time outs of 502,503,504 errors.
- Additional Handlers for device code flow.
- Handle parsing open id connect metadata in cases where no code flow is accepted by the server.

## [1.0.17-Beta.3] - August 24, 2021

- Fix issue with refresh() on OpenIdConnectClient.

## [1.0.17-Beta.2] - August 23, 2021

- Update Flutter Storage to 5.0.0 Beta-4 bug fixes.

## [1.0.17-Beta.1] - August 16, 2021

- Update Flutter Storage to 5.0.0 Beta-3 and enable shared defaults with Android using Secure File Storage on platform.

## [1.0.16-beta.4] - July 30 2021

- Update to use flutter_secure_storage 5.0.0-beta1 which removes all of the custom crypto functionality ensuring security and implementation for all platforms.

## [1.0.15] - July 30 2021

- Update the web endorsement to correct an issue with web cross compability.

## [1.0.14]

- Make plugin federated so that the sub implementations don't need to be referenced in a project's pubspec.yaml

## [1.0.13]

- Fix client logout() didn ot raise the NotLoggedInEvent
- chnaged getRefreshToken to verifyToken and made it return a bool if the token is valid. This will automatically refresh if the access token is expired and it can refresh, otherwise will return true if the token is valid and false if it isn't. This allows you to create a guard easily for all calls to your api for instance.

## [1.0.12]

- Add Web popup option to control if it uses redirect flow or popup on loginInteractive in client
- Add popup sizing override options on loginInteractive in client

## [1.0.11]

- Fix bug on authorizeInteractive where additionalProperties were ignored.
- Removes duplicate static method for completing code exchange.

## [1.0.10+1]

- Added testing for OpenIdentity save/load with encryption
- Fixed bugs in save/load for OpenIdentity
- Fix bug on processStartup on platforms other than web.

## [1.0.9+3]

- Fixed bug in client on process startup
- Fixed bug in save/load encrypted values in OpenIdConnectIdentity

### [1.0.8]

- Change how the client library is instantiated using the static future: OpenIdConnectClient.create to ensure that everything is initialized. This will prepare for handling web logins that use a redirect loop instead of a popup window and any other platform specific initialization code as necessary.
- Enables interactive login processStartup call for the interface.

### [1.0.7+1]

- Bug fix

### [1.0.7]

- Add currentEvent Property to the client

### [1.0.6]

- Initial release of OpenIdConnect for Flutter
