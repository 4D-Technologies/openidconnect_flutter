# Changelog

## [3.2.2] - December 29th, 2026

- The project has moved to [Objective Holdings Inc.](https://github.com/Objective-Holdings-Inc/openidconnect_flutter). Links now point there. No code changes.
- The license changed from Apache 2.0 to the Objective Holdings Source-Available License 1.0 (`LicenseRef-Objective-Holdings-SAL-1.0`). It is not an open source license: organizations above US$30,000,000 in revenue or financing need a commercial license, and forks are not allowed. Earlier versions remain under Apache 2.0.

## [3.2.1] - November 14th, 2026

- Release the native WebView2 session as soon as a login completes or is cancelled, so a new login started right away is no longer rejected with "An interactive authentication session is already in progress." ([#83](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/83)).
- Guard window-class registration now that a finishing window can overlap the next one.
- Verify the WebView2 login on a Windows host against the Duende demo (login, cancel, rapid re-login, concurrent request) and document the Windows decision record.

## [3.2.0] - November 12th, 2026

- Make interactive login a WebView2 authentication window by default, called through Dart FFI.
- Accept custom-scheme, HTTPS, and `http://localhost` redirect URIs intercepted by that window.

## [3.1.0] - October 16th, 2026

- Align package version with `openidconnect` 3.1.x.

## [2.0.4] - October 16th, 2026

- Raise the minimum supported SDK to Flutter 3.47 / Dart 3.13 ([#86](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/86)).

## [2.0.3] - August 24th, 2026

- Log Windows loopback authentication bind and browser-launch failures through the shared `openIdConnectLogger`.

## [2.0.2] - May 21st, 2026

- Remove the external `native_authentication` dependency and replace it with an in-repo loopback-browser implementation for Windows interactive authentication.
- Add direct tests for the Windows redirect parsing and loopback flow support helpers.

## [2.0.1] - May 5th, 2026

- Remove the package-local `pubspec_overrides.yaml` so publish and consumer resolution use hosted dependencies.
- Update the platform-interface dependency to the `2.0.1` patch line for the federated publish flow.

## [2.0.0] - April 30th, 2026

- Breaking change: replace the legacy `webview_windows`-based flow with `native_authentication` and join the 2.x federated package line.
- Document the loopback redirect requirements for Windows interactive authentication.

## [0.0.6] - December 10th, 2021

- Initial release for windows. This uses webview_windows for web view support.
