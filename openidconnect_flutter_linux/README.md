# openidconnect_flutter_linux

Linux implementation for the Flutter OpenIdConnect package. For usage instructions please see <https://pub.dev/packages/openidconnect>.

Because this project is endorsed by the openidconnect project, you need not add it to your pubspec.yaml, only the root openidconnect dependency.

## Requirements

- Dart SDK: `>=3.13.0 <4.0.0`
- Flutter SDK: `>=3.47.0`

## Linux configuration

Use an `http://localhost:port/path` redirect URL for Linux interactive authentication. The port is required; a URL without one is rejected.

Required host-app setup:

1. Register the exact loopback callback URL with your identity provider.
2. Ensure the app can open the system browser.
3. Ensure the local machine can receive the loopback callback on the configured port/path.
4. Install the libsecret development headers to build (for example `sudo apt install libsecret-1-dev`).

Interactive login waits up to 5 minutes for the redirect. If none arrives, it fails with `user_closed` and releases the port.

No Android/iOS-style manifest or plist changes are required by this package on Linux.

## License

This project is **source-available** under the
[Objective Holdings Source-Available License 1.0](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/blob/main/LICENSE.md) (`LicenseRef-Objective-Holdings-SAL-1.0`). It is not
open source.

- **Free to use** as a dependency of your own product or service, for individuals and for organizations whose group
  (the organization plus every company it controls, is controlled by, or shares control with), in its last completed
  fiscal year, had gross revenue of US$30 million or less **and** raised US$30 million or less in equity or debt
  financing.
- **Commercial license required** if either figure is above US$30 million. You have 90 days after the end of the fiscal
  year in which you crossed it. Contact `licensing@git.objective.holdings`.
- **No forks, ports or competing libraries**, for anyone, except a temporary fork used only to send us a pull request.
- **Contributions welcome** under our [Contributor License Agreement](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/blob/main/CLA.md). See [CONTRIBUTING.md](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/blob/main/CONTRIBUTING.md).

This summary is not the license. [LICENSE.md](https://github.com/Objective-Holdings-Inc/openidconnect_flutter/blob/main/LICENSE.md) is the binding text.

Versions published before 2026-12-29 (up to commit
`a36eae885084764cadfdd4ef84205cc4fe442095`) were released under the Apache License 2.0 and remain under it, for those versions
only.
