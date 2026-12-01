# JourneySync Phase B implementation report

## Status

Phase B foundation migration is implemented, but product-wide acceptance remains **partial** until the physical-device and live-backend matrix is completed. No Phase C work is included.

## Design direction implemented

The interface keeps JourneySync’s burnt orange, forest green, ivory, white, and semantic status colors. Gilroy remains limited to brand/display and telemetry moments; the platform sans-serif is used for reading and controls. The migrated visual language is a rider cockpit: clear status and primary action first, followed by compact grouped rows and metric rails. Standard surfaces are opaque and border-led. Blur, gradients, large shadows, all-caps headings, and oversized radii are no longer default decoration.

## Foundation changes

- `GlassCard` is retained as a compatibility name but now renders an opaque bordered surface; blur is not applied to ordinary content.
- Premium control labels use the platform text family and buttons no longer add routine blur or drop shadows.
- Section headings preserve authored sentence case and use a consistent hierarchy.
- Realtime connection animation stops when inactive and respects the OS reduced-motion preference.
- Shared layout constraints continue to support compact and wide viewports.
- Existing colors and backend/service boundaries were preserved.

## Product-truth corrections

- Removed the welcome screen’s phone action because phone OTP is outside the implemented authentication scope.
- Made the welcome flow explicitly describe Google authentication for sign-in and account creation.
- Replaced an inert Settings notification explanation with navigation to the real notification center.
- Removed the inert theme-control row.
- Added a duplicate-execution guard and visible busy state to sign-out.
- Removed fabricated rotating pack-status titles from the live ride HUD. The HUD now reports leader, updated, stale, or unavailable states from actual timestamps.
- Removed borrowed “Garmin” language from Profile and converted navigation/section labels to clear sentence case.
- Simplified notification surfaces without altering their coordinator, read state, or payload routing.

## Preserved implementation

The canonical app shell, Supabase integration, Google authentication, ride services, tracking/session pipeline, notification destination resolver, maps/routing providers, analytics engine, profile/garage persistence, permission services, and release tooling remain in place. Phase B does not replace functioning architecture or create mock data paths.

## Automated coverage added or updated

- Standard surfaces do not use `BackdropFilter`.
- Section labels retain sentence case.
- Welcome renders without the unsupported phone action.
- Welcome remains exception-free at compact and wide test sizes.
- Existing Phase A coverage continues to verify layout widths, font resolution, notification routing/payload rejection, duplicate notification-opening protection, and honest fuel lookup behavior.

## Acceptance still requiring real environments

- Google OAuth redirect and account creation against production Supabase.
- Foreground/background tracking, process recovery, GPS drift, and battery behavior on physical Android hardware.
- Live multi-user lobby, group location transmission, SOS recipient behavior, and realtime reconnects.
- Firebase push delivery and notification-open behavior from terminated/background states.
- Map/routing/place provider behavior across poor connectivity and real movement.
- Camera/gallery/profile media behavior on supported Android versions.

Automated checks can establish build and deterministic UI behavior; they do not substitute for those tests.
