# JourneySync Cloudflare migration audit

Status: Phase 1 complete; audit only
Audit date: 2026-12-06 (Asia/Calcutta)
Production changes made: none
Cloudflare/Vercel/Supabase changes made: none

DNSSEC update received 2026-12-07: a DS record was added at GoDaddy with key
tag `2371`, algorithm `13`, and digest type `2`. Cloudflare subsequently showed
DNSSEC as pending. The digest value was not supplied or recorded here. DNSSEC
must continue to be treated as pending; this migration phase does not authorize
changes to the DS record, nameservers, or Cloudflare DNSSEC configuration.

## Executive recommendation

Prepare an independent **Cloudflare Workers** preview using the
`@opennextjs/cloudflare` adapter. Keep the existing Next.js application,
Supabase backend, Vercel deployment, production DNS records, and Flutter app
unchanged during preview testing.

Do not use a plain static export or a static-only Pages deployment. The site has
a live `POST /api/contact` route and client-side Supabase writes. A static-only
deployment would remove the contact endpoint. Cloudflare Pages could be made to
work with additional split routing, but that adds migration-specific complexity
without a product benefit. OpenNext on Workers supports the App Router, route
handlers, SSG, dynamic routes, SSR, and the Node.js runtime used by this project.

There is one blocking asset issue that must be resolved before an independent
Cloudflare preview can be considered behaviorally complete:

- `landing/public/journeysync.apk` is 70,912,982 bytes (about 67.6 MiB).
- Workers Static Assets and Cloudflare Pages both limit an individual static
  asset to 25 MiB.
- The APK therefore cannot be uploaded as an ordinary Workers or Pages static
  asset.

Recommended resolution, subject to approval: store the release APK in a private
or appropriately restricted R2 bucket and serve it through the Worker at the
unchanged public path `/journeysync.apk`, preserving the existing content type,
download filename, no-store policy, query-string cache busting, and checksum.
During preview preparation, an alternative is to proxy this one path to the
unchanged Vercel deployment, but that is not an independent Cloudflare hosting
test and must be labelled as such.

## Audit scope and evidence

The audit inspected:

- root and `landing` package/configuration files;
- Next.js App Router entry points and generated route inventory;
- Vercel configuration at the repository root and in `landing`;
- environment-variable references without reading or recording local secret
  values;
- Supabase browser integration and contact form delivery;
- static assets and asset sizes;
- GitHub Actions workflows;
- repository ignore rules and tracked secret-like files;
- production DNS and HTTP behavior using read-only DNS and HTTPS requests;
- a clean `npm run build` on 2026-12-06.

This audit did not access the Cloudflare, GoDaddy, Vercel, Supabase, Google,
Brevo, Microsoft Clarity, or GitHub account dashboards.

## Existing architecture

### Website

| Area | Current implementation |
|---|---|
| Framework | Next.js 16.3.1, App Router |
| UI runtime | React 19.2.8 / React DOM 19.2.8 |
| Language | TypeScript, strict mode |
| Styling | Tailwind CSS 4 plus `landing/src/app/globals.css` and exported Stitch HTML |
| Package manager | npm with lockfile version 3 |
| Build | `npm run build` -> `next build` using Turbopack |
| Start | `npm run start` -> `next start` |
| Current host | Vercel |
| Backend | Supabase hosted project; PostgreSQL, Auth, Realtime, Functions |
| Analytics | Google Analytics and Microsoft Clarity |
| Advertising | Google AdSense script and account metadata |

The repository contains two Vercel configuration files:

- `/vercel.json` builds `landing/.next` from the repository root.
- `/landing/vercel.json` builds `.next` when `landing` is the project root and
  contains the complete security-header policy.

The duplicated APK header declarations are not identical. The application-level
`next.config.ts` and `landing/vercel.json` require `no-store`, while the root
Vercel file uses `public, max-age=0, must-revalidate` and a different download
filename. Production currently returns the application-level behavior:
`application/vnd.android.package-archive`, attachment filename
`JourneySync.apk`, and `Cache-Control: no-store, max-age=0`. Cloudflare must
preserve the observed production behavior.

### Application entry points and routes

