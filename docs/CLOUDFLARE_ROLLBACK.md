# Cloudflare rollback

Use this runbook if the approved production cutover causes route, API,
authentication, download, SEO, or availability regressions.

## Immediate rollback

1. Detach or disable only the newly attached Worker routes/custom domains.
2. Restore the exact recorded pre-cutover apex and `www` routing/proxy state if
   it was changed. Do not alter nameservers, DNSSEC, DKIM, DMARC, verification
   records, SSL mode, or unrelated DNS.
3. Confirm Vercel serves the apex, `www`, and the original APK.
4. Purge only affected Cloudflare cache entries if necessary.
5. Verify homepage and every discovered route, `/api/contact`, Supabase browser
   access, `robots.txt`, `sitemap.xml`, and the APK byte length/SHA-256.

## Preserve evidence

Keep the failed Worker version, logs, R2 object, deployment identifier, and
configuration for diagnosis. Do not delete Vercel or overwrite either APK.
Record the rollback time, symptoms, checks, and owner decision in the migration
report without copying secrets or user data.

Rollback is complete only after production is healthy on Vercel and monitoring
shows no continuing errors. A later retry requires a new reviewed deployment
and explicit cutover approval.
