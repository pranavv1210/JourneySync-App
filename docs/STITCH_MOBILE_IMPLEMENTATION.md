# JourneySync mobile Stitch implementation reference

This document records the supplied Stitch mobile designs as the UI source of truth. The mobile designs target a 390 logical-pixel viewport (320–480 supported), 16px page gutters, 8px spacing rhythm, 16px primary-card radius, 12px controls, safe-area insets, and a persistent five-destination navigation shell where shown.

## Design tokens

- Background: `#10110F`
- Surface / elevated surface: `#191B18` / `#222521`
- Primary / highlight: `#D97706` / `#FA9129`
- Group-safe: `#1B5E20` / `#5DA059`
- Text: `#F4EFEA`, secondary `#ACABA8`
- Error / SOS: `#DE3730`
- Typography: Archivo for display and prominent telemetry; Commissioner for body/UI; Spline Sans Mono for codes, coordinates and tabular telemetry.
- Shape: 8px compact chips, 12px inputs/buttons, 16px primary cards/sheets, pill status indicators.
- Motion: restrained 120ms state transitions and 240ms surface entry; no distracting motion during active riding.

## Mobile screen inventory (all 43 are in scope)

1. Splash screen — `lib/screens/splash_screen.dart`
2. Setup error — `lib/screens/setup_error_screen.dart`
3. Welcome/login — `lib/screens/login_screen.dart`
4. Sign in — `lib/screens/sign_in_screen.dart`
5. Create account — `lib/screens/create_account_screen.dart`
6. Legal document — `lib/screens/legal_document_screen.dart`
7. Home — `lib/screens/home_screen.dart`
8. Explore — `lib/screens/explore_screen.dart`
9. Explore solo — `lib/screens/explore_solo_screen.dart`
10. Map — `lib/screens/map_screen.dart`
11. Nearby essentials — `lib/screens/nearby_essentials_screen.dart`
12. Nearby rides — `lib/screens/nearby_rides_screen.dart`
13. Create ride — `lib/screens/create_ride_screen.dart`
14. Plan together — `lib/screens/plan_together_screen.dart`
15. Ride lobby — `lib/screens/ride_lobby_screen.dart`
16. Ride now — `lib/screens/ride_now_screen.dart`
17. Ride mode — `lib/screens/ride_mode_screen.dart`
18. Ride mode settings — `lib/screens/ride_mode_settings_screen.dart`
19. SOS alert — `lib/screens/sos_alert_screen.dart`
20. Ride summary — `lib/screens/ride_summary_screen.dart`
21. My rides — `lib/screens/my_rides_screen.dart`
22. Ride history — `lib/screens/ride_history_screen.dart`
23. Notification center — `lib/screens/notification_center_screen.dart`
24. Profile — `lib/screens/profile_screen.dart`
25. Edit profile — `lib/screens/edit_profile_screen.dart`
26. Settings — `lib/screens/settings_screen.dart`
27. Admin dashboard — `lib/screens/admin_dashboard_screen.dart`
28. Authenticated application shell — `lib/widgets/app_main_bottom_nav.dart`
29. Location permissions — `lib/screens/location_permissions_setup_screen.dart`
30. Activity feed — `lib/screens/activity_feed_screen.dart`
31. Activity detail — `lib/screens/activity_detail_screen.dart`
32. Rider public profile — `lib/screens/rider_public_profile_screen.dart`
33. Group ride details — `lib/screens/group_ride_details_screen.dart`
34. Join request status — `lib/screens/join_request_status_screen.dart`
35. SOS incident status — `lib/screens/sos_incident_status_screen.dart`
36. Privacy/activity visibility — `lib/screens/privacy_activity_visibility_screen.dart`
37. JourneySync plans — `lib/screens/subscription_screen.dart`
38. User analytics admin — `lib/screens/admin_insight_screens.dart`
39. Ride analytics admin — `lib/screens/admin_insight_screens.dart`
40. Live operations admin — `lib/screens/admin_insight_screens.dart`
41. Engagement analytics admin — `lib/screens/admin_insight_screens.dart`
42. Reports/moderation admin — `lib/screens/admin_insight_screens.dart`
43. System health admin — `lib/screens/admin_insight_screens.dart`

## Data integrity and realtime acceptance criteria

- Never copy Stitch placeholder names, dates, rider counts, distances, routes, locations, profile details, map artwork, or statistics into the live app.
- Render authenticated user/profile data from Supabase; render ride, membership, route, alert, activity and notification data from their existing authorized sources.
- Live ride locations must come from device location permission and the existing live-location Realtime stream. Never fabricate GPS positions or rider markers.
- Subscribe to the relevant Supabase Realtime changes for mutable data, reconcile initial snapshots with events, handle reconnects, and dispose channels when screens leave scope.
- Every data-backed screen must have explicit loading, empty, error, and populated/live states. Empty/error states must not be filled with sample records.
- Keep RLS, existing schema contracts, auth/session handling, navigation and SOS safety behavior intact. Do not apply speculative production migrations as part of UI work.
- Preserve all existing actions and backend behavior while matching Stitch hierarchy, dimensions, typography, spacing, borders, iconography and component states.
- Validate each screen against its Stitch HTML at the 390px reference width and common compact/expanded widths before considering that screen complete.

## Source of truth

The supplied `stitch_journeysync_mobile_redesign.zip` contains the 43 mobile `code.html` designs and `journeysync_design_system.md`. These mobile designs—not the separate website designs—govern the Flutter app UI.