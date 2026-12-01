# JourneySync v1.13.0 release report

## Scope

This release was produced by the repository release workflow. See
docs/PHASE_B_IMPLEMENTATION.md and docs/PHASE_B_SCREEN_INVENTORY.md for the
current UI foundation, product-integrity, screen coverage, and verification
limitations.

## Verified artifact

- Version: 1.13.0+30
- Package: com.journeysync.app
- APK: build/app/outputs/flutter-apk/app-sideload-release.apk
- Published APK: landing/public/journeysync.apk
- Size: 69866775 bytes
- SHA-256: 80EE9E1C5BB59382700559FF9337DF6B55F2425695B01BE5AD4E756F163B195B
- Signature: PASS (apksigner verify)

## Automated verification

- Dart formatting: PASS
- Version consistency: PASS
- Flutter analysis: PASS
- Flutter tests: PASS
- Landing lint and encoding: PASS
- Landing production build: PASS
- APK metadata and signature: PASS
- Secret scan: PASS

## Manual verification limitations

This workflow does not prove Google OAuth provider configuration, Firebase push
delivery, production Supabase state, physical-device background tracking, or
multi-rider behavior. Those require live accounts and device-based acceptance
testing.