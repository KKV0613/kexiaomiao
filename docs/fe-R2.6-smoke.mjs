// R2.6 前端验收（真实 Chromium + CDP）：教务管理「学期设置」页签
// ① 页签存在并展示学期列表（起始日 / 第 1 周周一 / 今天第几周）
// ② 编辑弹窗回填正确；直接保存走通 upsert（数据不变）
// ③ 新增弹窗未填学期点保存被校验拦截
// 用法：node --experimental-websocket docs/fe-R2.6-smoke.mjs
import { spawn } from 'node:child_process'
import { mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const PORT = 9230
const BASE = 'http://127.0.0.1:5173'
const profile = mkdtempSync(join(tmpdir(), 'kxm-cdp-r26-'))

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
let pass = 0
let fail = 0
function T(name, ok, detail = '') {
  if (ok) { console.log(`[PASS] ${name}  ${detail}`); pass++ }
  else { console.log(`[FAIL] ${name}  ${detail}`); fail++ }
}

const chrome = spawn(CHROME, [
  `--remote-debugging-port=${PORT}`,
  `--user-data-dir=${profile}`,
  '--headless=new',
  '--no-first-run',
  '--no-default-browser-check',
  '--disable-gpu',
  'about:blank'
], { stdio: 'ignore' })

let ws
let seq = 0
const pending = new Map()
const consoleErrors = []
const pageErrors = []

function send(method, params = {}) {
  const id = ++seq
  ws.send(JSON.stringify({ id, method, params }))
  return new Promise((resolve, reject) => {
    pending.set(id, { resolve, reject })
    setTimeout(() => {
      if (pending.has(id)) { pending.delete(id); reject(new Error(`timeout ${method}`)) }
    }, 30000)
  })
}

async function evaluate(expression) {
  const r = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true })
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.text + ' ' + (r.exceptionDetails.exception?.description || ''))
  return r.result.value
}

async function nav(url, wait = 3000) {
  await send('Page.navigate', { url })
  await sleep(wait)
}

async function loginAs(username, password) {
  return await evaluate(`(async () => {
    const r = await fetch('/api/auth/login', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: '${username}', password: '${password}' })
    })
    const j = await r.json()
    if (j.code !== 200) return { code: j.code, msg: j.msg }
    localStorage.setItem('kxm_token', j.data.token)
    localStorage.setItem('kxm_roles', JSON.stringify(j.data.roles || []))
    return { code: 200, roles: j.data.roles }
  })()`)
}

const CLICK_TAB_JS = (text) => `(() => {
  const it = [...document.querySelectorAll('.el-tabs__item')].find(e => e.innerText.trim() === ${JSON.stringify(text)});
  if (!it) return false; it.click(); return true;
})()`

const VISIBLE_DIALOG_CLICK_BTN = (text) => `(() => {
  const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
  if (!d) return false;
  const b = [...d.querySelectorAll('button')].find(b => b.innerText.trim() === ${JSON.stringify(text)} && b.offsetParent !== null);
  if (!b) return false; b.click(); return true;
})()`

