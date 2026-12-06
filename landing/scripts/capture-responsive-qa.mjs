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
    await send('Page.navigate', { url: `${baseUrl}${route}` }); await wait(450);
    const evaluation = await send('Runtime.evaluate', { expression: `JSON.stringify({viewport:innerWidth,scrollWidth:document.documentElement.scrollWidth,overflow:document.documentElement.scrollWidth>innerWidth,brokenImages:[...document.images].filter(i=>{const r=i.getBoundingClientRect();return r.bottom>0&&r.top<innerHeight&&(!i.complete||i.naturalWidth===0)}).length,links:[...document.querySelectorAll('a[href]')].filter(a=>a.getAttribute('href')==='#'||a.getAttribute('href')==='').length})`, returnByValue: true });
    const data = JSON.parse(evaluation.result.value); results.push({ route, width, height, ...data });
    if ([1920, 1440, 1366, 430, 390, 375].includes(width)) {
      const shot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
      const name = `${route === '/' ? 'home' : route.slice(1)}-${width}.png`;
      await fs.writeFile(path.join(outputDir, name), Buffer.from(shot.data, 'base64'));
    }
  }
}

const sectionKeys = ['home', 'features', 'how-it-works', 'safety', 'about', 'faq', 'contact', 'download'];
const interactionResults = [];
for (const width of [1440, 390]) {
  await send('Emulation.setDeviceMetricsOverride', { width, height: width === 1440 ? 900 : 844, deviceScaleFactor: 1, mobile: width < 768 });
  await send('Page.navigate', { url: `${baseUrl}/` }); await wait(800);
  if (width < 768) {
    await send('Runtime.evaluate', { expression: `document.querySelector('#menuToggle')?.click()` }); await wait(220);
  }
  for (const key of sectionKeys) {
    await send('Runtime.evaluate', { expression: `document.querySelector('.${width < 768 ? 'stitch-home-mobile' : 'stitch-home-desktop'} a[href="#${key}"]')?.click()` });
    await wait(850);
    const evaluation = await send('Runtime.evaluate', { expression: `JSON.stringify((()=>{const key='${key}';const target=[...document.querySelectorAll('[data-section-key="'+key+'"]')].find(e=>e.offsetParent!==null);const drawer=document.querySelector('#mobileDrawer');return{key,hash:location.hash,top:target?Math.round(target.getBoundingClientRect().top):null,viewportHeight:innerHeight,active:!!document.querySelector('a[href="#'+key+'"].is-active'),menuClosed:!drawer||!drawer.classList.contains('is-open'),bodyUnlocked:!document.body.classList.contains('menu-open')}})())`, returnByValue: true });
    interactionResults.push({ width, ...JSON.parse(evaluation.result.value) });
    if (width < 768 && key !== sectionKeys.at(-1)) {
      await send('Runtime.evaluate', { expression: `document.querySelector('#menuToggle')?.click()` }); await wait(220);
    }
  }
}
await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-reduced-motion', value: 'reduce' }] });
await send('Page.navigate', { url: `${baseUrl}/` }); await wait(500);
const reducedMotion = JSON.parse((await send('Runtime.evaluate', { expression: `JSON.stringify({matches:matchMedia('(prefers-reduced-motion: reduce)').matches,hidden:[...document.querySelectorAll('[data-reveal]')].filter(e=>getComputedStyle(e).opacity==='0').length})`, returnByValue: true })).result.value);
await fs.writeFile(path.join(outputDir, 'results.json'), `${JSON.stringify({ results, interactionResults, reducedMotion }, null, 2)}\n`);
socket.close();
const failures = results.filter((item) => item.overflow || item.brokenImages || item.links);
const interactionFailures = interactionResults.filter((item) => item.hash !== `#${item.key}` || item.top === null || item.top < 0 || item.top >= item.viewportHeight || !item.active || !item.menuClosed || !item.bodyUnlocked);
console.log(JSON.stringify({ pages: routes.length, checks: results.length, failures, interactionFailures, reducedMotion, outputDir }, null, 2));
if (failures.length || interactionFailures.length || !reducedMotion.matches || reducedMotion.hidden) process.exitCode = 1;
