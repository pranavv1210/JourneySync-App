# JourneySync v1.12.0 release report

## Scope

This release was produced by the repository release workflow. See
docs/PHASE_A_IMPLEMENTATION.md for the implemented architecture, design-system,
product-integrity, and verification scope.

## Verified artifact

- Version: 1.12.0+27
- Package: com.journeysync.app
- APK: build/app/outputs/flutter-apk/app-sideload-release.apk
- Published APK: landing/public/journeysync.apk
- Size: 69866919 bytes
- SHA-256: 859EF1274F34F4475A9C3DDD035A5E64F2DF12DC73EABAFF9ADC69F9CE4BC3A1
- Signature: PASS (apksigner verify)

## Automated verification

- Dart formatting: PASS
- Flutter analysis: PASS
- Flutter tests: PASS
- Landing lint and encoding: PASS
- Landing production build: PASS
- APK metadata and signature: PASS

## Manual verification limitations

This workflow does not prove Google OAuth provider configuration, Firebase push
delivery, production Supabase state, physical-device background tracking, or
multi-rider behavior. Those require live accounts and device-based acceptance
testing.