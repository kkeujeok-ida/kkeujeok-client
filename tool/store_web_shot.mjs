// Screenshot of the real web app showing the sample note (Google sign-in and
// Drive are answered locally; nothing leaves this machine).
// Run from kkeujeok-client, after store_web_notes_test: node tool/store_web_shot.mjs
import { spawn } from 'node:child_process'
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const out = '../store_assets/raw-web.png'
const chrome = 'C:/Program Files/Google/Chrome/Application/chrome.exe'
const app = 'http://localhost:5173/'
const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const notes = readdirSync('build/store_web').map((f) => [f.slice(0, -4), readFileSync(join('build/store_web', f)).toString('base64')])

const vite = spawn(process.execPath, ['node_modules/vite/bin/vite.js'], { cwd: '../kkeujeok-web', stdio: 'ignore' })
const profile = mkdtempSync(join(tmpdir(), 'kkj-web-'))
const browser = spawn(chrome, ['--headless=new', '--remote-debugging-port=9333', `--user-data-dir=${profile}`, '--hide-scrollbars', 'about:blank'], { stdio: 'ignore' })

try {
  let target
  for (let i = 0; i < 100 && !target; i++) {
    await sleep(200)
    target = await fetch('http://127.0.0.1:9333/json').then((r) => r.json()).then((l) => l.find((t) => t.type === 'page'), () => null)
  }
  for (let i = 0; i < 100; i++) {
    if (await fetch(app).then((r) => r.ok, () => false)) break
    await sleep(200)
  }
  const ws = new WebSocket(target.webSocketDebuggerUrl)
  await new Promise((r) => (ws.onopen = r))
  let id = 0
  const waiting = new Map()
  const send = (method, params = {}) =>
    new Promise((resolve) => {
      waiting.set(++id, resolve)
      ws.send(JSON.stringify({ id, method, params }))
    })
  const root = { id: 'rootid', name: 'Kkeujeok', mimeType: 'application/vnd.google-apps.folder', trashed: false, appProperties: { kkeujeokId: 'root' }, parents: ['my-drive'], createdTime: '2026-01-01T00:00:00Z', modifiedTime: '2026-01-01T00:00:00Z' }
  const answer = (url) => {
    if (url.includes('gsi/client')) return ['text/javascript', '']
    if (url.includes('userinfo')) return ['application/json', JSON.stringify({ sub: '1', email: 'haru@example.com' })]
    return ['application/json', JSON.stringify(url.includes('/files?') ? { files: decodeURIComponent(url).includes('root') ? [root] : [] } : root)]
  }
  ws.onmessage = (e) => {
    const m = JSON.parse(e.data)
    if (m.id) return waiting.get(m.id)?.(m.result)
    if (m.method !== 'Fetch.requestPaused') return
    const [type, body] = answer(m.params.request.url)
    void send('Fetch.fulfillRequest', {
      requestId: m.params.requestId,
      responseCode: 200,
      responseHeaders: [{ name: 'content-type', value: type }, { name: 'access-control-allow-origin', value: '*' }, { name: 'access-control-allow-headers', value: '*' }],
      body: Buffer.from(body).toString('base64'),
    })
  }
  const run = async (expression) => (await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true }))?.result?.value
  await send('Page.enable')
  await send('Fetch.enable', { patterns: [{ urlPattern: '*google*' }] })
  await send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 720, deviceScaleFactor: 2, mobile: false })
  await send('Page.addScriptToEvaluateOnNewDocument', {
    source: `
      window.google = { accounts: { oauth2: {
        initTokenClient: (cfg) => ({ requestAccessToken: () => setTimeout(() => cfg.callback({ access_token: 'sample' })) }),
        hasGrantedAllScopes: () => true, revoke: () => {} } } };
      localStorage.setItem('kkeujeok.signedIn', JSON.stringify({ sub: '1', email: 'haru@example.com' }));
      localStorage.setItem('kkeujeok.language', 'en');
      localStorage.setItem('kkeujeok.hint.penEdit', '1');`,
  })
  await send('Page.navigate', { url: app })
  await sleep(5000) // the app creates its database
  console.log(
    await run(`(async () => {
      const db = await new Promise((ok, no) => { const r = indexedDB.open('kkeujeok-notes'); r.onsuccess = () => ok(r.result); r.onerror = no });
      const tx = db.transaction(['notes', 'base', 'sync'], 'readwrite');
      for (const [noteId, b64] of ${JSON.stringify(notes)}) {
        const bytes = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
        tx.objectStore('notes').put(bytes, noteId);
        tx.objectStore('base').put(bytes, noteId);
        tx.objectStore('sync').put({ fileId: 'f' + noteId, baseHeadRevisionId: 'r1', state: 'synced' }, noteId);
      }
      await new Promise((ok) => (tx.oncomplete = ok));
      db.close();
      return 'seeded';
    })()`),
  )
  await send('Page.navigate', { url: app + '?again' })
  await sleep(5000)
  const title = 'Photosynthesis'
  console.log(
    await run(`(() => {
      const el = [...document.querySelectorAll('a, button, [role=button], li')].find((e) => e.textContent.includes('${title}'));
      if (!el) return 'no card: ' + document.body.innerText.slice(0, 300);
      (el.matches('a, button') ? el : el.querySelector('a, button') ?? el).click();
      return 'opened';
    })()`),
  )
  await sleep(5000)
  const shot = await send('Page.captureScreenshot', { format: 'png' })
  mkdirSync(join(out, '..'), { recursive: true })
  writeFileSync(out, Buffer.from(shot.data, 'base64'))
  ws.close()
} finally {
  browser.kill()
  vite.kill()
}
process.exit(0)
