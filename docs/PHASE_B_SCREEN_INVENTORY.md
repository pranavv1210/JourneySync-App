# JourneySync Phase B screen inventory

This inventory covers all concrete Flutter screens under `lib/screens` plus the canonical authenticated shell. `Connected` means source code calls an application service or coordinator; it does not mean a production backend or physical-device flow was exercised.

| Screen | Purpose and entry | Data / integration | Verification | Status / outstanding |
|---|---|---|---|---|
| Splash | Startup and session/config bootstrap | config and auth session | Source + existing tests | Connected; production session restore not live-tested |
| Setup error | Missing-config fallback | config diagnostics | Source | Functional fallback |
| Welcome (`LoginScreen`) | Signed-out product entry | routes to Google flows | Source, widget, Android emulator | Verified public UI; unsupported phone OTP absent |
| Sign in | Existing-user Google authentication | Supabase Auth / Google OAuth | Source, widget, Android emulator UI | OAuth completion requires live account |
| Create account | Google-first rider setup | Supabase Auth and profile persistence | Source, widget, Android emulator UI | OAuth/profile persistence requires live account |
| Legal document | Terms/privacy content | bundled product copy | Source | Functional; legal review outside this pass |
| Home | Signed-in status and primary ride actions | ride/profile/location services | Source + widget foundation | Connected; authenticated runtime tour outstanding |
| Explore | Destination and condition discovery | location/weather/place services | Source | Connected; arbitrary score removed; network verification outstanding |
| Explore solo | Solo route exploration | location/maps/routing | Source + compact/wide widget tests | Connected; provider verification outstanding |
| Map | Map-first route surface | flutter_map, OSM, routing/location | Source | Connected; live movement verification outstanding |
| Nearby essentials | Nearby fuel/food/services | real location and external lookup | Source + product-truth tests | Explicit loading/error/empty states; provider verification outstanding |
| Nearby rides | Discover joinable rides | ride services and Supabase | Source | Connected; realtime multi-user test outstanding |
| Create ride | Configure and persist a group ride | ride/profile/route services | Source + product-truth tests | Truthful action wording; live persistence test outstanding |
| Plan together | Collaborative planning entry | ride/group services | Source + compact/wide widget tests | Connected; live collaboration test outstanding |
| Ride lobby | Pre-ride roster/readiness/start | ride, realtime, notifications | Source | Connected; multi-user acceptance outstanding |
| Ride now | Immediate ride setup/start | tracking/session services | Source | Connected; device permissions and GPS test outstanding |
| Ride mode | Active recording, navigation, group status | tracking, location, realtime, safety | Source + product-truth tests | Safer gap guidance; physical lifecycle test outstanding |
| Ride mode settings | Ride interruption/permission controls | permission/settings services | Source | OS behavior requires physical device |
| SOS alert | In-ride help escalation | location, participants, SOS/notification services | Source | Connected; recipient delivery not live-tested |
| Ride summary | Completed ride metrics | analytics and session persistence | Source | Connected; accuracy requires real recorded samples |
| My rides | Active/upcoming/completed lists | ride service / Supabase | Source | Error/empty handling explicit; Saved Routes placeholder removed |
| Ride history | Persisted history | analytics and ride services | Source + product-truth tests | Fake replay removed; real data test outstanding |
| Notification center | Persistent ride alerts | notification coordinator/resolver | Source + Phase A tests | Payload handling covered; push delivery outstanding |
| Profile | Rider identity, totals, garage | profile/garage/analytics/Supabase | Source | Connected; remote/local behavior requires live account |
| Edit profile | Rider metadata/avatar update | profile, media picker/storage | Source | Camera/gallery and upload test outstanding |
| Settings | Account, notifications, privacy, ride settings | preferences, auth, notification routes | Source + Phase A tests | Functional; OS/deep-link behavior needs device test |
| Admin dashboard | Role-gated operations | authorization and Supabase | Source | Production authorization unable to verify |
| Authenticated shell | Canonical bottom navigation | auth state and notification navigation | Source + Phase A tests | Single shell retained; authenticated runtime tour outstanding |

## Navigation structure

`Splash` resolves to Setup Error, Welcome, or the authenticated shell. Welcome branches to Sign In and Create Account. The authenticated shell owns the canonical bottom destinations; dashboard actions, discovery results, ride lists, Profile, and Settings push feature screens. Notification payloads require a valid session and identifiers, resolve through the central destination resolver, and reject malformed or duplicate concurrent opens.

## Shared states

- Supabase Google OAuth is the implemented account path; phone OTP is intentionally not exposed.
- SharedPreferences supplies cached identity/preferences and local fallback state.
- Supabase-backed services and coordinators supply remote ride, profile, group, and notification data.
- Map, routing, nearby lookup, OAuth, push, realtime, and background tracking remain environment-dependent and are not described as production-verified here.
