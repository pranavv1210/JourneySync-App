# Phase B functional verification

## Verified in source and automated tests

- The canonical authenticated shell and Profile destination remain singular.
- Notification destinations reject missing/malformed payloads, require authentication, and suppress duplicate concurrent opens through existing Phase A coverage.
- The shared font resolver and locked JourneySync color palette remain unchanged.
- Shared layout tests cover compact and wide constraints.
- Nearby fuel and essentials lookup requires a real position; no hardcoded city fallback remains.
- Create Ride says what it does: it creates a ride and enters the lobby rather than claiming to go live.
- Ride History does not simulate a route that was never recorded.
- Live group-gap guidance does not instruct the rider to increase speed.
- Backend errors in My Rides and Nearby Essentials are distinguishable from valid empty results and offer retry.
- Shared dialogs and sheets retain dismiss/action behavior while using opaque surfaces and reduced-motion-aware transitions.

## Verified on Android emulator

- App startup reaches the signed-out flow with valid local configuration.
- Welcome routes to Sign In and Create Rider Profile.
- The three signed-out screens render without visible overflow in the tested Android 15 configuration.

## Not verified and not claimed

- Production Google OAuth completion, Supabase writes, realtime subscriptions, push delivery, live group behavior, SOS delivery, physical GPS tracking, background recovery, and real provider/network degradation.
- APK installation behavior across the full supported Android matrix.
- iOS behavior; this repository has no equivalent signed iOS release workflow in this pass.

The release report records the final automated build and artifact checks. Remaining device work is an acceptance requirement, not a hidden pass.
