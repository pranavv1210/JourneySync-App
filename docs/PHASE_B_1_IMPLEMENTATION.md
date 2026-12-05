# JourneySync Phase B.1 implementation report

## Verdict

**Partially complete.** JourneySync now ships a dark-only application theme, dark Android launch surface, dark shared controls, and a truthful Free/Pro subscription foundation. The public account flow and subscription overview were inspected on an Android 15 emulator. Authenticated product screens inherit the new dark system and pass automated rendering tests where covered, but are not marked visually complete because no valid authenticated acceptance account or live ride dataset was available.

## Implemented

- Replaced the light `ThemeData` and white/ivory application surfaces with a single dark theme based on near-black, charcoal, existing JourneySync orange, forest green, warm ivory text, and semantic colors.
- Forced `ThemeMode.dark`; no light or automatic system theme remains.
- Changed Android launch and normal window themes to dark backgrounds, removing the white cold-start flash.
- Changed shared outline buttons from white fills to charcoal surfaces.
- Preserved Gilroy for branded display and telemetry while retaining platform sans-serif for controls and reading text.
- Preserved Supabase, Google authentication, navigation, ride recording, realtime, GPS, maps, notifications, and database contracts.
- Added JourneySync Free and JourneySync Pro overview/status UI from Settings.
- Added a subscription gateway boundary whose Pro state is valid only when its entitlement source is server verified.
- Added honest unavailable states for purchase, management, and restoration because Google Play Billing and server verification are not configured.
- Kept ride recording, essential route planning, group rides, SOS, safety, basic sharing, Profile, and Garage in Free.
- Preserved the existing real-data ride-summary sharing implementation (`share_plus` and rendered route/stat poster). No fake activity data or fake purchase outcome was introduced.

## Visual direction

The application now uses a night-ride instrument-panel hierarchy: near-black road background, charcoal lifted surfaces, warm ivory primary text, orange action/focus, and green connection/safety cues. Orange is not used as a general surface color. Borders distinguish groups without returning to white cards or routine blur.

## Runtime evidence

Android 15 emulator captures are stored outside the repository at:

- `C:\Users\Pranav\AppData\Local\Temp\journeysync-phase-b1\splash-fixed.png`
- `C:\Users\Pranav\AppData\Local\Temp\journeysync-phase-b1\entry-fixed.png`
- `C:\Users\Pranav\AppData\Local\Temp\journeysync-phase-b1\signin.png`
- `C:\Users\Pranav\AppData\Local\Temp\journeysync-phase-b1\create.png`
- `C:\Users\Pranav\AppData\Local\Temp\journeysync-phase-b1\subscription.png`

The subscription capture used a temporary preview entry that was removed immediately afterward. The production app entry is `SplashScreen`.

## Remaining acceptance work

- Run an authenticated screen-by-screen visual tour with representative profiles, garage records, rides, groups, notifications, and route data.
- Test active recording and safety controls on physical hardware while moving.
- Validate large Android font scales, keyboards, and permission sheets on the supported device matrix.
- Integrate Google Play Billing with server-side purchase-token validation before enabling purchase, manage, or restore actions.
- Validate real multi-user group tracking, push delivery, SOS recipients, background recovery, and provider degradation.
