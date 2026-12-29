# openidconnect_flutter_android

Android implementation for the Flutter OpenIdConnect package. For usage instructions please see <https://pub.dev/packages/openidconnect>.

Because this project is endorsed by the openidconnect project, you need not add it to your `pubspec.yaml`, only the root `openidconnect` dependency.

## Requirements

- Dart SDK: `>=3.13.0 <4.0.0`
- Flutter SDK: `>=3.47.0`
- Android `minSdkVersion 23`

## Android configuration

Interactive authentication is handled by the in-repo Android bridge shipped with `openidconnect_flutter_android`, so your host app must configure the callback activity for the redirect URI you register with your identity provider.

Required host-app setup:

1. Add `io.concerti.openidconnect_android.OpenIdConnectCallbackReceiverActivity` to your Android manifest.
2. Add an intent filter matching your redirect URI.
3. Add `android.permission.INTERNET` if your app does not already declare it.
4. If you use HTTPS redirects instead of a custom scheme, configure Android App Links as well.

Helpful references:

- [Android: Create deep links](https://developer.android.com/training/app-links/deep-linking)
- [Android: Verify App Links](https://developer.android.com/training/app-links/verify-android-applinks)

For a custom scheme callback such as `openidconnect.example://callback`, the manifest `<data>` element should match the scheme/host accepted by your identity provider.

The example app in this repository includes a working manifest configuration.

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
