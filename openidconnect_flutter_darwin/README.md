# openidconnect_flutter_darwin

Darwin (iOS and macOS) implementation for the Flutter OpenIdConnect package. For usage instructions please see <https://pub.dev/packages/openidconnect>.

Because this project is endorsed by the openidconnect project, you need not add it to your pubspec.yaml, only the root openidconnect dependency.

Flutter handles the Apple-side dependency integration for this plugin. The package includes both CocoaPods metadata (`darwin/openidconnect_flutter_darwin.podspec`) and a Swift Package Manager manifest (`darwin/openidconnect_flutter_darwin/Package.swift`) that point at the shared Darwin sources under `darwin/openidconnect_flutter_darwin/Sources/openidconnect_flutter_darwin`.

You should not add `openidconnect_flutter_darwin` to Xcode manually. Add the root `openidconnect` package to your Flutter app and let Flutter manage the Apple plugin linkage.

## Requirements

- Dart SDK: `>=3.13.0 <4.0.0`
- Flutter SDK: `>=3.47.0`
- iOS deployment target: `13.0`
- macOS deployment target: `10.15`

## Apple-platform configuration

Interactive authentication uses `ASWebAuthenticationSession` on both **iOS and macOS** through an in-plugin Dart FFI bridge. macOS `http://localhost` redirects still use a local loopback server because Apple's session API cannot bind HTTP localhost callbacks.

Required host-app setup:

1. For custom-scheme callbacks, add the scheme to `CFBundleURLTypes` in your app `Info.plist`.
2. For HTTPS callbacks, configure Universal Links / Associated Domains and the matching site-association file for your domain.
3. For sandboxed macOS apps, enable the network entitlements you need for outbound requests and, if using a localhost callback, loopback/server access.

The Darwin package no longer depends on an external Apple auth plugin; both the Swift Package Manager/CocoaPods packaging and the Apple interactive-auth bridge now live in this repository.

Helpful references:

- [Apple: Defining a custom URL scheme for your app](https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app)
- [Apple: Supporting associated domains](https://developer.apple.com/documentation/xcode/supporting-associated-domains)
- [Apple: Entitlements](https://developer.apple.com/documentation/bundleresources/entitlements)

iOS / macOS custom-scheme `Info.plist` snippet:

```xml
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleTypeRole</key>
        <string>Editor</string>
        <key>CFBundleURLName</key>
        <string>openidconnect.example</string>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>openidconnect.example</string>
        </array>
    </dict>
</array>
```

Sandboxed macOS apps that use localhost callbacks should typically enable:

```xml
<key>com.apple.security.network.client</key>
<true/>
<key>com.apple.security.network.server</key>
<true/>
```

What is **not** required just for this package:

- No camera permission strings
- No microphone permission strings
- No photo-library permission strings
- No Bluetooth/location permission strings

The example iOS and macOS apps in this repository show the `CFBundleURLTypes` setup for a custom-scheme callback.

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
