# JourneySync Phase A implementation

Phase A establishes a maintainable application and design foundation without
replacing JourneySync's existing Flutter, Supabase, Android, map, or release
infrastructure.

## Architecture

- Stateful feature screens continue to own short-lived presentation state.
- `ActiveRideCoordinator`, `RealtimeCoordinator`, and
  `NotificationCoordinator` own cross-screen ride, connection, and notification
  state.
- Supabase access remains concentrated in services where practical. Phase A
  adds a dedicated notification-navigation boundary so Firebase callbacks and
  notification cards share one authenticated route resolver.
- Local preferences remain appropriate for UI preferences and lightweight
  caches. They are not considered a durable ride-track database.

## Design system

JourneySync retains its established burnt-orange, forest, ivory, white, and
status palette from `lib/theme/app_theme.dart`.

Gilroy ExtraBold is now explicitly treated as a display and numerical brand
face. Body, label, input, and control styles use the platform sans-serif so
Flutter can render genuine regular and semibold weights instead of synthesising
every style from the single bundled Gilroy ExtraBold file. The shared type scale,
spacing, radii, shadows, breakpoints, and responsive content widths remain in
the theme module.

`JourneyScreen` provides safe-area handling, compact-phone padding, readable
content bounds, and a quiet brand-colored page surface. Decorative gradients
and background ornaments were removed from this foundation so hierarchy comes
from content and spacing rather than repeated decoration.

## Product integrity

- Nearby fuel lookups no longer fabricate stations, brands, coordinates, or
  ratings when location or Overpass is unavailable. Callers receive an honest
  empty result and can present their existing empty/error state.
- Explore no longer presents unfinished future concepts as tappable product
  features.
- Main navigation now opens the actual rider profile from the Profile tab.
- Notification taps use JSON payloads and resolve SOS, active-ride,
  completed-ride, and lobby destinations consistently.

## Verification and limitations

Automated checks, APK identity/signature/hash information, landing build results,
deployment status, and the final release version are recorded in the release
report produced by the repository shipping workflow.

Production Supabase policy state, Google OAuth provider configuration, Firebase
delivery, multi-rider behavior, background tracking across OEM process death,
and physical-device riding behavior still require live-environment verification.

CI pins Flutter 3.29.3, matching the SDK used for the verified release. This
prevents an unreviewed future stable SDK from changing analyzer or build
contracts underneath an otherwise unchanged release.
