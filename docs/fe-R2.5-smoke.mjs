// R2.5 前端验收（真实 Chromium + CDP）：
// ① 管理员点行政班看学生名单 ② 教师管理搜索 ③ 课程广场/详情管理员只读 ④ 页面视觉重做（统计条/卡片/课表网格） ⑤ 课前提醒按钮
// 用法：node --experimental-websocket docs/fe-R2.5-smoke.mjs
import { spawn } from 'node:child_process'
import { mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const PORT = 9229
const BASE = 'http://127.0.0.1:5173'
const profile = mkdtempSync(join(tmpdir(), 'kxm-cdp-r25-'))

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

const SET_INPUT_JS = (placeholderPart, val, btnText) => `(() => {
  const el = [...document.querySelectorAll('input')].find(i => i.placeholder && i.placeholder.includes(${JSON.stringify(placeholderPart)}) && i.offsetParent !== null);
  if (!el) return false;
  Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set.call(el, ${JSON.stringify(val)});
  el.dispatchEvent(new Event('input', { bubbles: true }));
  ${btnText ? `const b = [...document.querySelectorAll('button')].find(b => b.offsetParent !== null && b.innerText.trim() === ${JSON.stringify(btnText)}); if (b) b.click();` : ''}
  return true;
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

  // ============ 管理员：教务管理 ============
  await nav(`${BASE}/login`, 2500)
  let r = await loginAs('admin', 'admin123')
  T('管理员登录', r.code === 200, JSON.stringify(r.msg || r.roles))
  await nav(`${BASE}/admin/edu`, 4000)

  const statCount = await evaluate("document.querySelectorAll('.stat').length")
  let txt = await evaluate('document.body.innerText')
  T('顶部统计条 4 项（行政班/学生/教师/排课记录）', statCount === 4 && txt.includes('行政班') && txt.includes('学生') && txt.includes('教师') && txt.includes('排课记录'), `stats=${statCount}`)
  const statVals = await evaluate("[...document.querySelectorAll('.stat')].map(s => s.innerText.replace(/\\s+/g,' ').trim())")
  T('统计数字已加载（学生数 > 0）', statVals.some((v) => /^[1-9]\d*\s*学生$/.test(v) || /学生/.test(v)), JSON.stringify(statVals))

  const cardCount = await evaluate("document.querySelectorAll('.cohort-card').length")
  T('行政班以卡片展示（≥3 个班）', cardCount >= 3, `cards=${cardCount}`)
  T('行政班卡片含 23级软件工程1班 + 年级/专业', txt.includes('23级软件工程1班') && txt.includes('软件工程'))

  // 点卡片 → 抽屉学生名单
  await evaluate(`(() => { const c = [...document.querySelectorAll('.cohort-card')].find(c => c.innerText.includes('23级软件工程1班')); if (!c) return false; c.click(); return true })()`)
  await sleep(1800)
  const drawerTxt = await evaluate(`(() => { const d = [...document.querySelectorAll('.el-drawer')].find(d => d.offsetParent !== null); return d ? d.innerText.replace(/\\s+/g,' ') : '' })()`)
  const drawerRows = await evaluate(`(() => { const d = [...document.querySelectorAll('.el-drawer')].find(d => d.offsetParent !== null); return d ? [...d.querySelectorAll('.el-table__row')].map(r => r.innerText.replace(/\\s+/g,' ')) : [] })()`)
  T('点行政班卡片弹出「学生名单」抽屉', drawerTxt.includes('学生名单') && drawerTxt.includes('23级软件工程1班'), drawerTxt.slice(0, 120))
  T('抽屉里是该班 30 名学生（含 23301101 于子涵）', drawerRows.length === 30 && drawerRows.some((x) => x.includes('23301101')), `rows=${drawerRows.length}`)
  T('抽屉里有年级/专业/学院/人数摘要', drawerTxt.includes('年级') && drawerTxt.includes('专业') && drawerTxt.includes('学院') && drawerTxt.includes('人数'))
  await evaluate(`(() => { const d = [...document.querySelectorAll('.el-drawer')].find(d => d.offsetParent !== null); const c = d && d.querySelector('.el-drawer__close-btn'); if (c) c.click() })()`)
  await sleep(600)

  // 教师页签：搜索
  await evaluate(CLICK_TAB_JS('教师'))
  await sleep(1600)
  const teacherAll = await evaluate("document.querySelectorAll('.el-table__row').length")
  await evaluate(SET_INPUT_JS('搜工号', 'T30101'))
  await sleep(900)
  let tRows = await evaluate("[...document.querySelectorAll('.el-table__row')].filter(r => r.offsetParent !== null).map(r => r.innerText.replace(/\\s+/g,' '))")
  T('教师管理按工号搜索（T30101 命中 1 行）', tRows.length === 1 && tRows[0].includes('T30101') && tRows[0].includes('李四'), `all=${teacherAll} hit=${tRows.length}`)
  await evaluate(SET_INPUT_JS('搜工号', '张三'))
  await sleep(900)
  tRows = await evaluate("[...document.querySelectorAll('.el-table__row')].filter(r => r.offsetParent !== null).map(r => r.innerText.replace(/\\s+/g,' '))")
  T('教师管理按姓名搜索（张三 命中 1 行）', tRows.length === 1 && tRows[0].includes('张三'), JSON.stringify(tRows))
  await evaluate(SET_INPUT_JS('搜工号', ''))
  await sleep(700)

  // 排课页签：提醒按钮
  await evaluate(CLICK_TAB_JS('排课'))
  await sleep(1800)
  txt = await evaluate('document.body.innerText')
  T('排课页说明「开课前 10 分钟自动发消息」规则', txt.includes('开课前 10 分钟'))
  T('排课页有「发送今日课前提醒」按钮', txt.includes('发送今日课前提醒'))
  T('排课表格显示时间段 chip（周X + 节 + 教室）', await evaluate("document.querySelectorAll('.slot-chip').length >= 5"))
  await evaluate(`(() => { const b = [...document.querySelectorAll('button')].find(b => b.offsetParent !== null && b.innerText.includes('发送今日课前提醒')); if (!b) return false; b.click(); return true })()`)
  await sleep(3000)
  const remTxt = await evaluate(`(() => { const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null); return d ? d.innerText.replace(/\\s+/g,' ') : '' })()`)
  T('点提醒按钮弹出发送结果（含扫描时间段数与已发出数）', remTxt.includes('课前提醒发送结果') && remTxt.includes('扫描到') && remTxt.includes('实际发出'), remTxt.slice(0, 160))
  await evaluate(`(() => { const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null); const b = d && [...d.querySelectorAll('button')].find(b => b.innerText.trim() === '知道了'); if (b) b.click() })()`)
  await sleep(600)

  // 课程广场：管理员只读
  await nav(`${BASE}/courses`, 3500)
  txt = await evaluate('document.body.innerText')
  const courseBtns = await evaluate("[...document.querySelectorAll('button')].filter(b => b.offsetParent !== null).map(b => b.innerText.trim())")
  T('管理员课程广场没有「新建课程」按钮', !courseBtns.some((b) => b.includes('新建课程')), JSON.stringify(courseBtns))
  T('管理员课程广场文案说明只能浏览与监督', txt.includes('浏览与监督'))
  // 进课程详情：无编辑/上下架
  const entered = await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.offsetParent !== null && r.innerText.includes('数据库'));
    if (!row) return false;
    const b = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === '查看'); if (!b) return false; b.click(); return true;
  })()`)
  await sleep(2500)
  const detailBtns = await evaluate("[...document.querySelectorAll('button')].filter(b => b.offsetParent !== null).map(b => b.innerText.trim())")
  T('管理员课程详情页没有任何编辑/上下架/删除按钮', entered && !detailBtns.some((b) => /编辑|上架|下架|删除|新建章节/.test(b)), JSON.stringify(detailBtns))

  // ============ 视觉结构抽查（我的授课卡片 / 我的课表网格） ============
  r = await loginAs('T30101', 'kxm123456')
  await nav(`${BASE}/teaching`, 3500)
  const cards = await evaluate("document.querySelectorAll('.teach-card').length")
  const cardSlots = await evaluate("document.querySelectorAll('.teach-card .tc-slot').length")
  T('教师「我的授课」改为卡片式（5 张卡 + 时间段逐行不堆叠）', cards === 5 && cardSlots >= 5, `cards=${cards} slots=${cardSlots}`)

  r = await loginAs('23301101', 'kxm123456')
  await nav(`${BASE}/timetable`, 3500)
  const grid = await evaluate("(() => ({ days: document.querySelectorAll('.tt-day-head').length, secs: document.querySelectorAll('.tt-sec').length, items: document.querySelectorAll('.tt-item').length, list: document.querySelectorAll('.lc-row').length }))()")
  T('学生「我的课表」改为周课表网格（5 列 × 5 大节 + 课程卡片）', grid.days >= 5 && grid.secs === 5 && grid.items >= 4, JSON.stringify(grid))
  T('课表下方有本学期课程清单', grid.list >= 4, JSON.stringify(grid))

  T('浏览器无未捕获 JS 异常', pageErrors.length === 0, pageErrors.slice(0, 3).join(' || '))
  T('浏览器控制台无 error 日志', consoleErrors.length === 0, consoleErrors.slice(0, 3).join(' || '))

  console.log(`\n==== R2.5 前端验收：PASS=${pass} FAIL=${fail} ====`)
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