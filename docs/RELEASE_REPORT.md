# JourneySync v1.12.2 release report

## Scope

This release was produced by the repository release workflow. See
docs/PHASE_A_IMPLEMENTATION.md for the implemented architecture, design-system,
product-integrity, and verification scope.

## Verified artifact

- Version: 1.12.2+29
- Package: com.journeysync.app
- APK: build/app/outputs/flutter-apk/app-sideload-release.apk
- Published APK: landing/public/journeysync.apk
- Size: 69866913 bytes
- SHA-256: D1405DDC014874FB9D4AA75B0BDEF2B7DDDD85A3B01E4430C1DB89AD41985C01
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