import { appVersion } from '@/data/site-content';
import { stitchSources } from '@/generated/stitch-pages.generated';

export const stitchRoutes = {
  '/about': 'web_about_about',
  '/account-deletion': 'web_account_deletion_account_deletion',
  '/community-guidelines': 'web_community_guidelines_community_guidelines',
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
  'web-contact': '/download',
  'web-download': '/download',
  'web-terms': '/terms',
  'web-privacy': '/privacy',
  'web-cookies': '/cookies',
  'web-community-guidelines': '/community-guidelines',
  'web-account-deletion': '/account-deletion',
};

const homepageLinks: Record<string, string> = {
  'web-home-mobile': '#home',
  'web-home': '#home',
  'web-features': '#features',
  'web-how-it-works': '#how-it-works',
  'web-safety': '#safety',
  'web-about': '#about',
  'web-faq': '#faq',
  'web-contact': '#download',
  'web-download': '#download',
};

function sourceFor(reference: string) {
  const source = stitchSources[reference];
  if (!source) throw new Error(`Unknown Stitch reference: ${reference}`);
  return source;
}

function correctExportLinks(html: string, homepage = false) {
  return html.replace(/href="\.\.\/([^/]+)\/[^\"]+"/gi, (match, folder: string) => {
    const key = folder.toLowerCase();
    const route = homepage ? homepageLinks[key] ?? exportLinks[key] : exportLinks[key];
    return route ? `href="${route}"` : match;
  });
}

function replaceContactNavigation(html: string) {
  return html.replace(
    /(<a\b[^>]*href="\.\.\/web-contact\/[^\"]+"[^>]*>)[\s\S]*?<\/a>/gi,
    '$1Download</a>',
  );
}

function mainContent(reference: string) {
  const source = sourceFor(reference);
  return (source.match(/<main[^>]*>([\s\S]*?)<\/main>/i)?.[1] ?? '')
    .replace(/<h1\b/gi, '<h2')
    .replace(/<\/h1>/gi, '</h2>');
}

function commentedSection(source: string, number: number) {
  const pattern = new RegExp(`<!--\\s*${number}\\.[^>]*-->\\s*(<section[\\s\\S]*?<\\/section>)`, 'i');
  return source.match(pattern)?.[1] ?? '';
}

function addSectionId(html: string, text: string, id: string, mobile = false) {
  const marker = html.indexOf(text);
  if (marker < 0) return html;
  const start = html.lastIndexOf('<section', marker);
  if (start < 0) return html;
  const elementId = mobile ? `${id}-mobile` : id;
  return `${html.slice(0, start)}<section id="${elementId}" data-section-key="${id}" data-home-section data-reveal${html.slice(start + 8)}`;
}

function addDesktopDownloadQr(html: string) {
  const marker = html.indexOf('Your next journey starts here.');
  if (marker < 0) return html;
  const sectionStart = html.lastIndexOf('<section', marker);
  const end = html.indexOf('</section>', marker);
  if (sectionStart < 0 || end < 0) return html;
  const apkUrl = `https://journeysyncrideapp.in/journeysync.apk?v=${appVersion.slice(1)}`;
  const qrUrl = `https://api.qrserver.com/v1/create-qr-code/?size=280x280&margin=12&data=${encodeURIComponent(apkUrl)}`;
  const replacement = `<section id="download" data-section-key="download" data-home-section data-reveal class="max-w-7xl mx-auto px-gutter-xl py-20"><div class="stitch-download-card border border-outline-variant"><div class="stitch-download-copy"><span class="stitch-download-kicker"><span class="material-symbols-outlined" aria-hidden="true">verified</span>Official rider beta</span><h2 data-design-text-token="display-lg" class="font-display text-display-lg text-on-surface">Your next journey starts here.</h2><p data-design-text-token="body-lg" class="font-body text-body-lg text-on-surface-variant">Install JourneySync on Android to record solo miles, plan with your crew, see rider freshness on the map, and carry ride context into an assistance request.</p><div class="stitch-download-facts"><span><strong>${appVersion}</strong> current build</span><span><strong>Signed APK</strong> verified release</span><span><strong>Android 8+</strong> direct install</span></div><p class="stitch-download-note">After downloading, open the APK and allow installation from your browser if Android asks. Updates can be installed over the current beta without removing your account.</p><div class="stitch-download-actions"><a href="${apkUrl}" download data-component-id="button-primary" data-component-type="button" data-component-variant="primary" class="inline-flex items-center justify-center gap-gutter-sm bg-primary text-on-primary font-label hover:bg-primary-highlight"><span class="material-symbols-outlined text-[20px]" aria-hidden="true">download</span><span data-design-text-token="label-lg" class="font-label text-label-lg">Download JourneySync</span></a></div></div><aside class="stitch-download-qr" aria-label="Scan to download JourneySync for Android"><a href="${apkUrl}" download><img src="${qrUrl}" width="220" height="220" alt="QR code to download the JourneySync Android APK" /></a><strong>Scan with your phone</strong><span>Downloads ${appVersion} directly from JourneySync</span></aside></div></section>`;
  return `${html.slice(0, sectionStart)}${replacement}${html.slice(end + '</section>'.length)}`;
}