- Root layout: `landing/src/app/layout.tsx`
- Homepage: `landing/src/app/page.tsx`
- Statically generated single-segment routes:
  `landing/src/app/[slug]/page.tsx`
- Explicit system pages: `/404`, `/500`, and framework `/_not-found`
- Beta download: `/beta/download`
- Dynamic metadata endpoints: `/robots.txt` and `/sitemap.xml`
- Server route handler: `POST /api/contact`

The 2026-12-06 production build generated 25 pages. Next reported the homepage,
system pages, beta download, robots, and sitemap as static; the configured slug
routes as SSG; and `/api/contact` as a dynamic route handler.

`generateStaticParams()` enumerates the supported slug routes and
`dynamicParams = false` rejects unknown slugs. The known routes include:

- `/about`, `/account-deletion`, `/community-guidelines`, `/contact`,
  `/cookies`, `/download`, `/faq`, `/features`, `/how-it-works`, `/maintenance`,
  `/offline`, `/privacy`, `/safety-guidelines`, `/safety`, `/terms`, `/403`,
  `/404`, and `/500`.

Direct navigation and refresh therefore require correct Worker routing and
404 semantics, not a generic SPA fallback.

### Rendering and Node.js usage

The site is mostly pre-rendered, but it is not a static-only application.

- `POST /api/contact` uses `next/server`, `fetch`, and `AbortSignal.timeout`.
- `landing/src/lib/stitch-pages.ts` uses Node.js `fs` and `path` to read the
  checked-in Stitch HTML while pages are generated.
- Client components use browser storage, Web Crypto `randomUUID`, Supabase JS,
  Next navigation, Next Image, Next Script, Framer Motion, and canvas-confetti.
- There is no middleware/proxy file, ISR configuration, `revalidatePath`,
  `revalidateTag`, or server action in the audited source.

The filesystem reads appear to execute during static generation for the current
route set. OpenNext preview testing must prove that no deployed request attempts
to read the Worker filesystem.

### Images, fonts, downloads, and other assets

- Local images and fonts are stored under `landing/public`.
- Next Image is used for local logo and map imagery.
- A demo MP4 is present twice, each copy approximately 2.35 MiB.
- The signed APK is approximately 67.6 MiB and exceeds Cloudflare's 25 MiB
  per-static-asset limit.
- An IPA is also tracked under `landing/public`; its publication intent and size
  should be confirmed before preview deployment.
- The public APK URL is versioned with a query string generated from the Flutter
  public version. Its URL and response headers must remain stable.

### Environment and configuration inventory

Website runtime/build variables:

| Name | Exposure | Purpose | Cloudflare location |
|---|---|---|---|
| `CONTACT_WEBHOOK_URL` | Secret | Contact form delivery target | Worker secret |
| `NEXT_PUBLIC_SUPABASE_URL` | Public client config | Supabase project URL | Worker build/runtime variable |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | Public client credential | Browser Supabase access constrained by RLS | Worker build/runtime variable |
| `NEXT_PUBLIC_GOOGLE_SITE_VERIFICATION` | Public verification token | Search ownership metadata | Worker variable |
| `NEXT_PUBLIC_BING_SITE_VERIFICATION` | Public verification token | Search ownership metadata | Worker variable |

`VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` are compatibility fallbacks in
the website code, not the preferred Next.js names.

The Flutter app has separate configuration (`SUPABASE_URL`,
`SUPABASE_ANON_KEY`, `AUTH_REDIRECT_URL`, and `SENTRY_DSN`). This website-hosting
migration does not require changing the Flutter values.

### Supabase integration

The website creates a browser Supabase client with session persistence and token
refresh disabled. The beta form:

- inserts into `beta_applications` using the public client;
- invokes the `send-beta-welcome-email` Supabase Function;
- relies on existing RLS and Function authorization;
- stores only local beta-registration state in browser local storage.

No website Supabase Auth login/session flow was found. Mobile authentication and
deep-link configuration remain out of scope and must not be changed for this
migration. Preview testing must still confirm beta submission with a dedicated
non-production test identity/data record and verify RLS rejection behavior.

### External services

- Supabase HTTPS and Realtime WebSocket endpoints
- Supabase Edge Function for beta welcome email
- Contact webhook configured by secret environment variable
- Google Analytics
- Microsoft Clarity
- Google AdSense
- Google Fonts (Material Symbols stylesheet), with core brand fonts local
- GitHub and Instagram footer links
- Email `mailto:` links

