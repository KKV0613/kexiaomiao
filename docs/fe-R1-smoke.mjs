// R1 前端验收（真实 Chromium + CDP）：管理员教务管理页（行政班 CRUD / 学生分班 / 排课管理）+ 菜单按角色收敛
// 用法：node --experimental-websocket docs/fe-R1-smoke.mjs
import { spawn } from 'node:child_process'
import { mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const PORT = 9227
const BASE = 'http://127.0.0.1:5173'
const GW = 'http://127.0.0.1:8899/api'
const profile = mkdtempSync(join(tmpdir(), 'kxm-cdp-r1-'))
const tag = Date.now() % 100000
const CONAME = `R1-前端验收行政班-${tag}`
const CNAME = `R1-前端验收课程-${tag}`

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

const FILL_JS = (ph, val) => `(() => {
  const scope = [...document.querySelectorAll('.el-dialog, .el-drawer')].find(d => d.offsetParent !== null) || document;
  const el = scope.querySelector('input[placeholder*="${ph}"], textarea[placeholder*="${ph}"]');
  if (!el) return 'no-input';
  const proto = el.tagName === 'TEXTAREA' ? window.HTMLTextAreaElement.prototype : window.HTMLInputElement.prototype;
  Object.getOwnPropertyDescriptor(proto, 'value').set.call(el, ${JSON.stringify(val)});
  el.dispatchEvent(new Event('input', { bubbles: true }));
  return 'ok';
})()`

const FILL_BY_LABEL_JS = (label, val) => `(() => {
  const scope = [...document.querySelectorAll('.el-dialog, .el-drawer')].find(d => d.offsetParent !== null) || document;
  const item = [...scope.querySelectorAll('.el-form-item')].find(fi => {
    const lb = fi.querySelector('.el-form-item__label');
    return lb && lb.innerText.replace(/[\\s*:：]/g, '') === ${JSON.stringify(label)};
  });
  if (!item) return 'no-item';
  const el = item.querySelector('input, textarea');
  if (!el) return 'no-input';
  const proto = el.tagName === 'TEXTAREA' ? window.HTMLTextAreaElement.prototype : window.HTMLInputElement.prototype;
  Object.getOwnPropertyDescriptor(proto, 'value').set.call(el, ${JSON.stringify(val)});
  el.dispatchEvent(new Event('input', { bubbles: true }));
  return 'ok';
})()`
const CLICK_BTN_JS = (text, inDialog) => `(() => {
  const scope = ${inDialog ? "[...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null) || document" : 'document'};
  const btn = [...scope.querySelectorAll('button')].find(b => b.innerText.trim() === ${JSON.stringify(text)} && b.offsetParent !== null);
  if (!btn) return false; btn.click(); return true;
})()`

const CONFIRM_JS = `(() => {
  const btn = [...document.querySelectorAll('.el-message-box__btns button')].find(b => b.innerText.includes('确定') || b.innerText.includes('OK'));
  if (!btn) return false; btn.click(); return true;
})()`

const CLICK_TAB_JS = (text) => `(() => {
  const it = [...document.querySelectorAll('.el-tabs__item')].find(e => e.innerText.trim() === ${JSON.stringify(text)});
  if (!it) return false; it.click(); return true;
})()`

// ---- 接口辅助 ----
async function apiLogin(username, password) {
  const j = await (await fetch(`${GW}/auth/login`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ username, password })
  })).json()
  return j?.data?.token || ''
}
async function api(token, method, path, body) {
  const headers = { Authorization: `Bearer ${token}` }
  if (body !== undefined) headers['Content-Type'] = 'application/json'
  const r = await fetch(`${GW}${path}`, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) })
  const t = await r.text()
  try { return JSON.parse(t) } catch { return { raw: t } }
}

let aTok = ''
let cid = 0
const createdCohorts = []

