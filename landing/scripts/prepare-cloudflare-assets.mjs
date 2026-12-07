import { access, rm, writeFile } from 'node:fs/promises';
import path from 'node:path';

const outputDirectory = path.resolve('.open-next', 'assets');
const generatedApk = path.join(outputDirectory, 'journeysync.apk');
const sourceApk = path.resolve('public', 'journeysync.apk');

await access(outputDirectory);
await access(sourceApk);

// The APK exceeds Cloudflare's 25 MiB Static Assets limit and is served from
// the JOURNEYSYNC_APKS R2 binding by cloudflare/worker.ts instead.
await rm(generatedApk, { force: true });
await writeFile(path.join(outputDirectory, '.assetsignore'), 'journeysync.apk\n', 'utf8');

console.log('Prepared Cloudflare assets: journeysync.apk excluded for R2 delivery.');
