import { StitchPage } from '@/components/StitchPage';
import { StitchBetaBridge } from '@/components/StitchBetaBridge';
import { appVersion } from '@/data/site-content';

const structuredData = {
  '@context': 'https://schema.org',
  '@graph': [
    {
      '@type': 'Organization',
      '@id': 'https://journeysyncrideapp.in/#organization',
      name: 'JourneySync',
      url: 'https://journeysyncrideapp.in/',
      logo: 'https://journeysyncrideapp.in/logo.png',
    },
    {
      '@type': 'WebSite',
      '@id': 'https://journeysyncrideapp.in/#website',
      url: 'https://journeysyncrideapp.in/',
      name: 'JourneySync',
      publisher: { '@id': 'https://journeysyncrideapp.in/#organization' },
      inLanguage: 'en-IN',
    },
    {
      '@type': 'SoftwareApplication',
      '@id': 'https://journeysyncrideapp.in/#app',
      name: 'JourneySync',
      applicationCategory: 'TravelApplication',
      operatingSystem: 'Android',
      softwareVersion: appVersion.slice(1),
      downloadUrl: `https://journeysyncrideapp.in/journeysync.apk?v=${appVersion.slice(1)}`,
      description: 'An Android group ride app for motorcycle tracking, ride coordination, safety assistance, and personal ride history.',
      publisher: { '@id': 'https://journeysyncrideapp.in/#organization' },
    },
    {
      '@type': 'FAQPage',
      mainEntity: [
        { '@type': 'Question', name: 'Which platforms does JourneySync support?', acceptedAnswer: { '@type': 'Answer', text: 'JourneySync is available for Android devices.' } },
        { '@type': 'Question', name: 'Is JourneySync free to use?', acceptedAnswer: { '@type': 'Answer', text: 'JourneySync provides core ride tracking, group coordination, and safety assistance features without advertising an unverified paid plan.' } },
        { '@type': 'Question', name: 'Can I control who sees my ride activity?', acceptedAnswer: { '@type': 'Answer', text: 'Activity visibility can be set to private or public for each activity.' } },
      ],
    },
  ],
};

export default function HomePage() {
  const earlyAccessBootstrap = `(() => {
    if (window.__journeySyncBetaBootstrap) return;
    window.__journeySyncBetaBootstrap = true;
    document.addEventListener('click', (event) => {
      const target = event.target instanceof Element ? event.target.closest('[data-open-beta]') : null;
      if (!target) return;
      event.preventDefault();
      window.__journeySyncBetaRequested = true;
      window.dispatchEvent(new Event('journeysync:open-beta'));
    }, true);
  })();`;

  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(structuredData).replace(/</g, '\\u003c') }} />
      <script dangerouslySetInnerHTML={{ __html: earlyAccessBootstrap }} />
      <span className="sr-only">{appVersion}</span>
      <StitchBetaBridge />
      <StitchPage reference="web_homepage_desktop" className="stitch-home-desktop" betaBridge={false} />
      <StitchPage reference="web_homepage_mobile" className="stitch-home-mobile" interactive={false} />
    </>
  );
}