async function cleanup() {
  try {
    if (!aTok) aTok = await apiLogin('admin', 'admin123')
    // 解绑测试学生
    await api(aTok, 'PUT', '/system/cohort/assign', { userId: 5, cohortId: null })
    // 删测试排课 & 课程
    const tp = await api(aTok, 'GET', `/course/teaching/page?pageNum=1&pageSize=100&keyword=${encodeURIComponent('R1-前端验收')}`)
    for (const t of tp?.data?.list || []) await api(aTok, 'DELETE', `/course/teaching/${t.id}`)
    if (cid) await api(aTok, 'DELETE', `/course/${cid}`)
    // 删测试行政班
    const cp = await api(aTok, 'GET', `/system/cohort/page?pageNum=1&pageSize=100&keyword=${encodeURIComponent('R1-前端验收')}`)
    for (const c of cp?.data?.list || []) await api(aTok, 'DELETE', `/system/cohort/${c.id}`)
  } catch { /* 忽略清理失败 */ }
}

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

  // ============ 0. 登录页：去测试感（无预填、无演示账号按钮、正式占位文案） ============
  const loginInfo = await evaluate(`(() => {
    const inputs = [...document.querySelectorAll('input')].filter(i => i.offsetParent !== null);
    return { values: inputs.map(i => i.value), placeholders: inputs.map(i => i.placeholder), text: document.body.innerText };
  })()`)
  T('登录页不再预填账号密码', loginInfo.values.length >= 2 && loginInfo.values.every(v => !v), JSON.stringify(loginInfo.values))
  T('登录页占位文案为「学号 / 工号」「请输入密码」', loginInfo.placeholders.includes('学号 / 工号') && loginInfo.placeholders.includes('请输入密码'), JSON.stringify(loginInfo.placeholders))
  T('登录页无「演示账号」按钮与测试账号提示', !loginInfo.text.includes('演示账号') && !loginInfo.text.includes('admin123') && !loginInfo.text.includes('teacher123'), loginInfo.text.replace(/\s+/g, ' ').slice(0, 100))

  // 前置：教师建一门课程（排课用）；管理员登录拿 token
  const tTok = await apiLogin('teacher', 'teacher123')
  aTok = await apiLogin('admin', 'admin123')
  const cr = await api(tTok, 'POST', '/course', { courseName: CNAME, cateName: '计算机', level: 2, courseDescription: 'R1 前端验收' })
  cid = cr?.data || 0
  T('前置：teacher 建课 + admin 登录', cid > 0 && !!aTok, `cid=${cid}`)

  // ============ 1. 管理员：菜单出现「教务管理」，进入 /admin/edu ============
  let r = await loginAs('admin', 'admin123')
  T('管理员登录', r.code === 200, JSON.stringify(r.roles || r.msg))
  await nav(`${BASE}/admin/edu`, 3500)
  let path = await evaluate('location.pathname')
  let txt = await evaluate('document.body.innerText')
  T('管理员进入 /admin/edu（标题+三个页签）', path === '/admin/edu' && txt.includes('教务管理') && txt.includes('行政班管理') && txt.includes('学生分班') && txt.includes('排课管理'), `path=${path}`)
  const menuTxt = await evaluate("[...document.querySelectorAll('.el-menu-item')].map(e => e.innerText.trim()).join('|')")
  T('管理员侧边栏有「教务管理」', menuTxt.includes('教务管理'), menuTxt)
  T('管理员顶栏不显示学籍标签', await evaluate("!document.querySelector('.header .identity')"))

  // ============ 2. 行政班：新建（校验空白）→ 列表出现 → 编辑 ============
  await evaluate(CLICK_BTN_JS('新建行政班', false))
  await sleep(700)
  T('弹出「新建行政班」对话框', await evaluate("!![...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null && d.innerText.includes('新建行政班'))"))
  // 空名校验
  await evaluate(CLICK_BTN_JS('保存', true))
  await sleep(700)
  txt = await evaluate('document.body.innerText')
  T('空班名点保存 → 提示「请填写行政班名称」且对话框还在', txt.includes('请填写行政班名称') && await evaluate("!![...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null)"))
  // 正常填写
  let f1 = await evaluate(FILL_BY_LABEL_JS('名称', CONAME))
  let f2 = await evaluate(FILL_BY_LABEL_JS('年级', '23级'))
  let f3 = await evaluate(FILL_BY_LABEL_JS('专业', '软件技术'))
  let f4 = await evaluate(FILL_BY_LABEL_JS('学院', '计算机学院'))
  T('按字段标签填写 名称/年级/专业/学院', f1 === 'ok' && f2 === 'ok' && f3 === 'ok' && f4 === 'ok', [f1, f2, f3, f4].join(','))
  await evaluate(CLICK_BTN_JS('保存', true))
  await sleep(1800)
  let row = await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CONAME)}));
    return row ? row.innerText.replace(/\\s+/g, ' ') : '';
  })()`)
  T('新建成功：列表出现该行政班（含 23级/软件技术/计算机学院/人数 0）', row.includes('23级') && row.includes('软件技术') && row.includes('计算机学院') && /0/.test(row), row)

  // 同名校验
  await evaluate(CLICK_BTN_JS('新建行政班', false))
  await sleep(600)
  await evaluate(FILL_BY_LABEL_JS('名称', CONAME))
  await evaluate(CLICK_BTN_JS('保存', true))
  await sleep(1500)
  txt = await evaluate('document.body.innerText')
  T('重名新建 → 提示「行政班名称已存在」', txt.includes('行政班名称已存在'))
  // 关掉对话框
  await evaluate("(() => { const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null); if (!d) return false; const b = [...d.querySelectorAll('button')].find(b => b.innerText.trim() === '取消'); if (b) b.click(); return true })()")
  await sleep(600)

  // 编辑：改名 + 年级
  await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CONAME)}));
    if (!row) return false;
    const b = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === '编辑');
    if (!b) return false; b.click(); return true;
  })()`)
  await sleep(700)
  T('点击「编辑」弹出「编辑行政班」对话框', await evaluate("!![...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null && d.innerText.includes('编辑行政班'))"))
  await evaluate(FILL_BY_LABEL_JS('年级', '24级'))
  await evaluate(FILL_BY_LABEL_JS('名称', CONAME + '改'))
  await evaluate(CLICK_BTN_JS('保存', true))
  await sleep(1800)
  row = await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CONAME + '改')}));
    return row ? row.innerText.replace(/\\s+/g, ' ') : '';
  })()`)
  T('编辑成功：列表显示新名称与 24级', row.includes('24级') && row.includes(CONAME + '改'), row)

  // 取行政班 id（供排课用）
  const cp = await api(aTok, 'GET', `/system/cohort/page?pageNum=1&pageSize=100&keyword=${encodeURIComponent('R1-前端验收')}`)
  const cohortId = cp?.data?.list?.[0]?.id || 0
  T('接口核对行政班已落库', cohortId > 0, `cohortId=${cohortId}`)

  // ============ 3. 学生分班：学生列表 → 下拉选行政班 ============
  await evaluate(CLICK_TAB_JS('学生分班'))
  await sleep(1500)
  txt = await evaluate('document.body.innerText')
  T('切到学生分班：列表出现李同学且带行政班下拉', txt.includes('李同学') && await evaluate(`(() => { const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes('李同学')); return !!row && !!row.querySelector('.el-select') })()`))
  // 打开该行下拉，选测试行政班
  await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes('李同学'));
    if (!row) return false;
    const w = row.querySelector('.el-select .el-select__wrapper, .el-select .el-input__wrapper'); if (w) w.click(); return !!w;
  })()`)
  await sleep(700)
  const picked = await evaluate(`(() => {
    const it = [...document.querySelectorAll('.el-select-dropdown__item')].find(e => e.offsetParent !== null && e.innerText.includes(${JSON.stringify(CONAME + '改')}));
    if (!it) return false; it.click(); return true;
  })()`)
  await sleep(1800)
  T('下拉可选中测试行政班', picked)
  const sp = await api(aTok, 'GET', `/system/cohort/student/page?pageNum=1&pageSize=100&keyword=${encodeURIComponent('李')}`)
  const stu = (sp?.data?.list || []).find((s) => s.name === '李同学')
  T('接口核对：李同学 cohortId 已更新为测试行政班', stu && Number(stu.cohortId) === Number(cohortId), JSON.stringify(stu || {}))
  // 行政班 tab 人数变 1
  await evaluate(CLICK_TAB_JS('行政班管理'))
  await sleep(1200)
  row = await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CONAME + '改')}));
    return row ? row.innerText.replace(/\\s+/g, ' ') : '';
  })()`)
  T('行政班列表学生人数变为 1', /\b1\b/.test(row), row)

  // ============ 4. 排课管理：前置接口排一条课 → 列表 → 编辑 → 校验删除 ============
  const mk = await api(aTok, 'POST', '/course/teaching', { courseId: cid, teacherId: 4, cohortId, term: '2026-2027-1', scheduleDesc: '周一 1-2 节 · 教A301' })
  T('前置：接口排一条课', mk?.code === 200, `code=${mk?.code} msg=${mk?.msg || ''}`)
  await evaluate(CLICK_TAB_JS('排课管理'))
  await sleep(1500)
  txt = await evaluate('document.body.innerText')
  row = await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CNAME)}));
    return row ? row.innerText.replace(/\\s+/g, ' ') : '';
  })()`)
  T('排课列表出现：课程名 / 张老师 / 行政班 / 学期 / 时间地点 / 未开班', row.includes(CNAME) && row.includes('张老师') && row.includes(CONAME + '改') && row.includes('2026-2027-1') && row.includes('周一 1-2 节') && row.includes('未开班'), row)

  // 新建排课对话框（只查打开与字段，不真提交）
  await evaluate(CLICK_BTN_JS('新建排课', false))
  await sleep(1000)
  const dlgInfo = await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null && d.innerText.includes('新建排课'));
    if (!d) return null;
    return { selects: d.querySelectorAll('.el-select').length, text: d.innerText.replace(/\\s+/g, ' ').slice(0, 120) };
  })()`)
  T('「新建排课」对话框有 3 个下拉（课程/教师/行政班）+ 学期 + 时间地点', !!dlgInfo && dlgInfo.selects === 3 && dlgInfo.text.includes('学期') && dlgInfo.text.includes('上课时间地点'), JSON.stringify(dlgInfo || {}))
  // 空学期点保存 → 校验提示
  await evaluate(CLICK_BTN_JS('保存', true))
  await sleep(600)
  txt = await evaluate('document.body.innerText')
  T('空学期点保存 → 提示「请填写学期」', txt.includes('请填写学期'))
  await evaluate("(() => { const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null); if (!d) return false; const b = [...d.querySelectorAll('button')].find(b => b.innerText.trim() === '取消'); if (b) b.click(); return true })()")
  await sleep(600)

  // 编辑排课：改时间地点
  await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CNAME)}));
    if (!row) return false;
    const b = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === '编辑');
    if (!b) return false; b.click(); return true;
  })()`)
  await sleep(700)
  T('点击「编辑」弹出「编辑排课」（不出现课程/教师/行政班下拉）', await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null && d.innerText.includes('编辑排课'));
    return !!d && d.querySelectorAll('.el-select').length === 0 && d.innerText.includes('学期');
  })()`))
  await evaluate(FILL_BY_LABEL_JS('上课时间地点', '周三 5-6 节 · 教C303'))
  await evaluate(CLICK_BTN_JS('保存', true))
  await sleep(1800)
  row = await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CNAME)}));
    return row ? row.innerText.replace(/\\s+/g, ' ') : '';
  })()`)
  T('编辑排课成功：列表时间地点更新为「周三 5-6 节 · 教C303」', row.includes('周三 5-6 节 · 教C303'), row)

  // ============ 5. 教师：看不到管理菜单，直达 /admin/edu → /403；「我的授课」能看到这条排课 ============
  r = await loginAs('teacher', 'teacher123')
  await nav(`${BASE}/dashboard`, 3000)
  const tMenu = await evaluate("[...document.querySelectorAll('.el-menu-item')].map(e => e.innerText.trim()).join('|')")
  T('教师侧边栏没有「教务管理」', !tMenu.includes('教务管理'), tMenu)
  T('教师顶栏不显示学籍标签', await evaluate("!document.querySelector('.header .identity')"))
  await nav(`${BASE}/admin/edu`, 2500)
  T('教师直达 /admin/edu 被拦到 /403', (await evaluate('location.pathname')) === '/403', await evaluate('location.pathname'))
  const mine = await evaluate(`(async () => { const r = await fetch('/api/course/teaching/mine', { headers: { Authorization: 'Bearer ' + localStorage.getItem('kxm_token') } }); const j = await r.json(); return (j.data || []).some(t => t.courseName === ${JSON.stringify(CNAME)}) })()`)
  T('教师接口「我的授课」含该排课', mine === true)

  // ============ 6. 学生：看不到管理菜单；直达 /admin/edu → /403；课表只含本班排课 ============
  r = await loginAs('student', 'student123')
  await nav(`${BASE}/dashboard`, 3000)
  const sIdentity = await evaluate("(() => { const e = document.querySelector('.header .identity'); return e ? e.innerText.trim() : '' })()")
  T('学生顶栏显示「行政班 · 专业」', sIdentity === CONAME + '改 · 软件技术', sIdentity)
  const dashTxt = await evaluate('document.body.innerText')
  T('学生工作台「我的学籍」显示姓名/行政班/年级/专业/学院', dashTxt.includes('我的学籍') && dashTxt.includes('李同学') && dashTxt.includes(CONAME + '改') && dashTxt.includes('24级') && dashTxt.includes('软件技术') && dashTxt.includes('计算机学院'), dashTxt.replace(/\n/g, ' ').slice(0, 160))
  const sMenu = await evaluate("[...document.querySelectorAll('.el-menu-item')].map(e => e.innerText.trim()).join('|')")
  T('学生侧边栏没有「教务管理」', !sMenu.includes('教务管理'), sMenu)
  await nav(`${BASE}/admin/edu`, 2500)
  T('学生直达 /admin/edu 被拦到 /403', (await evaluate('location.pathname')) === '/403', await evaluate('location.pathname'))
  const tt = await evaluate(`(async () => { const r = await fetch('/api/course/teaching/timetable', { headers: { Authorization: 'Bearer ' + localStorage.getItem('kxm_token') } }); const j = await r.json(); return j.data || [] })()`)
  const trow = (tt || []).find((x) => x.courseName === CNAME)
  T('学生接口课表含本班排课（张老师 / 时间已更新 / 未开班 / joined=false）', !!trow && trow.teacherName === '张老师' && trow.scheduleDesc === '周三 5-6 节 · 教C303' && trow.status === 0 && trow.joined === false, JSON.stringify(trow || {}))

  // ============ 7. 管理员删除排课（带班学生不能删班） ============
  r = await loginAs('admin', 'admin123')
  await nav(`${BASE}/admin/edu`, 3000)
  await evaluate(CLICK_TAB_JS('行政班管理'))
  await sleep(1200)
  await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CONAME + '改')}));
    if (!row) return false;
    const b = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === '删除');
    if (!b) return false; b.click(); return true;
  })()`)
  await sleep(600)
  await evaluate(CONFIRM_JS)
  await sleep(1300)
  txt = await evaluate('document.body.innerText')
  T('删除还有学生的行政班 → 提示「该行政班下还有学生，不能删除」', txt.includes('该行政班下还有学生，不能删除'))

  await evaluate(CLICK_TAB_JS('排课管理'))
  await sleep(1500)
  await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CNAME)}));
    if (!row) return false;
    const b = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === '删除');
    if (!b) return false; b.click(); return true;
  })()`)
  await sleep(600)
  await evaluate(CONFIRM_JS)
  await sleep(1700)
  const stillThere = await evaluate(`[...document.querySelectorAll('.el-table__row')].some(r => r.innerText.includes(${JSON.stringify(CNAME)}))`)
  T('删除排课成功：列表不再出现该课程', stillThere === false)

  // ============ 8. 全程无 JS 报错 ============
  const errs = consoleErrors.filter((e) => !e.includes('Failed to load resource'))
  T('页面全程无 JS 报错', errs.length + pageErrors.length === 0, pageErrors.concat(errs).slice(-3).join(' | '))
}

try {
  await main()
} catch (e) {
  T('脚本执行', false, e.message)
} finally {
  try { await cleanup() } catch {}
  console.log(`\nRESULT: ${pass} passed, ${fail} failed`)
  try { ws?.close() } catch {}
  chrome.kill()
  process.exit(fail ? 1 : 0)
}