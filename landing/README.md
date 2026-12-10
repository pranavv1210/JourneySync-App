# JourneySync Landing Website

The public JourneySync website is a Next.js App Router application. It contains the product landing pages, generated pages from the checked-in Stitch HTML sources, beta signup experience, and the contact route handler.

## Requirements

- Node.js version compatible with the Next.js version pinned in `package.json`
- npm
- Access to the configured Supabase project for live beta signup behavior

## Install and run locally

From this directory:

```bash
npm ci
npm run dev
```

The development server starts at the local URL printed by Next.js.

## Quality checks

```bash
npm run lint
npm run security:check
npm run build
```

The build command first regenerates the embedded Stitch page source module from `src/stitch/*.html`, then runs the Next.js production build. Do not edit `src/generated/stitch-pages.generated.ts` directly; edit the source HTML and run `npm run stitch:generate`.

## Cloudflare Workers preview

The Cloudflare adapter and Wrangler configuration are included for an isolated preview Worker. The current configuration uses the Worker name `journeysync-preview`, enables Workers.dev preview URLs, and binds the preview R2 bucket as `JOURNEYSYNC_APKS`.

Generate local environment values from the example file:

```bash
cp .dev.vars.example .dev.vars
```

Fill in preview-only values locally. Never commit `.dev.vars`, real webhook URLs, credentials, or service-role keys.

Build and run the local Worker preview:

```bash
npm run cf:preview
```

Run the Cloudflare build, type check, and deployment dry run:

```bash
npm run cf:check
```

Generate the Worker environment type declarations when the Wrangler configuration changes:

```bash
npm run cf:types
```

The `cf:deploy:preview` script performs an actual Wrangler deployment to the configured preview Worker. Do not run it or create Cloudflare resources without the required owner approval and preview credentials. It is not a production cutover command.

## Android APK delivery

The Android APK is larger than Cloudflare's 25 MiB Workers Static Assets per-file limit. The preview Worker therefore serves `/journeysync.apk` from the `JOURNEYSYNC_APKS` R2 binding rather than bundling it as a static asset.

For local-only R2 testing, the repository provides:

```bash
npm run cf:seed-apk:local
```

This writes to Wrangler's local R2 emulator. It does not upload the APK to a remote bucket. A remote upload, production bucket, or public traffic route requires separate approval.

The Worker implementation preserves download metadata and supports HEAD and byte-range requests. Verify content length, MIME type, attachment filename, cache policy, and checksum when testing a preview deployment.

## Supabase and contact configuration

The website uses public Supabase client configuration for browser-side features. The contact handler uses a server-side `CONTACT_WEBHOOK_URL` secret.

- Configure preview Supabase values as Worker variables.
- Store the contact webhook as a local `.dev.vars` value or a Cloudflare Worker secret; never commit it.
- Do not use a Supabase service-role key in browser or public build configuration.
- Test beta signup only with an approved non-production test identity/data record.

See the repository-level README and the Cloudflare migration audit for the migration scope, approval gates, and rollback requirements.

## Deployment status and safety

The Cloudflare setup is intended for an independent preview while the existing production hosting remains unchanged. This README does not authorize production DNS changes, custom-domain routing, DNSSEC changes, R2 production uploads, or removal of the existing hosting environment.

Keep production Vercel configuration and rollback resources intact until a separately approved cutover is completed and verified.