function riderMapPreview() {
  const riders = [
    { id: 'you', name: 'You', detail: 'GPS accurate to ±4 m', x: 43, y: 57 },
    { id: 'lead', name: 'Aarav', detail: 'Ride leader · Live', x: 75, y: 24 },
    { id: 'crew', name: 'Meera', detail: 'With group · Updated 8 s ago', x: 20, y: 73 },
    { id: 'stale', name: 'Kabir', detail: 'Last known position · 3 min ago', x: 79, y: 68 },
  ];
  const pins = riders.map((rider) =>
    `<button type="button" class="rider-pin rider-pin--${rider.id}" data-demo-rider data-rider-name="${rider.name}" data-rider-detail="${rider.detail}" aria-pressed="${rider.id === 'you'}" style="left:${rider.x}%;top:${rider.y}%"><span class="rider-avatar" aria-hidden="true"></span><b>${rider.name}</b></button>`,
  ).join('');

  return `<figure class="rider-map-demo" aria-label="Interactive group ride demo"><div class="rider-map-preview"><img src="/map_bg.png" alt="" decoding="async" /><svg class="rider-map-route" viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"><path d="M9 82 Q17 79 20 73 T43 57 Q59 55 66 35 T87 20" pathLength="1" /></svg>${pins}</div><figcaption class="rider-map-caption"><span>Sample ride</span><p aria-live="polite" data-demo-rider-status><strong>You</strong> · GPS accurate to ±4 m</p></figcaption></figure>`;
}

function addLiveRiderMapPreview(html: string) {
  const start = html.indexOf('<!-- Stylized Route Telemetry Visual -->');
  if (start < 0) return html;
  const metrics = html.indexOf('<div class="grid grid-cols-3', start);
  if (metrics < 0) return html;
  const preview = riderMapPreview();
  const sectionEnd = html.indexOf('</section>', metrics);
  const tail = sectionEnd < 0 ? html.length : sectionEnd;
  const telemetry = html
    .slice(metrics, tail)
    .replace(
      /(<span[^>]*>Distance<\/span>\s*<span[^>]*>)[\s\S]*?(<\/span>)/i,
      (_match, prefix: string, suffix: string) => `${prefix}86.4 km${suffix}`,
    )
    .replace(
      /(<span[^>]*>Duration<\/span>\s*<span[^>]*>)[\s\S]*?(<\/span>)/i,
      (_match, prefix: string, suffix: string) => `${prefix}1h 28m${suffix}`,
    )
    .replace(
      /(<span[^>]*>Crew<\/span>\s*<span[^>]*>)[\s\S]*?(<\/span>)/i,
      (_match, prefix: string, suffix: string) => `${prefix}3 live · 1 stale${suffix}`,
    );
  return `${html.slice(0, start)}${preview}${telemetry}${html.slice(tail)}`;
}

