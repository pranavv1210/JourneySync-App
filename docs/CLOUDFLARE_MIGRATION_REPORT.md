# JourneySync Cloudflare migration report

Date: 2026-12-07
Branch: `migration/cloudflare`
Production cutover: **not performed**

## Implemented architecture

- Next.js remains the application framework and is built for Workers using
  `@opennextjs/cloudflare` 1.20.20.
- A custom Worker delegates normal traffic to the generated OpenNext handler.
- Only `/journeysync.apk` is intercepted and streamed from the private
  `JOURNEYSYNC_APKS` R2 binding. GET and HEAD are allowed; other methods fail.
- Single byte ranges, 416 responses, ETag/Last-Modified, attachment disposition,
  APK MIME type, and the existing no-store policy are implemented.
- The 70.9 MB APK is removed from Worker static assets after every build.
- Runtime filesystem reads of Stitch HTML were replaced with deterministic
  build-time generation so Worker execution does not depend on Node `fs`.
- Preview configuration has no custom production route or domain.

Cloudflare's current documentation supports custom OpenNext Worker entry points,
R2 streaming/range reads, and `.assetsignore` exclusions. Cloudflare now lists
vinext as its default new migration path, but the approved architecture in this
project is OpenNext and Cloudflare continues to document/support that path.

## Credential decision

The token supplied with the request was also identified in the migration brief
as previously exposed. It was not written to `.env`, Wrangler configuration,
source, documentation, or Git, and was not used. It must be revoked. Remote
preview deployment requires a new least-privilege token stored through Wrangler
authentication or a secret manager, never pasted into chat.

## Verification evidence

Local checks completed on 2026-12-07 and repeated from a clean dependency
install on 2026-12-08:

- `npm run lint`: passed after generated OpenNext/Wrangler/Stitch output was
  excluded from lint traversal.
- `npm run security:check`: passed.
- `npm run build`: passed; TypeScript succeeded and 25 pages were generated.
- `npm run cf:check`: passed; OpenNext build, Worker typecheck, and Wrangler
  dry-run succeeded. Static upload contains 47 files and excludes the APK.
- `npm audit fix --omit=dev` updated the vulnerable `source-map-js` transitive
  dependency. Four moderate `terser` findings remain in OpenNext's build-time
  dependency chain; npm's proposed fix is a breaking downgrade to
  `@opennextjs/cloudflare` 0.2.1, so it was deliberately not applied.
- Local Wrangler runtime: every discovered content route returned 200;
  `/404` and an unknown route returned 404; `/500` returned 500.
- `/api/contact`: GET, HEAD, and PUT returned 405; invalid JSON data returned
  400; a valid request without the secret failed closed with 503. No real
  webhook or production contact destination was called.
- APK: HEAD returned 200 with the expected headers; `bytes=100-199` returned
  206 with exactly 100 bytes; full streamed download matched the source at
  70,912,982 bytes and SHA-256
  `64D21EDD6CF253FAAAED1ECB99DCDA6FFE60B2477AB86CCACB368D7214F2EA2B`.
- `npm run qa:cloudflare` now makes those route, API, security-header, range,
  full-length, and SHA-256 checks repeatable against any supplied preview URL.
- The existing responsive browser suite was run against local `workerd`: the
  initial cold 1920 px request captured Next's loading shell before navigation
  settled; the immediate warm rerun completed 171/171 route-width checks with
  no overflow, broken images, link, interaction, or reduced-motion failures.
- `npm ci`: passed; 642 packages audited. Four moderate advisories remain in
  the OpenNext build-time minification chain. The only automated remediation
  offered is a breaking OpenNext downgrade, so no forced dependency change was
  made.
- `npm run lint`: passed.
- `npm run security:check`: passed.
- `npm run build`: passed with Next.js 16.4.5; 25 static/SSG pages and the
  dynamic `/api/contact` route were generated successfully.
- `npm run cf:check`: passed with OpenNext 1.20.20 and Wrangler 4.171.0; Worker
  type checking passed, 47 static assets were read, and the deployment dry-run
  completed with no remote write.
- `dart format --output=none --set-exit-if-changed lib test`: passed; 130 files
  checked and zero changed.
- `flutter analyze`: passed with no issues.
- `flutter test`: passed; all 55 tests succeeded.
- Local `workerd` endpoint verification: passed for all 23 routes, contact API
  method/validation/unconfigured behavior, security headers, APK HEAD and range
  behavior, and the complete APK byte count and SHA-256 digest.
- GitHub Actions `Cloudflare Preview Validation` run
  `47967492245` passed on Linux for commit `eefb7f8`, including locked install,
  lint, security verification, the normal Next.js build, and the OpenNext
  Worker build/type-check/deployment dry-run. The deploy job was correctly
  skipped because this was a branch push, not an approved manual deployment.

OpenNext emitted its documented warning that native Windows is not its preferred
host; the build and local workerd runtime nevertheless passed. CI or the remote
preview should build on Linux before approval.

## Outstanding work and approvals

- Revoke the exposed token and create a new preview-scoped token.
- Create the preview R2 bucket and upload a preview copy of the verified APK.
- Configure preview public Supabase values and a dedicated test contact webhook.
- Deploy the independent preview Worker and complete remote responsive/browser,
  webhook, Supabase, SEO, security, and performance comparison tests.
- Review Cloudflare plan limits/costs before enabling anything beyond the
  configured Worker, R2, and standard observability.
- Do not merge to `main`, attach production domains, change DNS, replace the
  production APK, or remove Vercel without separate explicit approval.

## Preview CI and credential locations

`.github/workflows/cloudflare-preview.yml` validates every push to the migration
branch without credentials or deployment. Remote deployment is manual-only and
requires the `deploy_preview` workflow input. APK upload is independently gated
by `upload_preview_apk` and never runs on a branch push.

Configure these in GitHub repository Settings -> Secrets and variables ->
Actions, not in source files or chat:

- Secret `CLOUDFLARE_API_TOKEN`: newly issued, least-privilege preview token.
- Variable `CLOUDFLARE_ACCOUNT_ID`: Cloudflare account identifier.
- Variable `NEXT_PUBLIC_SUPABASE_URL`: existing public Supabase project URL.
- Secret `NEXT_PUBLIC_SUPABASE_ANON_KEY`: existing public anon/publishable key;
  never use a service-role key.
- Optional variables `NEXT_PUBLIC_GOOGLE_SITE_VERIFICATION` and
  `NEXT_PUBLIC_BING_SITE_VERIFICATION`.
- Worker secret `CONTACT_WEBHOOK_URL`: configure through Cloudflare/Wrangler
  after the preview Worker exists; use a dedicated preview destination.

The R2 bucket `journeysync-preview-apks` must be created in the approved
Cloudflare account before the manual deploy job is used. This machine is not
authenticated to Cloudflare, so no remote bucket, object, or Worker was created.

## DNSSEC status

The owner reports that GoDaddy now has a DS record with key tag `2371`,
algorithm `13`, and digest type `2`, while Cloudflare reports pending. No DNS or
DNSSEC action was performed. Treat validation as pending until Cloudflare shows
Active and independent DS/DNSKEY validation succeeds.
