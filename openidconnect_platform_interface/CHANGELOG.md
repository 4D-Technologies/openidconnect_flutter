# Change Log

## [3.1.1] - December 29th, 2026

- The project has moved to [Objective Holdings Inc.](https://github.com/Objective-Holdings-Inc/openidconnect_flutter). Links now point there. No code changes.
- The license changed from Apache 2.0 to the Objective Holdings Source-Available License 1.0 (`LicenseRef-Objective-Holdings-SAL-1.0`). It is not an open source license: organizations above US$30,000,000 in revenue or financing need a commercial license, and forks are not allowed. Earlier versions remain under Apache 2.0.

## [3.1.0] - October 16th 2026

- Align package version with `openidconnect` 3.1.x.

## [2.0.4] - October 16th 2026

- Raise the minimum supported SDK to Flutter 3.47 / Dart 3.13 ([#86](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/issues/86)).

## [2.0.3] - October 16th 2026

- `HttpResponseException` now exposes the OAuth `error` code from the HTTP response body when present, so callers can honor RFC 7009 `unsupported_token_type`.

## [2.0.2] - August 24th 2026

- Add a shared `openIdConnectLogger` that host apps can replace, using a `logger` 1.x/2.x-compatible constraint so upstream projects are not pinned to a single logger release.

## [2.0.1] - May 5th 2026

- Align the interface package on the `2.0.1` patch line for the federated publish flow.
- Note the removal of package-local `pubspec_overrides.yaml` files from the publishable platform packages so hosted dependency resolution is used during publish.

## [2.0.0] - April 30th 2026

- Breaking change: align the federated plugin family on the 2.x release line for the native-authentication migration.
- Keep the platform interface stable while promoting the major version to match the breaking behavior changes in endorsed implementations.

## [1.0.17] - April 1st 2025

- Update dependencies

## [1.0.16] - December 4th 2024

- Update dependencies

## [1.0.15] - February 7th 2024

- Update dependencies

## [1.0.14] - October 29th, 2023

- Update dependencies

## [1.0.13] - November 10th, 2022

- Update dependencies

## [1.0.11] - December 9th, 2021

- Add Build context to the authorizeInteractive method

## [1.0.4] - November 29th, 2021

- Update dependencies

## [1.0.3] - September 10th, 2021

- Update to Dart 2.14
- Add linting
- Fix mokito dependency being in the wrong area.

## 1.0.2

- Expanded the response for processStartup
- Add parameters for if a web login redirect loop should be used

## 1.0.1

- Add processStartup to handle web redirect loop.

## 1.0.0

- Initial Release
