# JourneySync v1.13.1 release report

## Scope

This release was produced by the repository release workflow. See
docs/PHASE_B_IMPLEMENTATION.md and docs/PHASE_B_SCREEN_INVENTORY.md for the
current UI foundation, product-integrity, screen coverage, and verification
limitations.

## Verified artifact

- Version: 1.13.1+31
- Package: com.journeysync.app
- APK: build/app/outputs/flutter-apk/app-sideload-release.apk
- Published APK: landing/public/journeysync.apk
- Size: 69850385 bytes
- SHA-256: 5CD0BE63DD872438AA50E8BF8B228122F7B8E58C9605D11126659437A697FCA8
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