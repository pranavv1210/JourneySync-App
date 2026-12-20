import type { Metadata } from 'next';
import { BetaDownloadClient } from '@/components/BetaDownloadClient';

export const metadata: Metadata = {
  title: 'Download JourneySync Beta',
  description: 'Download the official JourneySync Beta for Android.',
  alternates: {
    canonical: 'https://journeysyncrideapp.in/download',
  },
  robots: { index: false, follow: true },
};

export default function BetaDownloadPage() {
  return <BetaDownloadClient />;
}
