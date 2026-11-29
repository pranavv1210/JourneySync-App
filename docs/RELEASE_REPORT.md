# JourneySync v1.12.1 release report

## Scope

This release was produced by the repository release workflow. See
docs/PHASE_A_IMPLEMENTATION.md for the implemented architecture, design-system,
product-integrity, and verification scope.

## Verified artifact

- Version: 1.12.1+28
- Package: com.journeysync.app
- APK: build/app/outputs/flutter-apk/app-sideload-release.apk
- Published APK: landing/public/journeysync.apk
- Size: 69866908 bytes
- SHA-256: 4CA816BFB26BB40CD42500AD588D65E8DBAD060AEC456DE49BA557D82D36C34C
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