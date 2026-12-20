// R2.5 截图：教务管理（统计+行政班卡片+名单抽屉+排课）/ 我的授课 / 我的课表
// 用法：node --experimental-websocket docs/shot-R2.5.mjs
import { spawn } from 'node:child_process'
import { mkdtempSync, mkdirSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const PORT = 9231
const BASE = 'http://127.0.0.1:5173'
const outDir = join(dirname(fileURLToPath(import.meta.url)), 'screens')
mkdirSync(outDir, { recursive: true })
const profile = mkdtempSync(join(tmpdir(), 'kxm-shot-r25-'))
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

  // 管理员：教务管理（行政班卡片 + 统计）
  await loginAs('admin', 'admin123')
  await nav(`${BASE}/admin/edu`, 4200)
  await shot('01-教务管理-概览与行政班.png')

  // 行政班学生名单抽屉
  await evaluate(`(() => { const c = [...document.querySelectorAll('.cohort-card')].find(c => c.innerText.includes('23级软件工程1班')); if (c) c.click() })()`)
  await sleep(2000)
  await shot('02-教务管理-班级学生名单抽屉.png')
  await evaluate(`(() => { const d = [...document.querySelectorAll('.el-drawer')].find(d => d.offsetParent !== null); const c = d && d.querySelector('.el-drawer__close-btn'); if (c) c.click() })()`)
  await sleep(700)

  // 排课页签
  await evaluate(`(() => { const it = [...document.querySelectorAll('.el-tabs__item')].find(e => e.innerText.trim() === '排课'); if (it) it.click() })()`)
  await sleep(2200)
  await shot('03-教务管理-排课与课前提醒.png')

  // 教师：我的授课
  await loginAs('T30101', 'kxm123456')
  await nav(`${BASE}/teaching`, 3600)
  await shot('04-我的授课-卡片式.png')

  // 学生：我的课表
  await loginAs('23301101', 'kxm123456')
  await nav(`${BASE}/timetable`, 3600)
  await shot('05-我的课表-周网格.png')

  // 学生：消息里的上课提醒
  await nav(`${BASE}/messages`, 3200)
  await shot('06-学生消息-上课提醒.png')
}

try { await main() } catch (e) { console.error('SHOT ERROR:', e) } finally {
  try { ws && ws.close() } catch {}
  try { chrome.kill() } catch {}
}