export type NavItem = { label: string; href: string };
export type StoryStep = {
  index: string;
  phase: string;
  title: string;
  description: string;
  signal: string;
};
export type FeatureMoment = {
  id: string;
  kicker: string;
  title: string;
  description: string;
  metric: string;
  icon: string;
  bullets: string[];
};
export type ComparisonRow = {
  category: string;
  googleMaps: string;
  whatsapp: string;
  journeysync: string;
};
export type FaqItem = { question: string; answer: string };
export type BuiltByBullet = { text: string; icon: string };

export const appVersion = 'v1.17.12';
export const apkDownloadPath = `/journeysync.apk?v=${appVersion.slice(1)}`;
export const siteUrl = 'https://journeysyncrideapp.in';

export const navItems: NavItem[] = [
  { label: 'Story', href: '#problem-solution' },
  { label: 'Ride Layer', href: '#features' },
  { label: 'Compare', href: '#comparison' },
  { label: 'Demo', href: '#demo' },
  { label: 'Safety', href: '#safety' },
  { label: 'Ride Mode', href: '#bike-mode' },
  { label: 'Download', href: '#download' },
];

export const storySteps: StoryStep[] = [
  {
    index: '01',
    phase: 'Before',
    title: 'Plans scatter before the ride starts.',
    description:
      'Routes, meet points, riders, fuel stops, and timing usually live across different chats and map links.',
    signal: 'Plan',
  },
  {
    index: '02',
    phase: 'During',
    title: 'The pack stretches at junctions and traffic lights.',
    description:
      'Once riders split, nobody knows if the group should wait, call, reroute, or keep moving.',
    signal: 'Sync',
  },
  {
    index: '03',
    phase: 'Safety',
    title: 'When something goes wrong, context matters.',
    description:
      'Help alerts, location, rider status, and emergency contacts need to exist inside the active ride, not in a separate panic flow.',
    signal: 'Protect',
  },
  {
    index: '04',
    phase: 'After',
    title: 'The ride should become a record.',
    description:
      'Completed journeys, route memory, telemetry, and group history help the next ride start smarter.',
    signal: 'Remember',
  },
];

export const featureMoments: FeatureMoment[] = [
  {
    id: 'bike-mode',
    kicker: 'Ride Mode',
    icon: 'two_wheeler',
    metric: 'Call ready',
    title: 'Let callers know you are focused on the road.',
    description:
      'Ride Mode can decline incoming calls on supported Android phones, protect important callers, and guide you back to your preferred caller-ID app when the ride ends.',
    bullets: ['Emergency and repeat-caller exceptions', 'Clear permission diagnostics', 'Stopped reminder or automatic shutoff'],
  },
  {
    id: 'lobby',
    kicker: 'Ride lobby',
    icon: 'groups',
    metric: 'Ride ready',
    title: 'Start with one shared ride state.',
    description:
      'Create a ride, set route visibility, invite riders, and keep the crew aligned before the engine starts.',
    bullets: ['Invite-only or public rides', 'Maximum rider limits', 'Route and stop context'],
  },
  {
    id: 'radar',
    kicker: 'Ride Radar',
    icon: 'radar',
    metric: 'Nearby',
    title: 'Discover nearby active rides without chat noise.',
    description:
      'Radar keeps discovery focused on active rides near you, so spontaneous riding has real context.',
    bullets: ['Distance-aware discovery', 'Active ride status', 'Quick join requests'],
  },
  {
    id: 'tracking',
    kicker: 'Live tracking',
    icon: 'share_location',
    metric: 'Live GPS',
    title: 'See recent rider positions inside the active group ride.',
    description:
      'JourneySync exchanges ride-scoped location updates through Supabase while permissions, connectivity, and the Android tracking service remain available.',
    bullets: ['Realtime rider markers', 'Location freshness context', 'Best-effort background tracking'],
  },
  {
    id: 'navigation',
    kicker: 'Hybrid maps',
    icon: 'map',
    metric: 'Route sync',
    title: 'Use familiar navigation without losing group context.',
    description:
      'Google Maps handles turn-by-turn navigation. JourneySync handles the group ride layer around it.',
    bullets: ['Google Maps handoff', 'Route preview', 'Weather and essentials'],
  },
  {
    id: 'memory',
    kicker: 'Ride journal',
    icon: 'timeline',
    metric: 'After ride',
    title: 'Turn completed rides into usable memory.',
    description:
      'Ride history, distance, summaries, and saved routes make the next group ride easier to plan.',
    bullets: ['Ride history', 'Journey stats', 'Route memory'],
  },
];