The current CSP already permits the required origins. Cloudflare must reproduce
the CSP and all other security headers byte-for-byte where practical.

### Deployment automation

Existing GitHub Actions build and test the Flutter app and Supabase RLS. There is
no Cloudflare deployment workflow and no website deployment workflow in the
repository; Vercel currently deploys through its Git integration.

The migration branch should add a preview-only Cloudflare workflow or documented
manual preview command. It must not deploy from `main`, attach the production
domain, or mutate DNS until explicitly approved.

## Vercel-specific behavior

Vercel-specific files are limited to the two `vercel.json` files. No
`@vercel/*` package, Vercel KV/blob/database product, Vercel Edge Config, or
Vercel runtime API was found.

Observed production responses on 2026-12-06 still reported `Server: Vercel` for
the homepage, `www`, nested routes, APK, and API endpoint. This confirms the
website origin remains Vercel even though nameserver delegation has changed.

## DNS and domain observations

Read-only public DNS checks on 2026-12-06 observed:

- authoritative delegation to `alan.ns.cloudflare.com` and
  `summer.ns.cloudflare.com`;
- apex resolution still reaching the currently configured production target;
- `www` resolving through a Vercel DNS target;
- Google site verification TXT present;
- Brevo verification TXT present;
- Brevo DKIM CNAMEs present for the checked selectors;
- DMARC TXT present with a quarantine policy;
- no DS record returned for `journeysyncrideapp.in` by the tested resolver;
- no MX answer was observed; this is not permission to add or remove MX/SPF.

Cloudflare dashboard status and the full imported zone record set were not
available. Before any deployment or DNSSEC action, export the Cloudflare DNS
zone and compare every record with the prior GoDaddy/Vercel inventory. DNSSEC
must remain off until Cloudflare is confirmed Active and the current Cloudflare
DS values are deliberately published at GoDaddy.

## Security audit

### Positive findings

- Local `.env` files, Android signing configuration, keystores, and local Dart
  defines are ignored.
- No tracked private-key marker was found.
- No Cloudflare, Vercel, database, or Supabase service-role credential was found
  in application source.
- The landing security check rejects service-role references in key website
  files and validates the current Vercel header configuration.
- The deployed site returns CSP, HSTS, MIME sniffing protection, framing
  protection, referrer policy, permissions policy, and COOP headers.

### Findings requiring remediation or acceptance

1. The repository contains hardcoded public Supabase client fallbacks in the
   website and Flutter configuration. An anon/publishable credential is designed
   for untrusted clients and is not equivalent to a service-role secret, but it
   is still a credential and makes environment drift harder to detect. For the
   Cloudflare deployment, explicitly configure the public URL and anon key in
   the preview environment. Removing legacy fallbacks should be a separate,
   reviewed change because it can affect the mobile app and local builds.
2. The contact webhook secret must be added with Wrangler/Cloudflare secret
   storage. It must never be placed in `wrangler.jsonc`, source, a committed
   `.dev.vars`, logs, or this document.
3. The current security validation reads `vercel.json`. A migration-specific
   test must validate the actual Worker responses and configuration without
   weakening the existing Vercel test during dual hosting.
4. The public CSP still allows remote Google font origins even though a local
   Material Symbols font exists. Preserve behavior during migration; CSP cleanup
   is not part of this infrastructure move.
5. The large APK cannot be included in Worker static assets. Upload/storage and
   checksum handling need an approved design before deployment.

If any public client credential is believed to have broader privileges than an
RLS-constrained anon/publishable key, rotate it in Supabase and update both
website and mobile release configuration through the normal release process.

## Cloudflare compatibility assessment

| Capability | Assessment |
|---|---|
| Next.js 16 App Router | Supported by current OpenNext Cloudflare adapter |
| SSG/static routes | Supported; must compare generated route/status behavior |
| Route Handlers | Supported; contact route requires runtime secret and outbound fetch |
| Node.js `fs`/`path` | Acceptable only if confined to build; prove in preview |
| Next Image | Supported by adapter; image output and cache headers need comparison |
| Client-side Supabase | Compatible over HTTPS/WebSocket under existing CSP |
| Analytics/AdSense/Clarity | Compatible if CSP and scripts are unchanged |
| Security headers | Must be explicitly preserved and response-tested |
| Nested direct navigation | Compatible; requires route-level preview tests |
| APK static asset | Blocked by 25 MiB per-file limit |
| Vercel rollback | Fully available if project and DNS targets remain unchanged |

