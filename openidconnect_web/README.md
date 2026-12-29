# openidconnect_web

Web implementation for the Flutter OpenIdConnect package. For usage instructions please see <https://pub.dev/packages/openidconnect>.

Because this project is endorsed by the openidconnect project, you need not add it to your pubspec.yaml, only the root openidconnect dependency.

## Requirements

- Dart SDK: `>=3.13.0 <4.0.0`
- Flutter SDK: `>=3.47.0`
- A secure browser context (`https:` or `http://localhost`) for secure storage support

## Web configuration

1. Copy `callback.html` from this package into the `web/` folder of your app.
2. Register the exact callback URL with your identity provider.
3. Use the popup flow when authentication begins from a direct user gesture.
4. Use the redirect-loop flow when the popup would be blocked, and complete the result via `OpenIdConnect.processStartup(...)` or `OpenIdConnectClient.create(...)` after the app reloads.

There are no Android/iOS-style permission prompts or plist settings for the web package, but browsers do require a secure context for the storage APIs used by the package.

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
