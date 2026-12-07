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

Local checks completed on 2026-12-07:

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
