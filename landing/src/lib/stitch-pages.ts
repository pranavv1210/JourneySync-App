import fs from 'node:fs';
import path from 'node:path';
import { appVersion } from '@/data/site-content';

export const stitchRoutes = {
  '/about': 'web_about_about',
  '/account-deletion': 'web_account_deletion_account_deletion',
  '/community-guidelines': 'web_community_guidelines_community_guidelines',
  '/contact': 'web_contact_contact',
  '/cookies': 'web_cookie_policy_cookies',
  '/download': 'web_download_download',
  '/faq': 'web_faq_faq',
  '/features': 'web_features_features',
  '/how-it-works': 'web_how_it_works_how_it_works',
  '/maintenance': 'web_maintenance_maintenance',
  '/offline': 'web_offline_offline',
  '/privacy': 'web_privacy_policy_privacy',
  '/safety-guidelines': 'web_safety_guidelines_safety_guidelines',
  '/safety': 'web_safety_safety',
  '/terms': 'web_terms_conditions_terms',
  '/403': 'web_403_access_denied_403',
  '/404': 'web_404_not_found_404',
  '/500': 'web_500_server_error_500',
} as const;

export type StitchRoute = keyof typeof stitchRoutes;

const exportLinks: Record<string, string> = {
  'web-home-mobile': '/',
  'web-home': '/',
  'web-features': '/features',
  'web-how-it-works': '/how-it-works',
  'web-safety-guidelines': '/safety-guidelines',
  'web-safety': '/safety',
  'web-about': '/about',
  'web-faq': '/faq',
  'web-contact': '/contact',
  'web-download': '/download',
  'web-terms': '/terms',
  'web-privacy': '/privacy',
  'web-cookies': '/cookies',
  'web-community-guidelines': '/community-guidelines',
  'web-account-deletion': '/account-deletion',
};

function referencePath(reference: string) {
  return path.join(process.cwd(), 'src', 'stitch', `${reference}.html`);
}

function correctExportLinks(html: string) {
  return html.replace(/href="\.\.\/([^/]+)\/[^\"]+"/gi, (match, folder: string) => {
    const route = exportLinks[folder.toLowerCase()];
    return route ? `href="${route}"` : match;
  });
}

function removeFabricatedProductValues(html: string) {
  return html
    .replace(/142\.8 km/g, '&mdash;')
    .replace(/02:48:15/g, '&mdash;')
    .replace(/>5 In Sync</g, '>&mdash;<')
    .replace(/\+1,240 m/g, '&mdash;')
    .replace(/GPS Synced/g, 'Illustrative interface preview')
    .replace(/private, followers-only, or public/g, 'private or public')
    .replace(/privacy zones around your start and end locations/g, 'your activity visibility')
    .replace(/mask home start\/end zones, /g, '')
    .replace(/to your ride group and designated emergency contacts/g, 'to authorized riders in your active group')
    .replace(/to your active group and emergency contacts/g, 'to authorized riders in your active group')
    .replace(/to your crew and emergency contacts/g, 'to authorized riders in your active group')
    .replace(/roadside assistance requests/g, 'crew assistance requests')
    .replace(/Roadside Assist/g, 'Crew Assist')
    .replace(/roadside assistance/gi, 'crew assistance')
    .replace(/designated emergency contacts/gi, 'authorized riders in your active group')
    .replace(/your crew and emergency contacts/gi, 'authorized riders in your active group')
    .replace(/your active group and emergency contacts/gi, 'authorized riders in your active group')
    .replace(/group and trusted contacts/gi, 'authorized riders in your active group')
    .replace(/followers-only, or public/gi, 'private or public')
    .replace(/and configure privacy zones around your start and end locations/gi, 'for each activity')
    .replace(/Download on Google Play/g, 'Download Android APK')
    .replace(/Android Early Access · iOS Coming Soon/g, 'Android Early Access')
    .replace(/Available on Android\. iOS support coming soon\./g, 'Available on Android.')
    .replace(/JourneySync is available for Android devices\. iOS support is planned and coming soon\./g, 'JourneySync is available for Android devices.')
    .replace(/iOS · Coming Soon/g, 'Android release')
    .replace(/If you no longer have access to the app, submit a deletion request through our Contact Support page using your registered email\./g, 'If you cannot access the app, contact support for assistance. Web deletion delivery is unavailable until a verified support endpoint is configured.')
    .replace(/permanently erased after verification, except where limited retention is required by law or active safety-incident logs\./g, 'permanently erased after owner approval of the verified request.')
    .replace(
      /href="https:\/\/journeysyncrideapp\.in\/"/g,
      `href="/journeysync.apk?v=${appVersion.slice(1)}"`,
    );
}

function insertOfficialLogo(html: string) {
  return html.replace(
    /<span[^>]*class="material-symbols-outlined[^>]*"[^>]*>route<\/span>/i,
    '<img src="/logo.png" alt="JourneySync" width="32" height="32" class="w-8 h-8 rounded-full object-contain" />',
  );
}

function replaceUnavailableImages(html: string) {
  return html.replace(
    /https:\/\/lh3\.googleusercontent\.com\/aida\/[^"]+/g,
    '/map_bg.png',
  );
}

export function readStitchReference(reference: string) {
  const source = fs.readFileSync(referencePath(reference), 'utf8');
  const bodyClass = source.match(/<body class="([^"]*)"/i)?.[1] ?? '';
  let body = source.match(/<body[^>]*>([\s\S]*?)<\/body>/i)?.[1] ?? '';
  body = body.replace(/<script[\s\S]*?<\/script>/gi, '');
  body = body.replace(/\son\w+="[^"]*"/gi, '');
  body = correctExportLinks(body);
  body = removeFabricatedProductValues(body);
  body = insertOfficialLogo(body);
  body = replaceUnavailableImages(body);
  body = body.replace(
    'Message recorded in preview mode. Official inquiries are handled through journeysyncrideapp.in.',
    'Contact delivery is unavailable until a verified support endpoint is configured.',
  );
  return { body, bodyClass };
}

export function metadataForRoute(route: string) {
  const reference = route === '/' ? 'web_homepage_desktop' : stitchRoutes[route as StitchRoute];
  if (!reference) return null;
  const source = fs.readFileSync(referencePath(reference), 'utf8');
  const title = source.match(/<title>(.*?)<\/title>/i)?.[1].replace(/&amp;/g, '&');
  const description = source.match(/<meta name="description" content="([^"]*)"/i)?.[1];
  return {
    title: title ?? 'JourneySync',
    description: description ?? 'JourneySync motorcycle ride tracking and group coordination.',
  };
}
