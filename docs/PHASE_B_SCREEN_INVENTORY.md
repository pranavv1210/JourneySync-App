# JourneySync Phase B screen inventory

This inventory records the Flutter screens present during the Phase B correction pass. It is based on the source under `lib/screens`, not on product copy. “Connected” means the screen calls an application service/coordinator; it does not mean a live production backend or physical-device flow was verified.

| Screen | Entry and purpose | Data / integration | Current state |
|---|---|---|---|
| Splash | Application startup and session/config bootstrap | app config, auth/session bootstrap | Connected; runtime depends on valid configuration |
| Setup error | Startup fallback when required configuration is absent | configuration diagnostics | Functional fallback |
| Welcome (`LoginScreen`) | Signed-out product entry | routes to Google auth/account profile flow | Functional; phone-OTP affordance removed |
| Sign in | Existing-user Google authentication | Supabase Auth / Google OAuth | Connected; live OAuth requires configured backend/device |
| Create account | New rider profile entry through Google | Supabase Auth and profile persistence | Connected; live OAuth not verified in this pass |
| Legal document | Terms/privacy document surface | bundled/static product copy | Functional |
| Home | Signed-in ride dashboard and primary actions | Supabase, ride/profile services, location summaries | Connected; mixed empty/loading/error handling |
| Explore | Destination discovery entry | location and nearby destination services | Connected; provider/network dependent |
| Explore solo | Solo destination/route exploration | location, maps and route services | Connected; provider/network dependent |
| Map | Map-first destination and route surface | flutter_map, OpenStreetMap tiles, location/routing services | Connected; online map dependency |
| Nearby essentials | Fuel, food and other nearby places | location and external place lookup | Connected; honest empty results retained |
| Nearby rides | Discover joinable rides | ride/Supabase services | Connected; realtime/backend dependent |
| Create ride | Configure and persist a group ride | ride service, profiles, route/location inputs | Connected; validation remains screen-local |
| Plan together | Collaborative ride planning | ride/group services and realtime state | Connected; backend dependent |
| Ride lobby | Pre-ride roster, readiness and start controls | ride, participant, realtime and notification services | Connected; live multi-user flow unverified |
| Ride now | Immediate ride setup/start | tracking and ride session services | Connected; device permissions required |
| Ride mode | Active recording/navigation/group status | foreground/background tracking, location, realtime, safety | Connected; physical-device lifecycle verification outstanding |
| Ride mode settings | Permission and interruption controls | permission/settings services | Functional controls; OS behavior device dependent |
| SOS alert | In-ride help escalation surface | location, ride participants, notification/SOS services | Connected; not a replacement for emergency services |
| Ride summary | Completed ride metrics and persistence result | ride analytics/session persistence | Connected; accuracy depends on recorded samples |
| My rides | Active, upcoming and completed ride lists | ride service / Supabase | Connected with empty/loading paths |
| Ride history | Persisted local/remote ride history | analytics engine and ride service | Connected |
| Notification center | Persistent in-app ride alerts | notification coordinator and destination resolver | Connected; push delivery requires Firebase configuration |
| Profile | Rider identity, ride totals, garage and milestones | profile, garage, analytics and Supabase services | Connected; remote/local fallback behavior |
| Edit profile | Update rider metadata and avatar | profile service, image selection/storage | Connected; camera/gallery permissions are contextual |
| Settings | Account, notifications, privacy and ride settings | SharedPreferences, auth, notification/profile routes | Functional; duplicate logout guarded |
| Admin dashboard | Authorized operational/admin surface | admin authorization and Supabase data | Role-gated; production authorization unverified |
| Main application shell | Canonical bottom navigation and authenticated destinations | auth/session state and notification navigation | Connected; single canonical shell retained |

## Navigation outline

`Splash` selects setup error, signed-out welcome, or the authenticated application shell. The shell owns the canonical bottom destinations. Feature screens are pushed from dashboard actions, ride lists, discovery results, profile/settings, or decoded notification payloads. Notification payloads require a valid session and ride identifier, resolve to lobby/live/summary/SOS destinations, and suppress concurrent duplicate opens.

## Cross-screen state and failure behavior

- Authentication is Supabase Google OAuth; phone OTP is intentionally not exposed.
- SharedPreferences provides cached identity/preferences and local fallbacks. Supabase-backed services and coordinators provide remote ride/profile/group/notification data.
- Map, routing, place lookup, OAuth, push, realtime, and background tracking cannot be considered production-verified from widget tests alone.
- The shared `JourneyScreen`, `JourneyHeader`, buttons, inputs, bordered content surfaces, loaders, and empty-state components define the migrated foundation. Large legacy screens still contain screen-local composition that should be converged incrementally rather than replaced wholesale.

