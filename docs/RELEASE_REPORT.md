# JourneySync v1.17.11 release report

## Scope

This release was produced by the repository release workflow. See
docs/PHASE_B_1_IMPLEMENTATION.md, docs/PHASE_B_1_SCREEN_ACCEPTANCE.md, and
docs/SUBSCRIPTION_ARCHITECTURE.md for the current dark UI foundation,
screen-level acceptance evidence, subscription status, and limitations.

## Verified artifact

- Version: 1.17.11+49
- Package: com.journeysync.app
- APK: build/app/outputs/flutter-apk/app-sideload-release.apk
- Published APK: landing/public/journeysync.apk
- Size: 71537707 bytes
- SHA-256: 7BB20CA97157E37C463BF0974F020394CA6CAEEEB93ECE5362AFC11A70EE3188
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