// R3 截图：试卷发布重构（草稿 → 发布弹窗 → 调整发布 → 学生列表 → 答题倒计时）
// 用法：node --experimental-websocket docs/shot-R3.mjs   （需 vite 5173 + 网关 8899 在线）
import { spawn, execFileSync } from 'node:child_process'
import { mkdtempSync, mkdirSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const MYSQL = 'D:\\mysql\\mysql-9.3.0-winx64\\bin\\mysql.exe'
const PORT = 9233
const BASE = 'http://127.0.0.1:5173'
const NAME = 'R3截图卷-数据结构期中'
const outDir = join(dirname(fileURLToPath(import.meta.url)), 'screens')
mkdirSync(outDir, { recursive: true })
const profile = mkdtempSync(join(tmpdir(), 'kxm-shot-r3-'))
const sleep = (ms) => new Promise((r) => setTimeout(r, ms))

function sql(stmt) {
  try {
    return execFileSync(MYSQL, ['-uroot', '-p12345', '--default-character-set=utf8mb4', '-N', '-B', '-e', stmt], {
      stdio: ['ignore', 'pipe', 'ignore'], encoding: 'utf8'
    }).trim()
  } catch (e) { return '' }
}
function cleanup() {
  const stmts = [
    `DELETE a FROM kxm_exam.exam_answer a JOIN kxm_exam.exam_examination_record r ON r.id=a.exam_record_id JOIN kxm_exam.exam_examination e ON e.id=r.examination_id WHERE e.examination_name = '${NAME}'`,
    `DELETE r FROM kxm_exam.exam_examination_record r JOIN kxm_exam.exam_examination e ON e.id=r.examination_id WHERE e.examination_name = '${NAME}'`,
    `DELETE b FROM kxm_exam.exam_paper_class b JOIN kxm_exam.exam_examination e ON e.id=b.examination_id WHERE e.examination_name = '${NAME}'`,
    `DELETE s FROM kxm_exam.exam_examination_subject s JOIN kxm_exam.exam_examination e ON e.id=s.examination_id WHERE e.examination_name = '${NAME}'`,
    `DELETE FROM kxm_exam.exam_examination WHERE examination_name = '${NAME}'`,
    `DELETE FROM kxm_system.sys_message_read WHERE message_id IN (SELECT id FROM kxm_system.sys_message WHERE title = '新测验发布：${NAME}')`,
    `DELETE FROM kxm_system.sys_message_receiver WHERE message_id IN (SELECT id FROM kxm_system.sys_message WHERE title = '新测验发布：${NAME}')`,
    `DELETE FROM kxm_system.sys_message WHERE title = '新测验发布：${NAME}'`
  ]
  for (const s of stmts) sql(s)
}
function isoLocal(d) {
  const p = (n) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())}`
}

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
const ROW_BTN = (rowText, btnText) => `(() => {
  const row = [...document.querySelectorAll('.el-table__row')].find(r => r.offsetParent !== null && r.innerText.includes(${JSON.stringify(rowText)}));
  if (!row) return false;
  const b = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === ${JSON.stringify(btnText)} && b.offsetParent !== null);
  if (!b) return false; b.click(); return true;
})()`

async function main() {
  cleanup()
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

  // 1) 教师建一张草稿卷
  await nav(`${BASE}/login`, 2500)
  await loginAs('T30101', 'kxm123456')
  const pid = await evaluate(`(async () => {
    const t = localStorage.getItem('kxm_token');
    const r = await fetch('/api/exam/paper', { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + t },
      body: JSON.stringify({ examinationName: ${JSON.stringify(NAME)}, courseId: 2898, durationMinute: 60, randomCount: 5, gradeMode: 0 }) });
    const j = await r.json();
    return j.data;
  })()`)
  console.log('draft paper id =', pid)

  await nav(`${BASE}/papers`, 3800)
  await shot('09-教师试卷列表-草稿.png')

  // 2) 发布弹窗：勾 1 人班 + 填截止时间
  await evaluate(ROW_BTN(NAME, '发布'))
  await sleep(1700)
  await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    const c = d && [...d.querySelectorAll('.el-checkbox')].find(c => c.offsetParent !== null && c.innerText.includes('1 人') && !c.classList.contains('is-disabled'));
    if (c) c.click();
  })()`)
  await sleep(400)
  const endStr = new Date(Date.now() + 2 * 3600 * 1000)
  const pad = (n) => String(n).padStart(2, '0')
  const endTxt = `${endStr.getFullYear()}-${pad(endStr.getMonth() + 1)}-${pad(endStr.getDate())} ${pad(endStr.getHours())}:${pad(endStr.getMinutes())}:${pad(endStr.getSeconds())}`
  await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    const fi = [...d.querySelectorAll('.el-form-item')].find(f => (f.querySelector('.el-form-item__label')?.innerText || '').includes('截止时间'));
    const el = fi && fi.querySelector('input');
    if (!el) return false;
    const set = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
    set.call(el, ${JSON.stringify(endTxt)});
    el.dispatchEvent(new Event('input', { bubbles: true }));
    el.dispatchEvent(new Event('change', { bubbles: true }));
    el.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', keyCode: 13, bubbles: true }));
    el.dispatchEvent(new Event('blur', { bubbles: true }));
    return true;
  })()`)
  await sleep(700)
  await shot('10-发布弹窗-选班与截止时间.png')
  await evaluate(`(() => { const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null); const b = d && [...d.querySelectorAll('button')].find(b => b.innerText.trim() === '取消'); if (b) b.click() })()`)
  await sleep(700)

  // 3) 用接口真正发布 → 刷新 → 打开「调整发布」截图
  await evaluate(`(async () => {
    const t = localStorage.getItem('kxm_token');
    await fetch('/api/exam/paper/${pid}/publish', { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + t },
      body: JSON.stringify({ classIds: [44], endTime: ${JSON.stringify(isoLocal(endStr))} }) });
  })()`)
  await nav(`${BASE}/papers`, 3600)
  await shot('11-教师试卷列表-已发布进行中.png')
  await evaluate(ROW_BTN(NAME, '调整发布'))
  await sleep(1700)
  await shot('12-调整发布-已发班级与撤回.png')
  await evaluate(`(() => { const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null); const b = d && [...d.querySelectorAll('button')].find(b => b.innerText.trim() === '取消'); if (b) b.click() })()`)
  await sleep(600)

  // 4) 学生：试卷列表 + 答题页倒计时
  await loginAs('23301101', 'kxm123456')
  await nav(`${BASE}/papers`, 3600)
  await shot('13-学生试卷列表-进行中.png')
  await evaluate(ROW_BTN(NAME, '开始答题'))
  await sleep(3800)
  await shot('14-答题页-截止倒计时.png')
}

try { await main() } catch (e) { console.error('SHOT ERROR:', e) } finally {
  try { ws && ws.close() } catch {}
  try { chrome.kill() } catch {}
  try { cleanup() } catch {}
  setTimeout(() => process.exit(0), 800)
}