import fs from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';

const port = process.env.CHROME_DEBUG_PORT ?? '9222';
const baseUrl = process.env.QA_BASE_URL ?? 'http://127.0.0.1:3000';
const outputDir = process.env.QA_OUTPUT_DIR ?? path.join(os.tmpdir(), 'journeysync-responsive-qa');
const widths = [1920, 1440, 1366, 1024, 768, 430, 390, 375, 360];
const routes = ['/', '/contact', '/how-it-works', '/about', '/download', '/terms', '/features', '/safety', '/faq', '/privacy', '/cookies', '/community-guidelines', '/safety-guidelines', '/account-deletion', '/404', '/500', '/maintenance', '/offline', '/403'];
const target = (await fetch(`http://127.0.0.1:${port}/json`).then((r) => r.json())).find((item) => item.type === 'page');
if (!target?.webSocketDebuggerUrl) throw new Error('No Chromium page target is available.');
const socket = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((resolve, reject) => { socket.addEventListener('open', resolve, { once: true }); socket.addEventListener('error', reject, { once: true }); });
let commandId = 0;
const pending = new Map();
socket.addEventListener('message', (event) => { const message = JSON.parse(event.data); const task = pending.get(message.id); if (!task) return; pending.delete(message.id); if (message.error) task.reject(new Error(message.error.message)); else task.resolve(message.result); });
function send(method, params = {}) { const id = ++commandId; socket.send(JSON.stringify({ id, method, params })); return new Promise((resolve, reject) => pending.set(id, { resolve, reject })); }
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
await fs.mkdir(outputDir, { recursive: true });
await send('Page.enable'); await send('Runtime.enable');
const results = [];
for (const route of routes) {
  for (const width of widths) {
    const height = width >= 768 ? (width === 1920 ? 1080 : width === 1440 ? 900 : 768) : width === 430 ? 932 : width === 390 ? 844 : width === 375 ? 812 : 800;
    await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: width < 768 });
    await send('Page.navigate', { url: `${baseUrl}${route}` }); await wait(250);
    const evaluation = await send('Runtime.evaluate', { expression: `JSON.stringify({viewport:innerWidth,scrollWidth:document.documentElement.scrollWidth,overflow:document.documentElement.scrollWidth>innerWidth,brokenImages:[...document.images].filter(i=>!i.complete||i.naturalWidth===0).length,links:[...document.querySelectorAll('a[href]')].filter(a=>a.getAttribute('href')==='#'||a.getAttribute('href')==='').length})`, returnByValue: true });
    const data = JSON.parse(evaluation.result.value); results.push({ route, width, height, ...data });
    if (width === 1440 || width === 390) {
      const shot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
      const name = `${route === '/' ? 'home' : route.slice(1)}-${width}.png`;
      await fs.writeFile(path.join(outputDir, name), Buffer.from(shot.data, 'base64'));
    }
  }
}
await fs.writeFile(path.join(outputDir, 'results.json'), `${JSON.stringify(results, null, 2)}\n`);
socket.close();
const failures = results.filter((item) => item.overflow || item.brokenImages || item.links);
console.log(JSON.stringify({ pages: routes.length, checks: results.length, failures, outputDir }, null, 2));
if (failures.length) process.exitCode = 1;