async function main() {
  let targets
  for (let i = 0; i < 40; i++) {
    try {
      targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json()
      if (targets.length) break
    } catch {}
    await sleep(300)
  }
  const page = targets.find((t) => t.type === 'page')
  ws = new WebSocket(page.webSocketDebuggerUrl)
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej })
  ws.onmessage = (ev) => {
    const msg = JSON.parse(ev.data)
    if (msg.id && pending.has(msg.id)) {
      const { resolve, reject } = pending.get(msg.id)
      pending.delete(msg.id)
      msg.error ? reject(new Error(msg.error.message)) : resolve(msg.result)
      return
    }
    if (msg.method === 'Runtime.consoleAPICalled' && msg.params.type === 'error') {
      consoleErrors.push(msg.params.args.map((a) => a.value ?? a.description ?? '').join(' '))
    }
    if (msg.method === 'Runtime.exceptionThrown') {
      pageErrors.push(msg.params.exceptionDetails.text + ' ' + (msg.params.exceptionDetails.exception?.description || ''))
    }
  }
  await send('Page.enable')
  await send('Runtime.enable')

  await nav(`${BASE}/login`, 2500)
  const r = await loginAs('admin', 'admin123')
  T('管理员登录', r.code === 200, JSON.stringify(r.msg || r.roles))
  await nav(`${BASE}/admin/edu`, 4200)

  let txt = await evaluate('document.body.innerText')
  T('教务管理有「学期设置」页签', txt.includes('学期设置'))
  await evaluate(CLICK_TAB_JS('学期设置'))
  await sleep(1800)
  txt = await evaluate('document.body.innerText')
  T('学期设置页文案说明起始日规则', txt.includes('第 1 周起始日') && txt.includes('第 1 周周一') && txt.includes('今天第几周'))

  const rows = await evaluate("[...document.querySelectorAll('.el-table__row')].filter(r => r.offsetParent !== null).map(r => r.innerText.replace(/\\s+/g,' ').trim())")
  T('学期列表有 2 条配置（2026-2027-1 / 2026-2027-2）', rows.length === 2 && rows.some((x) => x.includes('2026-2027-1')) && rows.some((x) => x.includes('2026-2027-2')), JSON.stringify(rows))
  const r1 = rows.find((x) => x.includes('2026-2027-1')) || ''
  T('2026-2027-1 行：起始日 2026-09-01、第 1 周周一 2026-08-31、今天第 16 周', r1.includes('2026-09-01') && r1.includes('2026-08-31') && r1.includes('第 16 周'), r1)
  const r2 = rows.find((x) => x.includes('2026-2027-2')) || ''
  T('2026-2027-2 行：今天不在本学期', r2.includes('不在本学期') && r2.includes('2027-02-23') && r2.includes('2027-02-22'), r2)

  // 编辑弹窗回填 + 直接保存
  await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.offsetParent !== null && r.innerText.includes('2026-2027-1'));
    if (!row) return false;
    const b = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === '编辑'); if (!b) return false; b.click(); return true;
  })()`)
  await sleep(1200)
  const dlg = await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    if (!d) return null;
    const inputs = [...d.querySelectorAll('input')].map(i => i.value);
    return { title: d.querySelector('.el-dialog__title')?.innerText || '', text: d.innerText.replace(/\\s+/g,' '), inputs };
  })()`)
  T('点「编辑」弹出「编辑学期起始日」并回填学期与日期', !!dlg && dlg.title === '编辑学期起始日' && dlg.text.includes('2026-2027-1') && dlg.inputs.includes('2026-09-01'), JSON.stringify(dlg && dlg.inputs))
  T('弹窗里有起始日选择器与说明文案', !!dlg && dlg.text.includes('第 1 周起始日') && dlg.text.includes('该日期所在周的周一') && dlg.text.includes('备注'))

  await evaluate(VISIBLE_DIALOG_CLICK_BTN('保存'))
  await sleep(1800)
  const msgTxt = await evaluate("[...document.querySelectorAll('.el-message')].map(e => e.innerText.trim()).join('|')")
  const stillOpen = await evaluate("[...document.querySelectorAll('.el-dialog')].some(d => d.offsetParent !== null)")
  T('直接点「保存」走通 upsert：提示已保存、弹窗关闭', msgTxt.includes('已保存') && !stillOpen, `msg=${msgTxt} open=${stillOpen}`)
  const rowsAfter = await evaluate("[...document.querySelectorAll('.el-table__row')].filter(r => r.offsetParent !== null).map(r => r.innerText.replace(/\\s+/g,' ').trim())")
  T('保存后列表仍是 2 条且 2026-2027-1 配置未变', rowsAfter.length === 2 && (rowsAfter.find((x) => x.includes('2026-2027-1')) || '').includes('2026-09-01'), JSON.stringify(rowsAfter))

  // 新增弹窗：不填直接保存被校验拦截
  await evaluate(`(() => { const b = [...document.querySelectorAll('button')].find(b => b.offsetParent !== null && b.innerText.includes('新增 / 修改学期起始日')); if (!b) return false; b.click(); return true })()`)
  await sleep(1000)
  const addTitle = await evaluate(`(() => { const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null); return d ? d.querySelector('.el-dialog__title')?.innerText : '' })()`)
  await evaluate(VISIBLE_DIALOG_CLICK_BTN('保存'))
  await sleep(900)
  const warnTxt = await evaluate("[...document.querySelectorAll('.el-message')].map(e => e.innerText.trim()).join('|')")
  T('「新增 / 修改学期起始日」弹窗：不填学期点保存被拦截（提示选择或输入学期）', addTitle === '新增学期起始日' && warnTxt.includes('请选择或输入学期'), `title=${addTitle} msg=${warnTxt}`)
  await evaluate(VISIBLE_DIALOG_CLICK_BTN('取消'))
  await sleep(600)

  T('浏览器无未捕获 JS 异常', pageErrors.length === 0, pageErrors.slice(0, 3).join(' || '))
  T('浏览器控制台无 error 日志', consoleErrors.length === 0, consoleErrors.slice(0, 3).join(' || '))

  console.log(`\n==== R2.6 前端验收：PASS=${pass} FAIL=${fail} ====`)
}

try {
  await main()
} catch (e) {
  console.error('SCRIPT ERROR:', e)
  fail++
} finally {
  try { ws && ws.close() } catch {}
  try { chrome.kill() } catch {}
  process.exit(fail > 0 ? 1 : 0)
}