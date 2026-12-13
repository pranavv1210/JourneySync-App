# JourneySync v1.17.6 release report

## Scope

This release was produced by the repository release workflow. See
docs/PHASE_B_1_IMPLEMENTATION.md, docs/PHASE_B_1_SCREEN_ACCEPTANCE.md, and
docs/SUBSCRIPTION_ARCHITECTURE.md for the current dark UI foundation,
screen-level acceptance evidence, subscription status, and limitations.

## Verified artifact

- Version: 1.17.6+44
- Package: com.journeysync.app
- APK: build/app/outputs/flutter-apk/app-sideload-release.apk
- Published APK: landing/public/journeysync.apk
- Size: 70929364 bytes
- SHA-256: BA9B02C285B4117B584A5FE090347D2F2FC06D2C1E0FBB484D1B1EF7D1F2BDBA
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