// R2 前端验收（真实 Chromium + CDP）：
// 登录页教师注册入口 / 菜单按角色收敛 / 学生「我的课表」/ 教师「我的授课」/ 管理员教务管理（导入+模板+结构化排课）/ 修改密码入口
// 用法：node --experimental-websocket docs/fe-R2-smoke.mjs
import { spawn } from 'node:child_process'
import { mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const PORT = 9228
const BASE = 'http://127.0.0.1:5173'
const profile = mkdtempSync(join(tmpdir(), 'kxm-cdp-r2-'))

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

const CLICK_BTN_JS = (text, inDialog) => `(() => {
  const scope = ${inDialog ? "[...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null) || document" : 'document'};
  const btn = [...scope.querySelectorAll('button')].find(b => b.innerText.trim() === ${JSON.stringify(text)} && b.offsetParent !== null);
  if (!btn) return false; btn.click(); return true;
})()`

const CLICK_TAB_JS = (text) => `(() => {
  const it = [...document.querySelectorAll('.el-tabs__item')].find(e => e.innerText.trim() === ${JSON.stringify(text)});
  if (!it) return false; it.click(); return true;
})()`

const MENU_JS = "[...document.querySelectorAll('.el-menu-item')].map(e => e.innerText.trim()).join('|')"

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

  await nav(`${BASE}/login`, 3000)

  // ============ 0. 登录页：无演示账号 + 教师注册入口/弹窗 ============
  let txt = await evaluate('document.body.innerText')
  T('登录页提示学生由管理员导入 + 初始密码', txt.includes('统一导入') && txt.includes('kxm123456'))
  T('登录页无演示账号按钮', !txt.includes('演示账号') && !txt.includes('admin123'))
  const opened = await evaluate(`(() => { const a = [...document.querySelectorAll('a')].find(e => e.innerText.includes('教师')); if (!a) return false; a.click(); return true })()`)
  await sleep(800)
  txt = await evaluate('document.body.innerText')
  T('点「教师没有账号？点此注册」弹出注册对话框', opened && txt.includes('教师注册') && txt.includes('工号（T 或 L 开头'))
  // 非法工号校验（纯数字）
  await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    const set = (ph, val) => { const el = [...d.querySelectorAll('input')].find(i => i.placeholder.includes(ph)); if (!el) return; Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set.call(el, val); el.dispatchEvent(new Event('input', { bubbles: true })); };
    set('T30101', '23301101'); set('真实姓名', '测试'); set('计算机学院', '计算机学院'); set('登录密码', 'abc123456');
  })()`)
  await sleep(300)
  await evaluate(CLICK_BTN_JS('注册', true))
  await sleep(800)
  txt = await evaluate('document.body.innerText')
  T('教师注册填纯数字工号被拦截（提示 T/L 开头）', txt.includes('T 或 L 开头'))
  await evaluate(CLICK_BTN_JS('取消', true))
  await sleep(500)

  // ============ 1. 学生：我的课表 ============
  let r = await loginAs('23301101', 'kxm123456')
  T('学生 23301101 用初始密码登录', r.code === 200, JSON.stringify(r.roles || r.msg))
  await nav(`${BASE}/timetable`, 3500)
  let path = await evaluate('location.pathname')
  txt = await evaluate('document.body.innerText')
  const stuMenu = await evaluate(MENU_JS)
  T('学生进入我的课表页', path === '/timetable' && txt.includes('我的课表'))
  T('学生菜单含「我的课表 / 班级 / 试卷与考试」', stuMenu.includes('我的课表') && stuMenu.includes('班级') && stuMenu.includes('试卷与考试'), stuMenu)
  T('学生菜单不含「教务管理 / 我的授课 / 题库管理 / 知识库任务」', !stuMenu.includes('教务管理') && !stuMenu.includes('我的授课') && !stuMenu.includes('题库管理') && !stuMenu.includes('知识库任务'), stuMenu)
  const rows = await evaluate("[...document.querySelectorAll('.tt-item')].map(r => r.innerText.replace(/\\s+/g,' '))")
  T('课表网格显示行政班排课（含 数据库/Java程序设计）', rows.length >= 4 && rows.some((x) => x.includes('数据库')) && rows.some((x) => x.includes('Java程序设计')), `items=${rows.length}`)
  T('课表有结构化时间段（星期列表头 + 节次行 + 教室）', await evaluate("document.querySelectorAll('.tt-day-head').length >= 5 && document.querySelectorAll('.tt-sec').length >= 5") && rows.some((x) => x.includes('教A')))
  const joinedRow = rows.find((x) => x.includes('数据结构')) || ''
  const dbRow = rows.find((x) => x.includes('数据库') && !x.includes('数据结构')) || ''
  T('已加入的教学班显示「已加入」', joinedRow.includes('已加入'), joinedRow.slice(0, 120))
  T('老师未开班的课显示「未开班」', dbRow.includes('未开班'), dbRow.slice(0, 120))

  // 学生课程广场：无「只看我创建的」
  await nav(`${BASE}/courses`, 3000)
  txt = await evaluate('document.body.innerText')
  T('学生课程广场不再出现「只看我创建的」', !txt.includes('只看我创建的'))
  // 修改密码入口
  await evaluate(`(() => { const t = document.querySelector('.el-dropdown .user'); if (!t) return false; t.dispatchEvent(new MouseEvent('mouseenter', { bubbles: true })); t.click(); return true })()`)
  await sleep(900)
  const pwdItem = await evaluate(`(() => { const it = [...document.querySelectorAll('.el-dropdown-menu__item')].find(e => e.innerText.includes('修改密码') && e.offsetParent !== null); if (!it) return false; it.click(); return true })()`)
  await sleep(900)
  txt = await evaluate('document.body.innerText')
  T('顶栏下拉「修改密码」可打开弹窗（原密码/新密码/确认）', pwdItem && txt.includes('修改密码') && txt.includes('原密码') && txt.includes('确认新密码'))
  await evaluate(CLICK_BTN_JS('取消', true))
  await sleep(400)

  // ============ 2. 教师：我的授课 ============
  r = await loginAs('T30101', 'kxm123456')
  T('教师 T30101 登录', r.code === 200, JSON.stringify(r.roles || r.msg))
  await nav(`${BASE}/teaching`, 3500)
  path = await evaluate('location.pathname')
  txt = await evaluate('document.body.innerText')
  const teaMenu = await evaluate(MENU_JS)
  T('教师进入我的授课页', path === '/teaching' && txt.includes('我的授课'))
  T('教师菜单含「我的授课 / 题库管理 / 知识库任务」', teaMenu.includes('我的授课') && teaMenu.includes('题库管理') && teaMenu.includes('知识库任务'), teaMenu)
  T('教师菜单不含「教务管理 / 我的课表」', !teaMenu.includes('教务管理') && !teaMenu.includes('我的课表'), teaMenu)
  const teaRows = await evaluate("[...document.querySelectorAll('.teach-card')].map(r => r.innerText.replace(/\\s+/g,' '))")
  T('教师只看到自己的 5 条授课（不出现王五的排课）', teaRows.length === 5, `cards=${teaRows.length}`)
  T('授课卡显示行政班 + 时间段', teaRows.some((x) => x.includes('23级软件工程1班')) && (await evaluate("document.querySelectorAll('.teach-card .tc-slot').length >= 5")))
  T('已开班的卡显示「已开班」+「邀请码 / 成员」', teaRows.some((x) => x.includes('已开班') && x.includes('邀请码 / 成员')))
  T('每张授课卡要么「已开班 + 邀请码/成员」要么有「开班」按钮（不出现无操作的空卡）', await evaluate(`(() => {
    const cards = [...document.querySelectorAll('.teach-card')].filter(c => c.offsetParent !== null);
    return cards.length > 0 && cards.every(c => {
      const t = c.innerText;
      const btns = [...c.querySelectorAll('button')].map(b => b.innerText.trim());
      const opened = t.includes('已开班') && btns.some(b => b.includes('邀请码'));
      const closable = t.includes('未开班') && btns.includes('开班');
      return opened || closable;
    });
  })()`), teaRows.map((x) => x.includes('已开班') ? '已开班' : '未开班').join(','))
  // 打开已开班（数据结构1班）的邀请码/成员抽屉
  await evaluate(`(() => {
    const row = [...document.querySelectorAll('.teach-card')].find(r => r.offsetParent !== null && r.innerText.includes('23级软件工程1班') && r.innerText.includes('邀请码 / 成员'));
    if (!row) return false;
    const b = [...row.querySelectorAll('button')].find(b => b.innerText.includes('邀请码')); if (!b) return false; b.click(); return true;
  })()`)
  await sleep(1800)
  const drawerTxt = await evaluate(`(() => { const d = [...document.querySelectorAll('.el-drawer')].find(d => d.offsetParent !== null); return d ? d.innerText.replace(/\\s+/g,' ') : '' })()`)
  T('抽屉显示邀请码 + 成员（含学号 23301101）', drawerTxt.includes('邀请码') && /[A-Z0-9]{8}/.test(drawerTxt) && drawerTxt.includes('23301101'), drawerTxt.slice(0, 240))
  await evaluate(`(() => { const d = [...document.querySelectorAll('.el-drawer')].find(d => d.offsetParent !== null); if (!d) return; const c = d.querySelector('.el-drawer__close-btn'); if (c) c.click() })()`)
  await sleep(500)

  // 教师课程广场：只看到自己的 3 门课
  await nav(`${BASE}/courses`, 3000)
  const courseTxt = await evaluate('document.body.innerText')
  const ownCount = ['Web前端开发', '数据结构', '数据库'].filter((n) => courseTxt.includes(n)).length
  T('教师课程广场只看到自己教的课（Web前端/数据结构/数据库）', ownCount === 3 && !courseTxt.includes('计算机网络') && !courseTxt.includes('操作系统') && !courseTxt.includes('Java程序设计'), `own=${ownCount}`)

  // ============ 3. 管理员：教务管理改版 ============
  r = await loginAs('admin', 'admin123')
  T('管理员登录', r.code === 200)
  await nav(`${BASE}/admin/edu`, 3500)
  const admMenu = await evaluate(MENU_JS)
  txt = await evaluate('document.body.innerText')
  T('管理员菜单含教务管理，不含我的课表/我的授课', admMenu.includes('教务管理') && !admMenu.includes('我的课表') && !admMenu.includes('我的授课'), admMenu)
  T('教务管理四个页签：行政班/学生/教师/排课', ['行政班', '学生', '教师', '排课'].every((t) => txt.includes(t)))
  T('行政班列表含 23级软件工程1班（30 人）', txt.includes('23级软件工程1班') && /23级软件工程3班/.test(await evaluate('document.body.innerText')))

  // 学生管理
  await evaluate(CLICK_TAB_JS('学生'))
  await sleep(1800)
  txt = await evaluate('document.body.innerText')
  T('学生管理有「下载模板」「导入学生 Excel」按钮', txt.includes('下载模板') && txt.includes('导入学生 Excel'))
  T('学生列表显示学号列 + 学生 23301101', txt.includes('学号') && txt.includes('23301101'))
  T('学生管理有重置密码/禁用操作', txt.includes('重置密码') && txt.includes('禁用'))
  // 学生搜索支持学号
  await evaluate(`(() => {
    const el = [...document.querySelectorAll('input')].find(i => i.placeholder && i.placeholder.includes('搜学号'));
    if (!el) return false;
    Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set.call(el, '23301330');
    el.dispatchEvent(new Event('input', { bubbles: true }));
    const b = [...document.querySelectorAll('button')].find(b => b.offsetParent !== null && b.innerText.trim() === '查询'); if (b) b.click(); return true;
  })()`)
  await sleep(1500)
  txt = await evaluate('document.body.innerText')
  T('学生列表可按学号搜索命中 23301330', txt.includes('23301330'))
  const searchRows = await evaluate("[...document.querySelectorAll('.el-table__row')].filter(r => r.offsetParent !== null).map(r => r.innerText.replace(/\\s+/g,' '))")
  T('学号搜索结果只有 1 行且为 23301330', searchRows.length === 1 && searchRows[0].includes('23301330'), JSON.stringify(searchRows))
  T('正常学生状态显示「正常」而非已禁用', searchRows.length === 1 && searchRows[0].includes('正常') && !searchRows[0].includes('已禁用'), searchRows[0] || '')
  // 重置密码（确认弹窗后取消，不改数据）
  await evaluate(`(() => { const row = [...document.querySelectorAll('.el-table__row')].find(r => r.offsetParent !== null && r.innerText.includes('23301330')); if (!row) return false; const b = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === '重置密码'); if (!b) return false; b.click(); return true })()`)
  await sleep(800)
  txt = await evaluate('document.body.innerText')
  T('点「重置密码」弹出确认框（说明重置为 kxm123456）', txt.includes('kxm123456') && txt.includes('重置密码'))
  await evaluate(`(() => { const btn = [...document.querySelectorAll('.el-message-box__btns button')].find(b => b.innerText.trim() === '取消'); if (btn) btn.click(); return true })()`)
  await sleep(600)

  // 教师管理
  await evaluate(CLICK_TAB_JS('教师'))
  await sleep(1500)
  txt = await evaluate('document.body.innerText')
  T('教师管理有模板下载 + 导入 Excel 按钮', txt.includes('下载模板') && txt.includes('导入教师 Excel'))
  T('教师列表显示工号/学院（T30101 李四 计算机学院）', txt.includes('T30101') && txt.includes('李四') && txt.includes('计算机学院'))

  // 排课管理
  await evaluate(CLICK_TAB_JS('排课'))
  await sleep(1500)
  txt = await evaluate('document.body.innerText')
  T('排课管理有模板下载 + 导入 Excel 按钮', txt.includes('下载模板') && txt.includes('导入排课 Excel'))
  const tRows = await evaluate("[...document.querySelectorAll('.el-table__row')].map(r => r.innerText.replace(/\\s+/g,' '))")
  T('排课列表显示多行排课（≥10 条）且时间段可读', tRows.length >= 10 && tRows.some((x) => x.includes('周一')) && tRows.some((x) => x.includes('教A301')), `rows=${tRows.length}`)
  // 新建排课弹窗：下拉 + 多时间段
  await evaluate(CLICK_BTN_JS('新建排课', false))
  await sleep(1500)
  const dlgInfo = await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    if (!d) return null;
    return { text: d.innerText.replace(/\\s+/g,' '), selects: d.querySelectorAll('.el-select').length, radius: d.querySelectorAll('.slot-row').length };
  })()`)
  T('新建排课弹窗：课程/教师/行政班/学期为下拉，含默认 1 个时间段行 + 添加时间段', !!dlgInfo && dlgInfo.text.includes('课程') && dlgInfo.text.includes('授课教师') && dlgInfo.text.includes('行政班') && dlgInfo.text.includes('学期') && dlgInfo.selects >= 6 && dlgInfo.radius >= 1 && dlgInfo.text.includes('添加时间段'), JSON.stringify(dlgInfo))
  await evaluate(CLICK_BTN_JS('+ 添加时间段', true))
  await sleep(400)
  const slotCount = await evaluate("[...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null).querySelectorAll('.slot-row').length")
  T('点「+ 添加时间段」可新增一行', slotCount === 2, `slotRows=${slotCount}`)
  await evaluate(CLICK_BTN_JS('取消', true))
  await sleep(500)

  // ============ 汇总 ============
  T('浏览器无未捕获 JS 异常', pageErrors.length === 0, pageErrors.slice(0, 3).join(' || '))
  T('浏览器控制台无 error 日志', consoleErrors.length === 0, consoleErrors.slice(0, 3).join(' || '))

  console.log(`\n==== R2 前端验收：PASS=${pass} FAIL=${fail} ====`)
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