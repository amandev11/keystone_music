# Aurora Flutter build progress

Last checked on 2026-11-30 with Flutter 3.47.9 and Dart 3.13.7.

| Target | Latest local result |
| --- | --- |
| Web | Release build passed. Serve the contents of `build/web/`. |
| Windows x64 | Release build passed. Keep `build/windows/x64/runner/Release/aurora_music.exe` together with the DLLs and data directory. |
| Android | The release APK compiled for ARM, ARM64 and x64 on this host after aligning the library compile SDK with API 36. Production signing is separate from compilation. |
| iOS and macOS | Native compilation pending on a macOS runner with Xcode. |
| Linux | Native compilation pending on a Linux runner. WSL is unavailable on this host. |

## Verification

- The locked dependencies resolved offline. The project declares the Dart 3.13 and Flutter 3.47 minimums required by the lockfile.
- Dart analysis completed with zero diagnostics. The widget test passed on the Windows host and covers navigation through the app’s page header.
- The native audio transport is conditionally imported. The web release uses just_audio and compiles without loading native mpv commands.
- The Android manifest contains all 60 launcher aliases, with one default enabled. The setup overlay and app agree on widget resources. The 57 checked Android and Apple XML files parsed successfully.
- All four Android libmpv 1.1.8 JARs in `build/media_kit_libs_android_audio/v1.1.8/` previously matched the plugin checksums. Preserve this cache for the APK retry.
- The Windows build used cached mpv and NuGet dependencies, a writable Flutter SDK copy, and MSBuild file tracking disabled for the managed workspace.
- The GitHub Actions workflow includes builds for all six targets. Its web job runs static analysis and the widget test. Remote job results and playback on devices remain unverified.

## Rebuild and sign Android

Use a host with readable Android SDK platform 36, the project’s NDK and build tools, and writable Flutter, Gradle, and plugin caches. From the project root run:

```powershell
flutter pub get --enforce-lockfile
flutter build apk --release --target-platform android-arm,android-arm64,android-x64
```

Local release assembly produces `build/app/outputs/flutter-apk/app-release.apk`. Sign it with a release keystore before installation or distribution. The GitHub publishing job needs repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. Non-publishing CI builds retain an explicitly labeled unsigned APK. Production signing and device installation were not tested.

## Security Items to Review

- [x] Removed hardcoded PO-token credentials. Default builds skip the optional service; the current playback plan uses tokenless clients.
- [ ] Verify playback and optional PO-token handling on Apple devices.
- [ ] Review network request validation and ProGuard rules for reflection-heavy dependencies.

Default playback needs no PO credentials. The app no longer reads `AURORA_PO_API_KEY` or `AURORA_PO_REQUEST_KEY`. Never pass private keys through `--dart-define`. Rotate credentials used in older distributed builds.

Optional Apple diagnostics accept only a public HTTPS origin, `AURORA_PO_RELAY_ORIGIN`. A separately operated relay must handle `POST /Create` with `[]` and `POST /GenerateIT` with `[snapshot]`, prepend the upstream request key, supply the API key server-side, and return the upstream body. The operator must enforce access controls and quotas. No relay was deployed or tested.

The playlist importer now checks scheme, host and port. The example CORS worker refuses redirects outside its control. The local audio proxy uses random route tokens. Offline deletion resolves stored filenames under the app's downloads directory. Three Flutter tests passed, including a mocked HTTP regression for playlist host validation. Separate offline checks passed for the worker's method, port and redirect restrictions.

---
