# JourneySync Phase B.1 screen acceptance

`Complete` requires inspection of a rendered implementation. `Partially complete` means the source/theme was migrated or tested but the installed authenticated screen was not visually inspected in this environment.

| Screen / surface | Previous state | Implemented change | Files | Behavior verified | Runtime capture | Remaining defect | Status |
|---|---|---|---|---|---|---|---|
| Native launch | White launch window | Near-black Android launch and normal window | Android styles/colors/launch drawable | Cold launch | Yes | None observed | Complete |
| Animated splash | Light gradient | Dark route animation and light system icons | `app_theme.dart`, `main.dart`, `splash_screen.dart` | Startup transition | Yes | Backend initialization timing varies | Complete |
| Welcome | Light page and white outline CTA | Dark activity-led entry, charcoal secondary CTA | theme, shared button, `login_screen.dart` | Both navigation actions | Yes | OAuth not completed | Complete |
| Sign in | Light account card | Dark account surface and readable consent state | theme, `sign_in_screen.dart` | Public navigation/render | Yes | Live OAuth outstanding | Complete |
| Create rider profile | Light account card | Dark account surface and disabled-state contrast | theme, `create_account_screen.dart` | Public navigation/render | Yes | Live profile write outstanding | Complete |
| Subscription overview | Missing | Free/Pro comparison, current status, unavailable billing entries | subscription model/service/screen, Settings | Widget + Android render | Yes | Billing not integrated | Complete |
| Legal documents | Light tokens | Dark tokens and typography inherited | theme, legal screen | Source/build | No | Runtime review | Partially complete |
| Home | Light tokens | Dark system, orange actions, ivory telemetry inherited | theme, Home | Widget render | No | Authenticated visual review | Partially complete |
| Explore | Light discovery surfaces | Dark system inherited | theme, Explore | Source/build | No | Provider/data visual review | Partially complete |
| Explore solo | Light planning controls | Dark controls and map chrome inherited | theme, Explore Solo | Compact/wide widget render | No | Live map review | Partially complete |
| Map / route planning | Light overlays | Dark global controls/surfaces inherited | theme, Map | Source/build | No | Live map and overlay review | Partially complete |
| Nearby essentials | Light result surfaces | Dark states inherited; real-location requirement preserved | theme, Nearby Essentials | Regression tests | No | Provider/data review | Partially complete |
| Nearby rides | Light discovery/join sheets | Dark theme inherited | theme, Nearby Rides | Source/build | No | Multi-user and sheet review | Partially complete |
| Create ride | Light form | Dark form tokens inherited; truthful creation action preserved | theme, Create Ride | Regression tests | No | Keyboard/map review | Partially complete |
| Plan together | Light planning surface | Dark controls inherited | theme, Plan Together | Compact/wide widget render | No | Live collaboration review | Partially complete |
| Ride lobby | Light roster surfaces | Dark system inherited | theme, Ride Lobby | Source/build | No | Multi-user visual review | Partially complete |
| Ride now | Light setup | Dark system inherited | theme, Ride Now | Source/build | No | Permission/GPS review | Partially complete |
| Ride mode | Mixed live overlays | Dark base system and status colors inherited | theme, Ride Mode | Safety regression tests | No | Physical moving-device review | Partially complete |
| Ride mode settings | Light controls | Dark controls inherited | theme, settings | Widget render | No | OS interaction review | Partially complete |
| SOS / Get Help | Mixed emergency surfaces | Dark base with red emergency semantics retained | theme, SOS | Source/build | No | Recipient/device review | Partially complete |
| Ride summary / sharing | Light summary surfaces | Dark metric hierarchy inherited; real share poster preserved | theme, Ride Summary | Source/build | No | Real recorded route review | Partially complete |
| My rides | Light list surfaces | Dark lists and explicit error/empty states inherited | theme, My Rides | Source/build | No | Live data review | Partially complete |
| Ride history | Light history surfaces | Dark lists inherited; fake replay remains removed | theme, Ride History | Regression tests | No | Real history review | Partially complete |
| Notification center | Light alert rows | Dark alert rows inherited | theme, Notifications | Payload tests | No | Push/runtime review | Partially complete |
| Profile / garage | Light identity surfaces | Dark identity system inherited | theme, Profile | Source/build | No | Authenticated data review | Partially complete |
| Edit profile | Light form | Dark fields inherited | theme, Edit Profile | Source/build | No | Keyboard/media review | Partially complete |
| Settings | Light settings rows | Dark settings and JourneySync plans entry | theme, Settings | Source/build | No | Authenticated runtime review | Partially complete |
| Admin dashboard | Light operations surface | Dark system inherited | theme, Admin | Authorization test | No | Authorized runtime review | Partially complete |
| Dialogs, sheets, menus | Light theme defaults | Dark theme surfaces and existing opaque shared primitives | theme/shared overlays | Automated tests/build | No | Route-specific runtime review | Partially complete |
| Bottom navigation | Light surface | Charcoal surface, orange active state | theme/navigation widget | Source/build | No | Authenticated runtime review | Partially complete |