function moveAnnouncementAboveHeader(html: string) {
  const marker = html.indexOf('Early access is open');
  const headerStart = html.indexOf('<header data-site-header');
  if (marker < 0 || headerStart < 0) return html;

  const anchorStart = html.lastIndexOf('<a ', marker);
  const buttonStart = html.lastIndexOf('<button ', marker);
  const bannerStart = Math.max(anchorStart, buttonStart);
  const tag = bannerStart === buttonStart ? 'button' : 'a';
  const bannerEnd = html.indexOf(`</${tag}>`, marker);
  if (bannerStart < 0 || bannerEnd < 0) return html;

  const banner = html
    .slice(bannerStart, bannerEnd + tag.length + 3)
    .replace(
      `<${tag} `,
      `<${tag} data-announcement-banner data-open-beta `,
    );
  const withoutBanner = `${html.slice(0, bannerStart)}${html.slice(bannerEnd + tag.length + 3)}`;
  const insertion = withoutBanner.indexOf('<header data-site-header');
  return `${withoutBanner.slice(0, insertion)}${banner}${withoutBanner.slice(insertion)}`;
}

function orderHomepageNavigation(html: string) {
  const order = ['#about', '#features', '#safety', '#how-it-works', '#faq', '#download'];
  return html.replace(
    /(<nav\b[^>]*(?:Primary navigation|mobileDrawer)[^>]*>)([\s\S]*?)(<\/nav>)/gi,
    (match, opening: string, content: string, closing: string) => {
      const links = content.match(/<a\b[\s\S]*?<\/a>/gi);
      if (!links?.length) return match;
      const byHref = new Map(
        links.map((link) => [link.match(/href="([^"]+)"/i)?.[1], link]),
      );
      const ordered = order.map((href) => byHref.get(href)).filter(Boolean);
      return ordered.length === order.length
        ? `${opening}${ordered.join('')}${closing}`
        : match;
    },
  );
}

function buildHomepage(html: string, reference: string) {
  const mobile = reference === 'web_homepage_mobile';
  let result = html
    .replace(/<header class="/, '<header data-site-header class="js-site-header ')
    .replace(/<main /, `<main id="${mobile ? 'home-mobile' : 'home'}" data-section-key="home" data-home-section `);

  if (reference === 'web_homepage_desktop') {
    result = addSectionId(result, 'Built around the moment a rider looks back.', 'about');
    result = addSectionId(result, 'The tools riders actually reach for', 'features');
    result = addSectionId(result, 'A ride log that still feels like the road.', 'solo');
    result = addSectionId(result, 'Six riders. One shared sense of where everyone is.', 'group');
    result = addSectionId(result, 'Safety context that travels with the ride.', 'safety');
    result = addSectionId(result, 'From group chat to moving together', 'how-it-works');
    result = addSectionId(result, 'Find your people. Find your next road.', 'community');
    result = addSectionId(result, 'Your next journey starts here.', 'download');
  } else {
    result = result.replace(/<h1\b/gi, '<h2').replace(/<\/h1>/gi, '</h2>');
    result = addSectionId(result, 'Built for solo miles and group rides', 'about', true);
    result = result.replace(
      'Built for solo miles and group rides',
      '<span id="features-mobile" data-section-key="features" data-home-section class="section-anchor" aria-hidden="true"></span>Built for solo miles and group rides',
    );
    result = addSectionId(result, 'Your crew. One journey.', 'community', true);
    result = addSectionId(result, 'Your next journey starts here.', 'download', true);

    const desktop = sourceFor('web_homepage_desktop');
    const selected = [4, 5, 6, 7].map((number) => commentedSection(desktop, number));
    const ids = ['solo', 'group', 'safety', 'how-it-works'];
    const mobileDetails = selected.map((section, index) => section.replace('<section', `<section id="${ids[index]}-mobile" data-section-key="${ids[index]}" data-home-section data-reveal`)).join('');
    result = result.replace(/(<section id="download-mobile")/, `${mobileDetails}$1`);
  }

  const suffix = mobile ? '-mobile' : '';
  const faq = `<section id="faq${suffix}" data-section-key="faq" data-home-section data-reveal class="homepage-embedded-section"><div class="homepage-embedded-inner">${mainContent('web_faq_faq')}</div></section>`;
  result = result.replace(new RegExp(`(<section id="download${suffix}")`), `${faq}$1`);
  if (!mobile) result = addDesktopDownloadQr(result);
  if (!mobile) result = addLiveRiderMapPreview(result);
  if (mobile) {
    const heroEnd = result.indexOf('</section>', result.indexOf('<!-- Hero -->'));
    if (heroEnd >= 0) {
      const afterHero = heroEnd + '</section>'.length;
      result = `${result.slice(0, afterHero)}<div class="rider-demo-mobile">${riderMapPreview()}</div>${result.slice(afterHero)}`;
    }
  }
  result = result
    .replace(/(<a href="#download"[^>]*>)\s*Contact Support\s*(<\/a>)/gi, '$1Download Android$2')
    .replace(/(<a href="#download"[^>]*>)\s*Contact\s*(<\/a>)/gi, '$1Download$2');
  if (mobile) {
    const footer = result.indexOf('<footer');
    const terms = footer < 0 ? -1 : result.indexOf('<a href="/terms"', footer);
    if (terms > footer) {
      const careers = '<a href="/careers" data-design-text-token="body-sm" class="font-body text-body-sm text-on-surface-variant">Careers</a>';
      result = `${result.slice(0, terms)}${careers}${result.slice(terms)}`;
    }
  } else {
    const support = result.indexOf('>Support</h3>');
    const supportEnd = support < 0 ? -1 : result.indexOf('</div>', support);
    if (support >= 0 && supportEnd > support) {
      const block = result.slice(support, supportEnd).replace(
        /<a href="#download"([^>]*)>Download<\/a>/i,
        '<a href="/careers"$1>Careers</a>',
      );
      result = `${result.slice(0, support)}${block}${result.slice(supportEnd)}`;
    }
  }
  result = result.replace(
    /JourneySync (?:\u00C2\u00B7|\u00B7) journeysyncrideapp\.in/g,
    'Made with \u2764\uFE0F for riders \u00B7 JourneySync',
  );
  const apkPath = `/journeysync.apk?v=${appVersion.slice(1)}`;
  result = result.replace(
    /<a href="#download"([^>]*data-component-type="button"[^>]*)>/gi,
    `<a href="${apkPath}" download$1>`,
  );
  result = moveAnnouncementAboveHeader(result);
  result = orderHomepageNavigation(result);
  return result
    .replace(/<section(?![^>]*data-reveal)/g, '<section data-reveal')
    .replace(/<img /g, '<img loading="lazy" decoding="async" data-parallax-image ')
    .replace(/(<main[^>]*id="home"[\s\S]*?<img )loading="lazy"/i, '$1fetchpriority="high"');
}

function removeFabricatedProductValues(html: string) {
  return html
    .replace(/142\.8 km/g, '&mdash;')
    .replace(/02:48:15/g, '&mdash;')
    .replace(/>5 In Sync</g, '>&mdash;<')
    .replace(/\+1,240 m/g, '&mdash;')
    .replace(/GPS Synced/g, 'Illustrative interface preview')
    .replace(/The road is better together\./g, 'Built around the moment a rider looks back.')
    .replace(/Everything a ride demands/g, 'The tools riders actually reach for')
    .replace(/Every ride deserves to be remembered\./g, 'A ride log that still feels like the road.')
    .replace(/Your crew\. One journey\./g, 'Six riders. One shared sense of where everyone is.')
    .replace(/Look out for your crew\./g, 'Safety context that travels with the ride.')
    .replace(/From garage to summit in four steps/g, 'From group chat to moving together')
    .replace(/Generic fitness trackers stop at solo stats\. Messaging apps bury route pins in endless threads\. JourneySync unifies personal ride recording, crew discovery, live group positioning, and emergency readiness into one cohesive riding companion\./g, 'A ride rarely goes exactly to plan. Someone fuels early, a marker goes stale, or the group stretches across a junction. JourneySync keeps the route, rider freshness, stops, and ride history in one calm view so the crew can make the next decision quickly.')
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
  const logo = '<img src="/logo.png" alt="JourneySync" width="32" height="32" class="w-8 h-8 rounded-full object-contain" />';
  return html
    .replace(/<span[^>]*class="material-symbols-outlined[^>]*"[^>]*>route<\/span>/gi, logo)
    .replace(/<svg[^>]*aria-label="JourneySync symbol"[^>]*>[\s\S]*?<\/svg>/gi, logo);
}

function replaceUnavailableImages(html: string) {
  return html.replace(
    /<img\b[^>]*src="https:\/\/lh3\.googleusercontent\.com\/aida\/[^"]+"[^>]*>/gi,
    (tag) => {
      const alt = tag.match(/alt="([^"]*)"/i)?.[1].toLowerCase() ?? '';
      const asset =
        alt.includes('group') || alt.includes('motorcyclists')
          ? '/ride-group-sunrise.webp'
          : alt.includes('lone') || alt.includes('mountain pass')
            ? '/ride-safety-navigation.webp'
            : '/ride-hero-western-ghats.webp';
      return tag.replace(
        /https:\/\/lh3\.googleusercontent\.com\/aida\/[^"]+/i,
        asset,
      );
    },
  );
}

function makeDownloadPageFunctional(html: string) {
  const apkPath = `/journeysync.apk?v=${appVersion.slice(1)}`;
  return html.replace(
    /<form id="downloadEarlyAccess"[\s\S]*?<\/form>/i,
    `<div id="downloadEarlyAccess" class="flex flex-col gap-gutter-md pt-gutter-sm"><a href="${apkPath}" download data-component-id="button-primary" data-component-type="button" data-component-variant="primary" class="inline-flex min-h-[52px] items-center justify-center gap-gutter-sm rounded bg-primary px-gutter-xl py-gutter-md font-label text-on-primary hover:bg-primary-highlight"><span class="material-symbols-outlined" aria-hidden="true">download</span><span>Download signed Android APK</span></a><p class="font-body text-body-sm text-on-surface-variant">Version ${appVersion}. If Android asks for permission, allow installation from your browser and open the completed download.</p></div>`,
  );
}

export function readStitchReference(reference: string) {
  const source = sourceFor(reference);
  const bodyClass = source.match(/<body class="([^"]*)"/i)?.[1] ?? '';
  let body = source.match(/<body[^>]*>([\s\S]*?)<\/body>/i)?.[1] ?? '';
  body = body
    .replace(/onclick="openEarlyAccessModal\(\)"/gi, 'data-open-beta')
    .replace(/onclick="closeEarlyAccessModal\(\)"/gi, 'data-close-beta')
    .replace(
      /href="[^"]*web-download[^"]*#early-access-signup"/gi,
      'href="#early-access-signup" data-open-beta',
    );
  body = body.replace(/<script[\s\S]*?<\/script>/gi, '');
  body = body.replace(/\son\w+="[^"]*"/gi, '');
  body = replaceContactNavigation(body);
  const homepage = reference === 'web_homepage_desktop' || reference === 'web_homepage_mobile';
  body = correctExportLinks(body, homepage);
  body = removeFabricatedProductValues(body);
  body = insertOfficialLogo(body);
  if (homepage) body = buildHomepage(body, reference);
  if (reference === 'web_download_download') {
    body = makeDownloadPageFunctional(body);
  }
  if (reference === 'web_loading_state') {
    body = body.replace(/<h1\b/gi, '<div').replace(/<\/h1>/gi, '</div>');
  }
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
  const source = sourceFor(reference);
  const title = source.match(/<title>(.*?)<\/title>/i)?.[1].replace(/&amp;/g, '&');
  const description = source.match(/<meta name="description" content="([^"]*)"/i)?.[1];
  return {
    title: title ?? 'JourneySync',
    description: description ?? 'JourneySync motorcycle ride tracking and group coordination.',
  };
}
