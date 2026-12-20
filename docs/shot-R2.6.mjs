// R2.6 截图：教务管理 → 学期设置（列表 + 编辑弹窗）
// 用法：node --experimental-websocket docs/shot-R2.6.mjs
import { spawn } from 'node:child_process'
import { mkdtempSync, mkdirSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const PORT = 9232
const BASE = 'http://127.0.0.1:5173'
const outDir = join(dirname(fileURLToPath(import.meta.url)), 'screens')
mkdirSync(outDir, { recursive: true })
const profile = mkdtempSync(join(tmpdir(), 'kxm-shot-r26-'))
const sleep = (ms) => new Promise((r) => setTimeout(r, ms))

const chrome = spawn(CHROME, [
  `--remote-debugging-port=${PORT}`,
  `--user-data-dir=${profile}`,
  '--headless=new',
  '--no-first-run',
  '--disable-gpu',
  '--window-size=1560,980',
  'about:blank'
], { stdio: 'ignore' })

let ws, seq = 0
const pending = new Map()
function send(method, params = {}) {
  const id = ++seq
  ws.send(JSON.stringify({ id, method, params }))
  return new Promise((resolve, reject) => {
    pending.set(id, { resolve, reject })
    setTimeout(() => pending.has(id) && (pending.delete(id), reject(new Error('timeout ' + method))), 30000)
  })
}
async function evaluate(expression) {
  const r = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true })
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.text)
  return r.result.value
}
async function nav(url, wait = 3200) {
  await send('Page.navigate', { url })
  await sleep(wait)
}
async function loginAs(username, password) {
  return evaluate(`(async () => {
    const r = await fetch('/api/auth/login', { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: '${username}', password: '${password}' }) })
    const j = await r.json()
    if (j.code !== 200) throw new Error(j.msg)
    localStorage.setItem('kxm_token', j.data.token)
    localStorage.setItem('kxm_roles', JSON.stringify(j.data.roles || []))
    return j.code
  })()`)
}
async function shot(name) {
  const r = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false })
  const p = join(outDir, name)
  writeFileSync(p, Buffer.from(r.data, 'base64'))
  console.log('shot ->', p)
}

async function main() {
  let targets
  for (let i = 0; i < 40; i++) {
    try { targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); if (targets.length) break } catch {}
    await sleep(300)
  }
  const page = targets.find((t) => t.type === 'page')
  ws = new WebSocket(page.webSocketDebuggerUrl)
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej })
  ws.onmessage = (ev) => {
    const m = JSON.parse(ev.data)
    if (m.id && pending.has(m.id)) { const { resolve, reject } = pending.get(m.id); pending.delete(m.id); m.error ? reject(new Error(m.error.message)) : resolve(m.result) }
  }
  await send('Page.enable')
  await send('Runtime.enable')
  await send('Emulation.setDeviceMetricsOverride', { width: 1560, height: 980, deviceScaleFactor: 1, mobile: false })

  await nav(`${BASE}/login`, 2500)
  await loginAs('admin', 'admin123')
  await nav(`${BASE}/admin/edu`, 4200)

  await evaluate(`(() => { const it = [...document.querySelectorAll('.el-tabs__item')].find(e => e.innerText.trim() === '学期设置'); if (it) it.click() })()`)
  await sleep(2200)
  await shot('07-学期设置-列表.png')

  await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.offsetParent !== null && r.innerText.includes('2026-2027-1'));
    if (!row) return false;
    const b = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === '编辑'); if (!b) return false; b.click(); return true;
  })()`)
  await sleep(1500)
  await shot('08-学期设置-编辑弹窗.png')
  await evaluate(`(() => { const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null); const b = d && [...d.querySelectorAll('button')].find(b => b.innerText.trim() === '取消'); if (b) b.click() })()`)
}

try { await main() } catch (e) { console.error('SHOT ERROR:', e) } finally {
  try { ws && ws.close() } catch {}
  try { chrome.kill() } catch {}
}