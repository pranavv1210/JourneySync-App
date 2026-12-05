# JourneySync Stitch screen map

This checklist maps the 43 supplied Stitch references to production Flutter
surfaces. The HTML sample people, places, coordinates, rides, and statistics
are not production data.

| # | Reference | Flutter implementation | Data status |
|---:|---|---|---|
| 1 | Splash | `SplashScreen` | Session/config driven |
| 2 | Setup error | `SetupErrorScreen` | Runtime configuration error |
| 3 | Welcome/login | `LoginScreen` | Supabase Google OAuth |
| 4 | Sign in | `SignInScreen` | Supabase Google OAuth |
| 5 | Create account | `CreateAccountScreen` | Auth-owned profile |
| 6 | Legal | `LegalDocumentScreen` | Bundled policy content |
| 7 | Permissions | `LocationPermissionsSetupScreen` | Android/Firebase permission state |
| 8 | Home | `HomeScreen` | Auth-owned rides/profile |
| 9 | Explore | `ExploreScreen` | Real service entry points; no destination fixtures |
| 10 | Explore solo | `ExploreSoloScreen` | Real ride flow |
| 11 | Map | `MapScreen` | OpenStreetMap + device location |
| 12 | Nearby essentials | `NearbyEssentialsScreen` | OpenStreetMap Overpass results |
| 13 | Nearby rides | `NearbyRidesScreen` | Supabase public rides |
| 14 | Activity feed | `ActivityFeedScreen` | Default-private Supabase RPC |
| 15 | Activity detail | `ActivityDetailScreen` | Shared ride summary only |
| 16 | Public rider profile | `RiderPublicProfileScreen` | Privacy-limited public identity |
| 17 | Create ride | `CreateRideScreen` | Supabase ride mutation |
| 18 | Plan together | `PlanTogetherScreen` | Group planning flow |
| 19 | Group ride details | `GroupRideDetailsScreen` | `RideRecord` |
| 20 | Join request status | `JoinRequestStatusScreen` | Supabase membership status |
| 21 | Ride lobby | `RideLobbyScreen` | Supabase + Realtime |
| 22 | Ride now | `RideNowScreen` | Ride startup flow |
| 23 | Ride mode | `RideModeScreen` | Live GPS/session state |
| 24 | Ride settings | `RideModeSettingsScreen` | Persisted ride-mode settings |
| 25 | SOS/get help | `SosAlertScreen` | Supabase incident creation |
| 26 | SOS incident status | `SosIncidentStatusScreen` | Authorized alert lifecycle event |
| 27 | Ride summary | `RideSummaryScreen` | Persisted recorded metrics |
| 28 | My rides | `MyRidesScreen` | Auth-owned/group rides |
| 29 | Ride history | `RideHistoryScreen` | Persisted ride history |
| 30 | Notifications | `NotificationCenterScreen` | Supabase notification records |
| 31 | Profile | `ProfileScreen` | Auth-owned profile/garage/stats |
| 32 | Edit profile | `EditProfileScreen` | Supabase profile mutation |
| 33 | Settings | `SettingsScreen` | Local and backend settings |
| 34 | Privacy | `PrivacyActivityVisibilityScreen` | Default-private backend settings |
| 35 | Plans | `SubscriptionScreen` | Verified entitlement or honest unavailable state |
| 36 | Admin overview | `AdminDashboardScreen` | Owner-only backend data |
| 37 | User analytics | `UserAnalyticsScreen` | Owner-only aggregate RPC |
| 38 | Ride analytics | `RideAnalyticsScreen` | Owner-only aggregate RPC |
| 39 | Live operations | `LiveOperationsScreen` | Owner-only aggregate RPC |
| 40 | Engagement | `EngagementAnalyticsScreen` | Owner-only aggregate RPC |
| 41 | Moderation | `ReportsModerationScreen` | Honest empty state; workflow not yet backed |
| 42 | System health | `SystemHealthScreen` | Honest unavailable state; no monitoring provider |
| 43 | Authenticated shell | `AppMainBottomNav` | Home / Maps / Record / Groups / You |

Visual review remains required on an Android emulator and physical device.
Realtime, GPS, OAuth, notification delivery, and multi-account group behavior
must not be marked verified until exercised against the configured live services.