export const comparisonRows: ComparisonRow[] = [
  {
    category: 'Navigation',
    googleMaps: 'Excellent solo routing',
    whatsapp: 'Map links only',
    journeysync: 'Hybrid Google Maps flow plus ride state',
  },
  {
    category: 'Live tracking',
    googleMaps: 'Individual sharing',
    whatsapp: 'Manual updates',
    journeysync: 'Built around the group session',
  },
  {
    category: 'Ride coordination',
    googleMaps: 'No ride lobby',
    whatsapp: 'Chat noise',
    journeysync: 'Lobby, riders, stops, and synced route',
  },
  {
    category: 'Get Help',
    googleMaps: 'Not ride-aware',
    whatsapp: 'Manual calls',
    journeysync: 'Categorised help alerts inside the ride',
  },
  {
    category: 'Weather + fuel',
    googleMaps: 'Search separately',
    whatsapp: 'Ask the group',
    journeysync: 'Ride-aware essentials',
  },
  {
    category: 'Ride memory',
    googleMaps: 'Trip only',
    whatsapp: 'Lost in chat',
    journeysync: 'History, stats, and route memory',
  },
];

export const builtByBullets: BuiltByBullet[] = [
  {
    icon: 'two_wheeler',
    text: 'JourneySync was built from real ride moments: junctions, fuel stops, missed turns, and late regroup calls.',
  },
  {
    icon: 'route',
    text: 'It does not replace the tools riders trust. It adds the missing coordination layer around them.',
  },
  {
    icon: 'location_on',
    text: 'The India-first beta starts with rider groups who understand how quickly a good ride becomes hard to coordinate.',
  },
];

export const safetyFeatures = [
  {
    icon: 'medical_services',
    title: 'Clear assistance categories',
    description:
      'Choose medical emergency, motorcycle breakdown, group separation, or general assistance so riders know what is needed.',
  },
  {
    icon: 'sos',
    title: 'Get Help inside ride mode',
    description:
      'Confirmed help alerts keep location and ride context attached to the active session, with direct access to India\'s 112 number.',
  },
  {
    icon: 'verified_user',
    title: 'Safety as product behavior',
    description:
      'Permissions, location state, rider visibility, and emergency contacts are treated as core surfaces.',
  },
];

export const faqs: FaqItem[] = [
  {
    question: 'Is JourneySync available now?',
    answer:
      'JourneySync is available as a direct Android beta APK. It can reconnect an authenticated rider to a server-recorded active ride when the app starts, but recovery and background tracking remain dependent on permissions, connectivity, battery settings, and the Android device.',
  },
  {
    question: 'Does it replace Google Maps?',
    answer:
      'No. JourneySync can hand a destination to Google Maps for turn-by-turn directions. JourneySync keeps the in-app ride session and group context while its tracking permissions, service, and connection remain available.',
  },
  {
    question: 'Why not just use WhatsApp?',
    answer:
      'WhatsApp is useful for chat. JourneySync instead provides ride-scoped rider locations, route context, lobby state, and categorized help alerts when riders are connected and have granted the required permissions.',
  },
  {
    question: 'How does Ride Radar work?',
    answer:
      'Radar queries eligible rides and filters them by the rider\'s available location. Results depend on location permission, connectivity, current ride data, and backend access.',
  },
  {
    question: 'How do I join beta?',
    answer:
      'Use Join Beta or the final CTA. We use the beta list to prioritize active riders and groups, then share download guidance by email.',
  },
];

export const footerGroups = [
  {
    title: 'Company',
    links: [
      { label: 'About Us', infoKey: 'about' },
      { label: 'Careers', infoKey: 'careers' },
      { label: 'Blog', infoKey: 'blog' },
      { label: 'Download', href: apkDownloadPath },
    ],
  },
  {
    title: 'Legal',
    links: [
      { label: 'Privacy Policy', infoKey: 'privacy' },
      { label: 'Terms of Use', infoKey: 'terms' },
      { label: 'Safety Disclaimer', infoKey: 'safety' },
    ],
  },
] as const;
