import type { Metadata, Viewport } from 'next';
import Script from 'next/script';
import { analyticsConfig } from '@/lib/tracking';
import './globals.css';

export const metadata: Metadata = {
  title: { default: 'JourneySync — Ride Beyond Routes', template: '%s | JourneySync' },
  description:
    'A beta coordination layer for group motorcycle rides: plan routes, share rider locations with permission, handle stops and help alerts, and keep ride history.',
  keywords: [
    'motorcycle',
    'group rides',
    'GPS',
    'navigation',
    'JourneySync',
    'ride coordination',
    'safety',
  ],
  metadataBase: new URL('https://journeysyncrideapp.in'),
  alternates: { canonical: '/' },
  icons: {
    icon: '/favicon.svg',
    apple: '/logo.png',
  },
  manifest: '/site.webmanifest',
  openGraph: {
    title: 'JourneySync | Group Motorcycle Ride OS',
    description:
      'Plan routes, share rider locations with permission, coordinate stops and help alerts, and keep ride history. Join the closed beta.',
    url: 'https://journeysyncrideapp.in',
    siteName: 'JourneySync',
    images: [
      {
        url: '/map_bg.png',
        width: 1200,
        height: 630,
        alt: 'JourneySync - Group Motorcycle Ride OS',
      },
    ],
    type: 'website',
  },
  twitter: {
    card: 'summary_large_image',
    title: 'JourneySync | Group Motorcycle Ride OS',
    description: 'Never lose your riding group again. Join the closed beta.',
    images: ['/map_bg.png'],
  },
};

export const viewport: Viewport = {
  themeColor: '#10110F',
  colorScheme: 'dark',
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en">
      <head>
        <meta
          name="google-adsense-account"
          content="ca-pub-1337164173594961"
        />
        <script
          async
          src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-pub-1337164173594961"
          crossOrigin="anonymous"
        />
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="anonymous" />
        {/* eslint-disable-next-line @next/next/no-page-custom-font */}
        <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@20..48,100..700,0..1,-50..200&display=swap" />
      </head>
      <body className="antialiased">
        {children}
        <Script
          src={`https://www.googletagmanager.com/gtag/js?id=${analyticsConfig.googleMeasurementId}`}
          strategy="afterInteractive"
        />
        <Script id="gtag-init" strategy="afterInteractive">
          {`
            window.dataLayer = window.dataLayer || [];
            function gtag(){dataLayer.push(arguments);}
            gtag('js', new Date());
            gtag('config', '${analyticsConfig.googleMeasurementId}');
          `}
        </Script>
        <Script id="clarity-init" strategy="afterInteractive">
          {`
            (function(c,l,a,r,i,t,y){
              c[a]=c[a]||function(){(c[a].q=c[a].q||[]).push(arguments)};
              t=l.createElement(r);t.async=1;t.src="https://www.clarity.ms/tag/"+i;
              y=l.getElementsByTagName(r)[0];y.parentNode.insertBefore(t,y);
            })(window, document, "clarity", "script", "${analyticsConfig.clarityProjectId}");
          `}
        </Script>
      </body>
    </html>
  );
}
