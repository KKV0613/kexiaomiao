// A2 前端验收（真实 Chromium + CDP）：F8 班级 / 邀请码 / 按班发布 / 站内消息
//   教师建班出码 → 学生凭码入班 → 教师成员列表可见 → 教师按班发布试卷（勾选班级、通知学生）
//   → 学生收到站内消息并标已读 → 学生试卷列表可见并能看到「开始答题」
// 用法：node --experimental-websocket docs/fe-A2-smoke.mjs
import { spawn } from 'node:child_process'
import { mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const PORT = 9226
const BASE = 'http://127.0.0.1:5173'
const GW = 'http://127.0.0.1:8899/api'
const profile = mkdtempSync(join(tmpdir(), 'kxm-cdp-a2-'))
const tag = Date.now() % 100000
const CNAME = `A2-前端验收课程-${tag}`
const CLSNAME = `A2-前端验收班级-${tag}`
const PNAME = `A2-前端验收试卷-${tag}`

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

const CLICK_BTN_JS = (text, inDialog) => `(() => {
  const scope = ${inDialog ? "[...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null) || document" : 'document'};
  const btn = [...scope.querySelectorAll('button')].find(b => b.innerText.trim() === ${JSON.stringify(text)} && b.offsetParent !== null);
  if (!btn) return false; btn.click(); return true;
})()`

const CONFIRM_JS = `(() => {
  const btn = [...document.querySelectorAll('.el-message-box__btns button')].find(b => b.innerText.includes('确定') || b.innerText.includes('OK'));
  if (!btn) return false; btn.click(); return true;
})()`

// ---- 接口辅助（造前置数据 / 清理） ----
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

let tTok = ''
let cid = 0
let paperId = 0

async function cleanup() {
  try {
    if (!tTok) tTok = await apiLogin('teacher', 'teacher123')
    if (cid) {
      const cs = await api(tTok, 'GET', `/course/${cid}/classes`)
      for (const c of cs?.data || []) {
        await api(tTok, 'DELETE', `/course/${cid}/classes/${c.id}`)
      }
    }
    if (paperId) await api(tTok, 'DELETE', `/exam/paper/${paperId}`)
    if (cid) await api(tTok, 'DELETE', `/course/${cid}`)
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

  // 前置：用接口建一门已上架课程（前端验收只关注班级/发布/消息链路）
  tTok = await apiLogin('teacher', 'teacher123')
  T('教师接口登录', !!tTok)
  const cr = await api(tTok, 'POST', '/course', { courseName: CNAME, cateName: '计算机', level: 2, courseDescription: 'A2 前端验收' })
  cid = cr?.data || 0
  const pub = await api(tTok, 'POST', `/course/${cid}/publish`)
  T('前置：教师建课并上架', cid > 0 && pub?.code === 200, `cid=${cid} pub=${pub?.code}`)

  // 先打开站点同源页面，后续页面内 fetch('/api/...') 才有 origin
  await nav(`${BASE}/login`, 3000)

  // ============ 1. 教师：班级页 → 新建班级 → 出 8 位邀请码 ============
  let r = await loginAs('teacher', 'teacher123')
  T('教师登录', r.code === 200, JSON.stringify(r.roles || r.msg))
  await nav(`${BASE}/classes`, 3500)
  let path = await evaluate('location.pathname')
  let txt = await evaluate('document.body.innerText')
  T('教师进入 /classes 班级页（未被踢走、标题正确）', path === '/classes' && txt.includes('班级') && txt.includes('新建班级'), `path=${path}`)
  T('侧边栏出现「班级」「消息」入口', await evaluate("[...document.querySelectorAll('.el-menu-item')].some(e => e.innerText.includes('班级')) && [...document.querySelectorAll('.el-menu-item')].some(e => e.innerText.includes('消息'))"))

  // 选择刚创建的新课程（教师 mine 列表按创建时间倒序，新课程排在第一位；显式点选项避免依赖顺序）
  await evaluate(`(() => { const s = [...document.querySelectorAll('.el-select')].find(e => e.offsetParent !== null); if (s) s.querySelector('.el-select__wrapper, .el-input__wrapper, .el-select__selection')?.click(); return !!s })()`)
  await sleep(600)
  const pickedCourse = await evaluate(`(() => {
    const it = [...document.querySelectorAll('.el-select-dropdown__item')].find(e => e.innerText.includes(${JSON.stringify(CNAME)}));
    if (!it) return false; it.click(); return true;
  })()`)
  await sleep(1200)
  T('课程下拉里能选中新建课程', pickedCourse)

  await evaluate(CLICK_BTN_JS('新建班级', false))
  await sleep(700)
  T('点击「新建班级」弹出建班对话框', await evaluate("!![...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null && d.innerText.includes('新建班级'))"))
  const fill = await evaluate(FILL_JS('例如：软件工程', CLSNAME))
  T('填写班级名称', fill === 'ok', fill)
  await evaluate(CLICK_BTN_JS('创建并生成邀请码', true))
  await sleep(2000)
  txt = await evaluate('document.body.innerText')
  const rowInfo = await evaluate(`(() => {
    const rows = [...document.querySelectorAll('.el-table__row')];
    const row = rows.find(r => r.innerText.includes(${JSON.stringify(CLSNAME)}));
    if (!row) return null;
    const codeEl = row.querySelector('.code');
    return { code: codeEl ? codeEl.innerText.trim() : '', text: row.innerText.replace(/\\s+/g, ' ') };
  })()`)
  const inviteCode = rowInfo?.code || ''
  T('新建班级出现在列表并显示 8 位邀请码', !!rowInfo && /^[A-Z2-9]{8}$/.test(inviteCode), JSON.stringify(rowInfo || {}))
  T('列表显示班级人数 0', !!rowInfo && /人数|0/.test(rowInfo.text), rowInfo?.text || '')

  // ============ 2. 学生：凭邀请码入班 → 我的班级 ============
  r = await loginAs('student', 'student123')
  T('学生登录', r.code === 200, JSON.stringify(r.roles || r.msg))
  await nav(`${BASE}/classes`, 3500)
  txt = await evaluate('document.body.innerText')
  T('学生班级页显示「加入班级」入口（无新建班级）', txt.includes('加入班级') && !(await evaluate("[...document.querySelectorAll('button')].some(b => b.innerText.trim() === '新建班级')")), txt.slice(0, 80).replace(/\n/g, ' '))
  // 错误邀请码：友好提示且班级不变
  await evaluate(FILL_JS('请输入 8 位邀请码', 'ZZZZZZZZ'))
  await evaluate(CLICK_BTN_JS('加入班级', false))
  await sleep(1500)
  txt = await evaluate('document.body.innerText')
  T('错误邀请码提示「邀请码无效」且不入班', txt.includes('邀请码无效') && !txt.includes(CLSNAME), txt.slice(0, 140).replace(/\n/g, ' '))
  await evaluate(FILL_JS('请输入 8 位邀请码', inviteCode.toLowerCase()))
  await evaluate(CLICK_BTN_JS('加入班级', false))
  await sleep(2000)
  txt = await evaluate('document.body.innerText')
  T('学生用小写邀请码入班成功（列表出现班级与课程名）', txt.includes(CLSNAME) && txt.includes(CNAME), txt.slice(0, 140).replace(/\n/g, ' '))

  // ============ 3. 教师：成员数 1 → 成员抽屉看到学生 ============
  await loginAs('teacher', 'teacher123')
  await nav(`${BASE}/classes`, 3500)
  await evaluate(`(() => { const s = [...document.querySelectorAll('.el-select')].find(e => e.offsetParent !== null); if (s) s.querySelector('.el-select__wrapper, .el-input__wrapper, .el-select__selection')?.click(); return !!s })()`)
  await sleep(600)
  await evaluate(`(() => {
    const it = [...document.querySelectorAll('.el-select-dropdown__item')].find(e => e.innerText.includes(${JSON.stringify(CNAME)}));
    if (it) it.click(); return !!it;
  })()`)
  await sleep(1500)
  const cnt1 = await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CLSNAME)}));
    return row ? row.innerText.replace(/\\s+/g, ' ') : '';
  })()`)
  T('教师端该班人数变为 1', /\b1\b/.test(cnt1), cnt1)
  await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(CLSNAME)}));
    const b = row && [...row.querySelectorAll('button')].find(x => x.innerText.trim() === '成员');
    if (!b) return false; b.click(); return true;
  })()`)
  await sleep(1800)
  const drawerTxt = await evaluate("(() => { const d = [...document.querySelectorAll('.el-drawer')].find(x => x.offsetParent !== null); return d ? d.innerText.replace(/\\s+/g, ' ') : '' })()")
  T('成员抽屉显示学生（姓名或用户 ID）', drawerTxt.includes('学生') || drawerTxt.includes('用户 #') || drawerTxt.includes('用户'), drawerTxt.slice(0, 120))
  await evaluate("(() => { const c = document.querySelector('.el-drawer__close-btn'); if (c) c.click(); return true })()")
  await sleep(500)

  // ============ 4. 教师：按班发布试卷（勾选班级 → 通知学生） ============
  const pr = await api(tTok, 'POST', '/exam/paper', { examinationName: PNAME, durationMinute: 30, randomCount: 2, status: 0, courseId: cid })
  paperId = pr?.data || 0
  T('前置：教师新建草稿卷（关联课程）', paperId > 0, `paperId=${paperId} code=${pr?.code}`)
  await nav(`${BASE}/papers`, 3500)
  txt = await evaluate('document.body.innerText')
  T('教师试卷列表出现该草稿卷', txt.includes(PNAME), txt.slice(0, 100).replace(/\n/g, ' '))
  const opened = await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(PNAME)}));
    const b = row && [...row.querySelectorAll('button')].find(x => x.innerText.trim() === '按班发布');
    if (!b) return false; b.click(); return true;
  })()`)
  await sleep(1600)
  T('点击「按班发布」弹出班级勾选对话框', opened && await evaluate("!![...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null && d.innerText.includes('按班发布'))"))
  const checked = await evaluate(`(() => {
    const dlg = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    const lab = dlg && [...dlg.querySelectorAll('.el-checkbox')].find(c => c.innerText.includes(${JSON.stringify(CLSNAME)}));
    if (!lab) return false; lab.click(); return true;
  })()`)
  await sleep(400)
  T('按班发布对话框列出本课程班级并可勾选', checked)
  await evaluate(CLICK_BTN_JS('发布并通知学生', true))
  await sleep(2200)
  txt = await evaluate('document.body.innerText')
  T('发布成功提示「已发布到 1 个班级，本次通知 1 名学生」', txt.includes('本次通知 1 名学生'), txt.slice(0, 160).replace(/\n/g, ' '))
  const rowStatus = await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(PNAME)}));
    return row ? row.innerText.replace(/\\s+/g, ' ') : '';
  })()`)
  T('发布后试卷状态变为「已发布」', rowStatus.includes('已发布'), rowStatus)

  // ============ 5. 学生：消息中心收到通知 → 标已读 → 未读清零 ============
  await loginAs('student', 'student123')
  await nav(`${BASE}/messages`, 3500)
  txt = await evaluate('document.body.innerText')
  T('学生消息页收到该试卷通知（标题含试卷名、内容含班级名）', txt.includes(PNAME) && txt.includes(CLSNAME), txt.slice(0, 160).replace(/\n/g, ' '))
  const menuTxt = await evaluate("[...document.querySelectorAll('.el-menu-item')].map(e => e.innerText.trim()).join('|')")
  T('侧边栏「消息」带未读数（1）', /消息（\d+）/.test(menuTxt), menuTxt)
  await evaluate(CLICK_BTN_JS('标为已读', false))
  await sleep(1600)
  txt = await evaluate('document.body.innerText')
  const unreadAfter = await evaluate("(() => { const m = [...document.querySelectorAll('.el-menu-item')].find(e => e.innerText.includes('消息')); return m ? m.innerText.trim() : '' })()")
  T('标为已读后该消息显示「已读」且未读数消失', txt.includes('已读') && !/消息（\d+）/.test(unreadAfter), unreadAfter)
  // 只看未读开关
  await evaluate("(() => { const s = document.querySelector('.el-switch'); if (!s) return false; s.click(); return true })()")
  await sleep(1200)
  txt = await evaluate('document.body.innerText')
  T('打开「只看未读」后已读消息不再出现', !txt.includes(PNAME), txt.slice(0, 100).replace(/\n/g, ' '))

  // ============ 6. 学生：试卷列表可见按班发布的卷 ============
  await nav(`${BASE}/papers`, 3500)
  txt = await evaluate('document.body.innerText')
  const takeBtn = await evaluate(`(() => {
    const row = [...document.querySelectorAll('.el-table__row')].find(r => r.innerText.includes(${JSON.stringify(PNAME)}));
    return row ? [...row.querySelectorAll('button')].some(b => b.innerText.trim() === '开始答题') : false;
  })()`)
  T('学生试卷列表出现该卷且有「开始答题」按钮', txt.includes(PNAME) && takeBtn, txt.slice(0, 120).replace(/\n/g, ' '))

  // ============ 7. 全程无 JS 报错 ============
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