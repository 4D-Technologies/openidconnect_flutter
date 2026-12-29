# Changelog

## [3.1.2] - December 29th, 2026

- The project has moved to [Objective Holdings Inc.](https://github.com/Objective-Holdings-Inc/openidconnect_flutter). Links now point there. No code changes.
- The license changed from Apache 2.0 to the Objective Holdings Source-Available License 1.0 (`LicenseRef-Objective-Holdings-SAL-1.0`). It is not an open source license: organizations above US$30,000,000 in revenue or financing need a commercial license, and forks are not allowed. Earlier versions remain under Apache 2.0.

## 3.1.1 - November 14th 2026

- Verified interactive login on Linux (system browser + loopback, authorization code + PKCE) against the Duende demo, plus `flutter build linux` for the example app ([#96](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/96)).
- Document the explicit-port requirement for loopback redirect URLs, the 5-minute timeout, and the libsecret build dependency.
- Add a test that a timed-out login releases the loopback port.

## 3.1.0 - October 16th 2026

- Align package version with `openidconnect` 3.1.x.

## 2.0.4 - October 16th 2026

- Publish this implementation as `openidconnect_flutter_linux`. The previous pub.dev name is not owned by this publisher.
- Raise the minimum supported SDK to Flutter 3.47 / Dart 3.13 ([#86](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/86)).

## 2.0.3 - August 24th 2026

- Log Linux loopback authentication bind and browser-launch failures through the shared `openIdConnectLogger`.

## 2.0.2 - May 21st 2026

- Remove the external `native_authentication` dependency and replace it with an in-repo loopback-browser implementation for Linux interactive authentication.
- Add direct tests for the Linux redirect parsing and loopback flow support helpers.

## 2.0.1 - May 5th 2026

- Remove the package-local `pubspec_overrides.yaml` so publish and consumer resolution use hosted dependencies.
- Update the platform-interface dependency to the `2.0.1` patch line for the federated publish flow.

## 2.0.0 - April 30th 2026

- Breaking change: first stable Linux release for the 2.x federated package line using `native_authentication` loopback flows.
- Document the required loopback redirect configuration for Linux interactive authentication.

## 0.0.1

- Initial Linux implementation for OpenIdConnect using native_authentication.
