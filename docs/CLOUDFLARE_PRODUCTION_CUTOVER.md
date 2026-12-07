# Cloudflare production cutover

Status: **not approved and not executed**. This runbook is for a separately
approved maintenance window after the preview Worker has passed remote tests.

## Preconditions

- The scoped Cloudflare token is newly issued and stored outside Git. Never use
  a token previously pasted into chat or logs.
- `migration/cloudflare` is reviewed; CI, `npm run lint`,
  `npm run security:check`, `npm run build`, and `npm run cf:check` pass.
- A remote preview passes route, responsive, console, contact-webhook,
  Supabase, SEO, security-header, and APK integrity tests.
- Export the eight current DNS records, proxy states, TTLs, SSL mode, and DNSSEC
  status to a private change record. Confirm Vercel is healthy and retained.
- Record the source APK byte length and SHA-256 before upload.

## Production resources

Create production resources only after approval:

1. A private R2 bucket dedicated to JourneySync production APKs. Do not enable
   public listing or public writes.
2. A production Worker with a separate Wrangler environment/name and an R2
   binding named `JOURNEYSYNC_APKS`.
3. Build-time public Supabase and verification variables, plus the private
   `CONTACT_WEBHOOK_URL` Worker secret. Never use a service-role key.
4. Observability for Worker errors and requests, within the approved plan.

Upload `journeysync.apk` with
`application/vnd.android.package-archive`, then download it through a temporary
production Worker URL and compare byte length and SHA-256 with the source. Do
not overwrite the current production APK during preview validation.

## Cutover sequence

1. Freeze migration changes and repeat all local and remote preview checks.
2. Deploy the production Worker without attaching the public domain.
3. Verify all routes, `POST /api/contact` using the approved test destination,
   Supabase browser access, metadata, `robots.txt`, and `sitemap.xml`.
4. Verify `/journeysync.apk`: 200/HEAD, MIME type, attachment filename,
   no-store policy, byte ranges, full length, and SHA-256.
5. Obtain the owner's explicit go-ahead for traffic routing.
6. Attach only the approved apex and `www` Worker routes/custom domains. Do not
   change nameservers, DNSSEC, mail records, HSTS settings, or unrelated DNS.
7. Test apex and `www` over HTTPS from multiple networks. Confirm canonical and
   redirect behavior, contact delivery, Supabase, and the APK again.
8. Monitor Worker errors, latency, origin traffic, and contact failures closely.
   Keep Vercel and its APK intact throughout the observation period.

## Acceptance and cleanup

The cutover is accepted only when every production check passes and the owner
confirms stability. Removing Vercel, changing DNS records, enabling HSTS at the
zone, or deleting rollback resources requires another explicit approval.