Official compatibility references:

- Cloudflare existing-project framework configuration:
  https://developers.cloudflare.com/workers/framework-guides/automatic-configuration/
- Cloudflare Next.js/OpenNext guide:
  https://developers.cloudflare.com/workers/framework-guides/web-apps/nextjs/
- OpenNext Cloudflare supported features and versions:
  https://opennext.js.org/cloudflare
- Workers limits (including the 25 MiB static asset limit):
  https://developers.cloudflare.com/workers/platform/limits/
- Pages limits (including the same 25 MiB asset limit):
  https://developers.cloudflare.com/pages/platform/limits/

## Required migration changes (not implemented in Phase 1)

1. Create `migration/cloudflare` from the reviewed production commit.
2. Add the OpenNext Cloudflare adapter and Wrangler as pinned dev dependencies.
3. Add `open-next.config.ts` and a Wrangler configuration scoped to a preview
   Worker with no custom routes.
4. Use Node.js compatibility and a reviewed compatibility date.
5. Add separate `preview`, dry-run, and preview-deploy scripts without changing
   the existing Vercel build/start scripts.
6. Exclude the APK from Worker static assets.
7. Implement the approved APK strategy (prefer R2 with the same public path, or
   use a clearly labelled temporary Vercel-origin proxy for preview only).
8. Reproduce security headers and APK headers in Worker responses.
9. Configure preview environment variables and the contact webhook as a secret.
10. Add Cloudflare preview CI only for the migration branch/PR.
11. Add route, header, cache, error-page, API, asset, Supabase, and responsive
    comparison tests against the Cloudflare preview and current Vercel origin.
12. Do not add a production custom domain or DNS route.

## Risks and mitigations

| Risk | Mitigation |
|---|---|
| APK omitted or stale | R2/proxy design, checksum comparison, no-store header, direct download test |
| Contact form failure | Worker secret, valid/invalid POST tests, webhook-side test confirmation |
| Build-time filesystem assumption leaks into runtime | OpenNext preview logs and cold-request testing for every route |
| Header drift | Automated header comparison against Vercel baseline |
| SEO drift | Compare status, canonical, robots, sitemap, metadata, and rendered HTML |
| Supabase/RLS regression | Dedicated test record/account; no destructive production-user tests |
| OAuth redirect breakage | No redirect changes; website has no audited Auth flow; obtain approval before any future change |
| Cache leaks | Cache only public generated pages/assets; never cache API responses or authenticated/private data |
| DNS/mail record loss | Export and diff complete zone; preserve verification, DKIM, DMARC, and all existing records |
| DNSSEC outage | Publish only the current DS values supplied by active Cloudflare; verify before and after |
| Cutover failure | Keep Vercel project and deployment intact; restore prior apex/`www` targets |

## Rollback strategy

No rollback is required for Phase 1 because no production state changed.

For a future cutover:

1. Keep the Vercel project, deployment, and domain configuration active.
2. Record the exact pre-cutover apex and `www` records, proxy modes, TTLs, and
   Vercel target.
3. If verification fails, restore those exact records and proxy modes.
4. Purge only Cloudflare cache entries associated with the failed deployment;
   do not delete the Worker, R2 object, or Vercel project while investigating.
5. Verify homepage, nested routes, API behavior, APK checksum, and Supabase beta
   submission after rollback.
6. DNSSEC rollback must be coordinated with registrar DS state; never leave a DS
   record published for keys that are no longer active.

The detailed cutover and rollback runbooks are Phase 5/7 deliverables and have
not been created in Phase 1.

## Human approvals required

Approval is required before:

