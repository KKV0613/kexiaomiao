// A1 前端验收（真实 Chromium + CDP）：F8 课程建设
//   未登录访客只能看课程广场与已上架课程 → 教师新建课程（默认未上架）→ 新增 2 章 → 上架 → 学生可见
//   → 下架后学生看不到 → 教师看不到他人课程的编辑/上架/章节入口
// 用法：node --experimental-websocket docs/fe-A1-smoke.mjs
import { spawn } from 'node:child_process'
import { mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const PORT = 9225
const BASE = 'http://127.0.0.1:5173'
const GW = 'http://127.0.0.1:8899/api'
const profile = mkdtempSync(join(tmpdir(), 'kxm-cdp-a1-'))
const CNAME = `A1-前端验收课程-${Date.now() % 100000}`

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

async function logout() {
  return await evaluate(`(() => { localStorage.removeItem('kxm_token'); localStorage.removeItem('kxm_roles'); return true })()`)
}

// 在可见的弹窗里填输入框（按 placeholder 找）
const FILL_JS = (ph, val) => `(() => {
  const dlg = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
  if (!dlg) return 'no-dialog';
  const el = dlg.querySelector('input[placeholder*="${ph}"], textarea[placeholder*="${ph}"]');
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

// 清理本脚本创建的课程（走接口软删，避免残留）
async function cleanupCourse() {
  try {
    const lr = await fetch(`${GW}/auth/login`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'teacher', password: 'teacher123' })
    }).then((r) => r.json())
    const tk = lr?.data?.token
    if (!tk) return
    const pr = await fetch(`${GW}/course/page?pageNum=1&pageSize=50&mine=true&courseName=${encodeURIComponent(CNAME)}`, {
      headers: { Authorization: `Bearer ${tk}` }
    }).then((r) => r.json())
    for (const c of pr?.data?.list || []) {
      await fetch(`${GW}/course/${c.id}`, { method: 'DELETE', headers: { Authorization: `Bearer ${tk}` } })
    }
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

  // ============ 1. 未登录访客：公开浏览课程广场与课程详情 ============
  await nav(`${BASE}/courses`, 3500)
  let path = await evaluate('location.pathname')
  let txt = await evaluate('document.body.innerText')
  T('未登录访问 /courses 不被踢到登录页', path === '/courses', `path=${path}`)
  T('未登录可浏览课程广场（看到示例课程）', txt.includes('课程广场') && txt.includes('示例课程'), txt.slice(0, 80).replace(/\n/g, ' '))
  let cnt = await evaluate("[...document.querySelectorAll('button')].filter(b => b.innerText.trim() === '新建课程').length")
  T('未登录看不到「新建课程」按钮', cnt === 0, `btns=${cnt}`)
  const guestMenu = await evaluate("[...document.querySelectorAll('.el-menu-item')].map(e => e.innerText.trim())")
  T('未登录侧边栏只有课程广场（看不到题库/试卷等）', guestMenu.length === 1 && guestMenu[0].includes('课程广场'), guestMenu.join('|'))
  const guestLoginBtn = await evaluate("!![...document.querySelectorAll('button')].find(b => b.innerText.trim() === '登录')")
  T('未登录顶栏显示「登录」按钮', guestLoginBtn)

  await nav(`${BASE}/courses/1`, 3500)
  txt = await evaluate('document.body.innerText')
  T('未登录可看已上架课程详情（章节 + 课件区）', txt.includes('示例课程') && txt.includes('章节结构') && txt.includes('课件与知识库'), txt.slice(0, 60).replace(/\n/g, ' '))
  cnt = await evaluate("['编辑课程','上架','下架','新增章节','上传课件'].filter(t => [...document.querySelectorAll('button')].some(b => b.innerText.trim() === t && b.offsetParent !== null)).length")
  T('未登录在课程详情看不到任何管理按钮', cnt === 0, `manageBtns=${cnt}`)

  // ============ 2. 教师：新建课程 → 默认未上架 → 编排 2 章 → 上架 ============
  let r = await loginAs('teacher', 'teacher123')
  T('教师登录', r.code === 200, JSON.stringify(r.roles || r.msg))
  await nav(`${BASE}/courses`, 3200)
  txt = await evaluate('document.body.innerText')
  const hasCreate = await evaluate("!![...document.querySelectorAll('button')].find(b => b.innerText.trim() === '新建课程')")
  T('教师课程广场有「新建课程」按钮', hasCreate)

  await evaluate(CLICK_BTN_JS('新建课程', false))
  await sleep(800)
  let dlgOpen = await evaluate("!![...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null && d.innerText.includes('新建课程'))")
  T('点击「新建课程」弹出建课表单', dlgOpen)
  let fill = await evaluate(FILL_JS('数据结构与算法', CNAME))
  T('填写课程名称', fill === 'ok', fill)
  await evaluate(FILL_JS('多个标签用逗号分隔', 'Java,Spring'))
  await evaluate(FILL_JS('计算机学院', '计算机学院'))
  await evaluate(FILL_JS('软件工程', '软件工程'))
  await evaluate(FILL_JS('这门课讲什么', 'A1 前端验收用课程，验证建课 → 章节 → 上架全流程'))
  await evaluate(CLICK_BTN_JS('保存并去编排章节', true))
  await sleep(2500)
  path = await evaluate('location.pathname')
  const m = /^\/courses\/(\d+)$/.exec(path)
  const newId = m ? m[1] : ''
  txt = await evaluate('document.body.innerText')
  T('保存后跳到新课程详情页', !!newId, `path=${path}`)
  T('新课程为「未上架」且提示先编排章节再上架', txt.includes(CNAME) && txt.includes('未上架') && txt.includes('只有你和管理员能看到'), txt.slice(0, 90).replace(/\n/g, ' '))

  // 新增第一章
  await evaluate(CLICK_BTN_JS('新增章节', false))
  await sleep(700)
  await evaluate(FILL_JS('第一章 绪论', '第一章 前端验收章节'))
  await evaluate(FILL_JS('学完本章应掌握什么', '掌握基本概念与术语'))
  await evaluate(CLICK_BTN_JS('保存', true))
  await sleep(1500)
  // 新增第二章
  await evaluate(CLICK_BTN_JS('新增章节', false))
  await sleep(700)
  await evaluate(FILL_JS('第一章 绪论', '第二章 前端验收章节'))
  await sleep(200)
  await evaluate(CLICK_BTN_JS('保存', true))
  await sleep(1500)

  const chInfo = await evaluate(`(() => {
    const els = [...document.querySelectorAll('.chapter')];
    return { n: els.length, titles: els.map(e => (e.querySelector('.ch-title')?.innerText || '').replace(/\\s+/g, ' ').trim()),
             descs: els.map(e => (e.querySelector('.ch-desc')?.innerText || '').trim()) };
  })()`)
  T('教师新增 2 个章节并按顺序显示', chInfo.n === 2 && chInfo.titles[0].includes('第一章 前端验收章节') && chInfo.titles[1].includes('第二章 前端验收章节'), JSON.stringify(chInfo.titles))
  T('章节显示学习目标与难度标签', chInfo.descs[0].includes('掌握基本概念') && chInfo.titles[0].includes('进阶'), JSON.stringify(chInfo))
  const editChBtn = await evaluate("[...document.querySelectorAll('.chapter button')].some(b => b.innerText.trim() === '编辑')")
  T('教师的章节行出现「编辑 / 删除」', editChBtn)

  // 上架
  await evaluate(CLICK_BTN_JS('上架', false))
  await sleep(2000)
  txt = await evaluate('document.body.innerText')
  T('点「上架」后状态变为已上架（按钮变「下架」）', txt.includes('已上架') && await evaluate("!![...document.querySelectorAll('button')].find(b => b.innerText.trim() === '下架')"), txt.slice(0, 80).replace(/\n/g, ' '))

  // ============ 3. 学生：能看到已上架课程与章节，但没有管理入口 ============
  r = await loginAs('student', 'student123')
  T('学生登录', r.code === 200, JSON.stringify(r.roles || r.msg))
  await nav(`${BASE}/courses`, 3200)
  txt = await evaluate('document.body.innerText')
  T('学生课程广场出现新上架课程', txt.includes(CNAME), txt.slice(0, 120).replace(/\n/g, ' '))
  await nav(`${BASE}/courses/${newId}`, 3200)
  txt = await evaluate('document.body.innerText')
  T('学生可看课程详情与 2 个章节', txt.includes(CNAME) && (await evaluate("document.querySelectorAll('.chapter').length")) === 2)
  cnt = await evaluate("['新建课程','编辑课程','上架','下架','新增章节','删除课程'].filter(t => [...document.querySelectorAll('button')].some(b => b.innerText.trim() === t && b.offsetParent !== null)).length")
  T('学生在课程详情看不到任何管理按钮', cnt === 0, `manageBtns=${cnt}`)

  // ============ 4. 教师下架 → 学生看不到 / 详情被拦 ============
  r = await loginAs('teacher', 'teacher123')
  await nav(`${BASE}/courses/${newId}`, 3200)
  await evaluate(CLICK_BTN_JS('下架', false))
  await sleep(700)
  const confirmed = await evaluate(`(() => {
    const btn = [...document.querySelectorAll('.el-message-box__btns button')].find(b => b.innerText.includes('确定') || b.innerText.includes('OK'));
    if (!btn) return false; btn.click(); return true;
  })()`)
  await sleep(1800)
  txt = await evaluate('document.body.innerText')
  T('教师下架课程（确认框）后状态变未上架', confirmed && txt.includes('未上架'), `confirmed=${confirmed}`)

  r = await loginAs('student', 'student123')
  await nav(`${BASE}/courses`, 3200)
  txt = await evaluate('document.body.innerText')
  T('下架后学生课程广场看不到该课程', !txt.includes(CNAME), txt.slice(0, 120).replace(/\n/g, ' '))
  await nav(`${BASE}/courses/${newId}`, 3000)
  txt = await evaluate('document.body.innerText')
  T('下架后学生直达课程详情 → 显示无法查看', txt.includes('无法查看该课程'), txt.slice(0, 80).replace(/\n/g, ' '))

  // ============ 5. 教师看他人课程（示例课程归属 admin）：没有管理入口 ============
  await loginAs('teacher', 'teacher123')
  await nav(`${BASE}/courses/1`, 3200)
  cnt = await evaluate("['编辑课程','上架','下架','新增章节','删除课程'].filter(t => [...document.querySelectorAll('button')].some(b => b.innerText.trim() === t && b.offsetParent !== null)).length")
  T('教师看他人课程没有编辑/上下架/章节管理按钮', cnt === 0, `manageBtns=${cnt}`)

  // ============ 6. 全程无 JS 报错 ============
  const errs = consoleErrors.filter((e) => !e.includes('Failed to load resource'))
  T('页面全程无 JS 报错', errs.length + pageErrors.length === 0, pageErrors.concat(errs).slice(-3).join(' | '))
}

try {
  await main()
} catch (e) {
  T('脚本执行', false, e.message)
} finally {
  try { await cleanupCourse() } catch {}
  console.log(`\nRESULT: ${pass} passed, ${fail} failed`)
  try { ws?.close() } catch {}
  chrome.kill()
  process.exit(fail ? 1 : 0)
}