- installing Cloudflare adapter dependencies or creating a Cloudflare Worker;
- choosing R2 or a Vercel proxy for the APK;
- creating an R2 bucket or uploading the APK;
- adding Cloudflare/GitHub secrets or connecting the repository to Cloudflare;
- invoking the real contact webhook or creating Supabase test data;
- changing Supabase allowed origins, redirects, OAuth, Auth, RLS, or Functions;
- adding a custom domain/Worker route;
- changing any DNS record, proxy mode, SSL/TLS mode, nameserver, or DS record;
- merging the migration branch;
- disabling or deleting Vercel resources.

## Information the owner must provide, and where to add it

Do not paste secret values into an issue, chat transcript, source file, commit,
or documentation. Use the destinations below.

| Required detail | Why needed | Where to add it |
|---|---|---|
| Cloudflare account ID | Wrangler/CI target account | Non-secret GitHub Actions variable `CLOUDFLARE_ACCOUNT_ID`, or local shell variable |
| Cloudflare zone ID | Read-only verification and later controlled routing | Non-secret GitHub Actions variable `CLOUDFLARE_ZONE_ID`; do not hardcode in app code |
| Scoped Cloudflare API token | Preview Worker/R2 deployment | GitHub Actions secret `CLOUDFLARE_API_TOKEN`; use least privilege and preview scope |
| Intended Cloudflare plan | Limits/cost validation | Record in the migration PR or owner checklist, not application code |
| Approved preview Worker name | Stable preview URL | Future `landing/wrangler.jsonc` non-secret `name` field |
| Contact webhook URL | Preserve `/api/contact` delivery | Cloudflare Worker secret `CONTACT_WEBHOOK_URL` using `wrangler secret put`; preview-specific value preferred |
| Supabase public project URL | Beta form connectivity | Cloudflare preview environment variable `NEXT_PUBLIC_SUPABASE_URL` |
| Supabase anon/publishable key | Browser RLS access | Cloudflare preview environment variable `NEXT_PUBLIC_SUPABASE_ANON_KEY`; never use service-role |
| Google/Bing verification values | Preserve metadata | Cloudflare preview environment variables with the existing `NEXT_PUBLIC_*_SITE_VERIFICATION` names |
| Full Cloudflare DNS export | Record-by-record safety comparison | Download from Cloudflare DNS dashboard and store outside the public repository; provide a redacted inventory for the runbook |
| Previous GoDaddy/Vercel DNS inventory | Rollback baseline | Password manager or private migration record; copy non-secret record names/types/targets into the future cutover document |
| Cloudflare dashboard zone status | Confirm Active state | Cloudflare Dashboard -> domain Overview; report only status, not credentials |
| Current SSL/TLS mode | Avoid redirect/origin failures | Cloudflare Dashboard -> SSL/TLS -> Overview; record mode in the future cutover document |
| APK storage decision | Resolve 25 MiB blocker | Explicit approval in the migration PR: R2 preferred, or preview-only Vercel proxy |
| R2 bucket name, if approved | APK object storage | Future Wrangler binding configuration; keep access credentials in Cloudflare/GitHub secrets |
| Preview test email/data policy | Safe form and Supabase testing | Private test plan; use a dedicated test address/record, never a production user's data |
| Vercel project identifier and rollback owner | Rollback readiness | Private migration checklist; do not expose Vercel tokens |

For local preview development, use an untracked `.dev.vars` file under
`landing/` only after the migration configuration is added. Confirm `.dev.vars`
is ignored before creating it. Never reuse a production service-role key.

## Phase 1 verification results

- `npm run build`: passed on 2026-12-06; 25 pages generated.
- Production homepage: HTTP 200, served by Vercel.
- Production `www`: HTTP 200, served by Vercel.
- Production nested `/contact`: HTTP 200, served by Vercel.
- Production APK: HTTP 200; correct APK MIME type, attachment disposition,
  no-store cache policy, and 70,912,982-byte content length.
- `HEAD /api/contact`: HTTP 405, consistent with a POST-only route.
- Public nameserver observation: Cloudflare nameservers answer for the domain.
- Production deployment, Supabase writes, Auth, Realtime, contact delivery, and
  Cloudflare preview were not exercised in Phase 1.

## Phase 1 conclusion

The website is a good candidate for Cloudflare Workers with OpenNext, with no
need to replace Supabase or change the Flutter application. Migration work must
not begin until the owner approves the architecture and the APK delivery
strategy. The production site remains on Vercel and no production setting was
changed by this audit.
