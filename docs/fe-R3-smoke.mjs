// R3 前端验收（真实 Chromium + CDP）：试卷发布重构
// ① 教师 /papers：新建试卷弹窗（课程只列自己的课）→ 保存只落草稿
// ② 发布弹窗：空班禁选（暂无学生）/ 不选班级拦截 / 不设截止拦截 / 选班+截止时间发布成功 → 行状态“进行中”
// ③ 已发布卷「调整发布」：回显已发班级 + 撤回按钮 + 只可延长截止提示
// ④ 学生端：在班学生可见（进行中+开始答题，无草稿卷、无历史无绑定卷）；未入班学生看不到
// ⑤ 答题页倒计时归零 → 自动交卷出「交卷结果」；后端记录 submit_status=1
// ⑥ 已有人开考的班级撤回被拒（提示含“开考”）
// 用法：node --experimental-websocket docs/fe-R3-smoke.mjs   （需 vite 5173 + 网关 8899 在线）
import { spawn, execFileSync } from 'node:child_process'
import { mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const MYSQL = 'D:\\mysql\\mysql-9.3.0-winx64\\bin\\mysql.exe'
const PORT = 9231
const BASE = 'http://127.0.0.1:5173'
const PAPER = 'R3FE验收卷'
const profile = mkdtempSync(join(tmpdir(), 'kxm-cdp-r3-'))

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
let pass = 0
let fail = 0
function T(name, ok, detail = '') {
  if (ok) { console.log(`[PASS] ${name}  ${detail}`); pass++ }
  else { console.log(`[FAIL] ${name}  ${detail}`); fail++ }
}

function sql(stmt) {
  try {
    return execFileSync(MYSQL, ['-uroot', '-p12345', '--default-character-set=utf8mb4', '-N', '-B', '-e', stmt], {
      stdio: ['ignore', 'pipe', 'ignore'], encoding: 'utf8'
    }).trim()
  } catch (e) {
    return ''
  }
}

function cleanup() {
  const stmts = [
    `DELETE a FROM kxm_exam.exam_answer a JOIN kxm_exam.exam_examination_record r ON r.id=a.exam_record_id JOIN kxm_exam.exam_examination e ON e.id=r.examination_id WHERE e.examination_name LIKE 'R3FE%'`,
    `DELETE r FROM kxm_exam.exam_examination_record r JOIN kxm_exam.exam_examination e ON e.id=r.examination_id WHERE e.examination_name LIKE 'R3FE%'`,
    `DELETE b FROM kxm_exam.exam_paper_class b JOIN kxm_exam.exam_examination e ON e.id=b.examination_id WHERE e.examination_name LIKE 'R3FE%'`,
    `DELETE s FROM kxm_exam.exam_examination_subject s JOIN kxm_exam.exam_examination e ON e.id=s.examination_id WHERE e.examination_name LIKE 'R3FE%'`,
    `DELETE FROM kxm_exam.exam_examination WHERE examination_name LIKE 'R3FE%'`,
    `DELETE FROM kxm_system.sys_message_read WHERE message_id IN (SELECT id FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R3FE%')`,
    `DELETE FROM kxm_system.sys_message_receiver WHERE message_id IN (SELECT id FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R3FE%')`,
    `DELETE FROM kxm_system.sys_message WHERE title LIKE '新测验发布：R3FE%'`
  ]
  for (const s of stmts) sql(s)
}

function fmtLocal(d) {
  const p = (n) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())} ${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())}`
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

const msgs = () => evaluate("[...document.querySelectorAll('.el-message')].map(e => e.innerText.trim()).join('|')")
const dialogOpen = () => evaluate("[...document.querySelectorAll('.el-dialog')].some(d => d.offsetParent !== null)")

const ROW = (text) => `[...document.querySelectorAll('.el-table__row')].find(r => r.offsetParent !== null && r.innerText.includes(${JSON.stringify(text)}))`
const ROW_BTN = (rowText, btnText) => `(() => {
  const row = ${ROW(rowText)};
  if (!row) return false;
  const b = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === ${JSON.stringify(btnText)} && b.offsetParent !== null);
  if (!b) return false; b.click(); return true;
})()`
const DLG_BTN = (text) => `(() => {
  const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
  if (!d) return false;
  const b = [...d.querySelectorAll('button')].find(b => b.innerText.trim() === ${JSON.stringify(text)} && b.offsetParent !== null);
  if (!b) return false; b.click(); return true;
})()`
const DIALOG_INFO = `(() => {
  const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
  if (!d) return null;
  return { title: d.querySelector('.el-dialog__title')?.innerText || '', text: d.innerText.replace(/\\s+/g, ' ').trim() };
})()`

async function setInputByFormLabel(label, value, tag = 'input') {
  return await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    if (!d) return false;
    const fi = [...d.querySelectorAll('.el-form-item')].find(f => (f.querySelector('.el-form-item__label')?.innerText || '').includes(${JSON.stringify(label)}));
    if (!fi) return false;
    const el = fi.querySelector(${JSON.stringify(tag)});
    if (!el) return false;
    const set = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
    set.call(el, ${JSON.stringify(value)});
    el.dispatchEvent(new Event('input', { bubbles: true }));
    el.dispatchEvent(new Event('change', { bubbles: true }));
    el.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', code: 'Enter', keyCode: 13, bubbles: true }));
    el.dispatchEvent(new Event('blur', { bubbles: true }));
    return true;
  })()`)
}

async function main() {
  cleanup()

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

  // ============ A. 教师：新建草稿 ============
  await nav(`${BASE}/login`, 2500)
  const r = await loginAs('T30101', 'kxm123456')
  T('A0 教师（李四 T30101）登录', r.code === 200, JSON.stringify(r.msg || r.roles))
  await nav(`${BASE}/papers`, 3800)

  let txt = await evaluate('document.body.innerText')
  T('A1 试卷页标题「试卷与考试」+ 草稿说明 + 教师有「新建试卷」按钮',
    txt.includes('试卷与考试') && txt.includes('草稿') && txt.includes('新建试卷'))

  await evaluate("[...document.querySelectorAll('button')].find(b => b.innerText.trim() === '新建试卷' && b.offsetParent !== null)?.click()")
  await sleep(1000)
  let dlg = await evaluate(DIALOG_INFO)
  T('A2 新建弹窗：标题「新建试卷（保存为草稿）」且提示保存后学生看不到',
    !!dlg && dlg.title === '新建试卷（保存为草稿）' && dlg.text.includes('保存后是草稿，学生看不到') && dlg.text.includes('开考 / 截止时间'),
    dlg?.title)

  // 打开所属课程下拉，看选项
  await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    const fi = [...d.querySelectorAll('.el-form-item')].find(f => (f.querySelector('.el-form-item__label')?.innerText || '').includes('所属课程'));
    const w = fi?.querySelector('.el-select__wrapper') || fi?.querySelector('.el-select');
    if (!w) return false; w.click(); return true;
  })()`)
  await sleep(800)
  const opts = await evaluate("[...document.querySelectorAll('.el-select-dropdown__item')].filter(e => e.offsetParent !== null).map(e => e.innerText.trim())")
  T('A3 所属课程下拉只列自己可管理的课程（有数据结构/数据库/Web前端，无操作系统/Java程序设计）',
    opts.some((x) => x.includes('数据结构')) && opts.some((x) => x.includes('数据库')) && opts.some((x) => x.includes('Web前端'))
    && !opts.some((x) => x.includes('操作系统')) && !opts.some((x) => x.includes('Java程序设计')),
    JSON.stringify(opts))

  await evaluate(`(() => { const it = [...document.querySelectorAll('.el-select-dropdown__item')].find(e => e.offsetParent !== null && e.innerText.includes('数据结构')); if (!it) return false; it.click(); return true })()`)
  await sleep(500)
  await setInputByFormLabel('试卷名', PAPER)
  await sleep(500)
  await evaluate(DLG_BTN('保存为草稿'))
  await sleep(2000)
  const msg1 = await msgs()
  const open1 = await dialogOpen()
  T('A4 保存草稿成功：提示「已保存为草稿」、弹窗关闭', msg1.includes('已保存为草稿') && !open1, `msg=${msg1} open=${open1}`)

  let rowText = await evaluate(`(${ROW(PAPER)})?.innerText.replace(/\\s+/g, ' ').trim() || ''`)
  T('A5 列表出现草稿行：草稿标签 + 数据结构 + 60 分钟 + 发布时设置',
    rowText.includes('草稿') && rowText.includes('数据结构') && rowText.includes('60 分钟') && rowText.includes('发布时设置'), rowText)

  const paperId = sql(`SELECT id FROM kxm_exam.exam_examination WHERE examination_name='${PAPER}' AND is_deleted=0 ORDER BY id DESC LIMIT 1`)
  T('A6 新卷落库为草稿 status=0 且 course_id=2898', paperId !== '' && sql(`SELECT CONCAT(status,'|',course_id) FROM kxm_exam.exam_examination WHERE id=${paperId}`) === '0|2898', `id=${paperId}`)

  // ============ B. 发布弹窗 ============
  await evaluate(ROW_BTN(PAPER, '发布'))
  await sleep(1600)
  dlg = await evaluate(DIALOG_INFO)
  const checks = await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    if (!d) return [];
    return [...d.querySelectorAll('.el-checkbox')].filter(c => c.offsetParent !== null).map(c => ({ text: c.innerText.replace(/\\s+/g, ' ').trim(), disabled: c.classList.contains('is-disabled') }));
  })()`)
  T('B1 发布弹窗标题「发布试卷：R3FE验收卷」，班级列表：有 1 人班可勾，空班标注暂无学生且禁选',
    !!dlg && dlg.title === `发布试卷：${PAPER}`
    && checks.some((c) => c.text.includes('1 人') && !c.disabled)
    && checks.some((c) => c.text.includes('暂无学生') && c.disabled),
    JSON.stringify(checks))

  await evaluate(DLG_BTN('发布并通知学生'))
  await sleep(700)
  const msgB2 = await msgs()
  T('B2 不选班级点发布 → 提示「请选择至少一个班级」', msgB2.includes('请选择至少一个班级'), msgB2)

  await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    const c = [...d.querySelectorAll('.el-checkbox')].find(c => c.offsetParent !== null && c.innerText.includes('1 人') && !c.classList.contains('is-disabled'));
    if (!c) return false; c.click(); return true;
  })()`)
  await sleep(400)
  await evaluate(DLG_BTN('发布并通知学生'))
  await sleep(700)
  const msgB3 = await msgs()
  T('B3 选了班级但没填截止时间 → 提示「请设置截止时间」', msgB3.includes('请设置截止时间'), msgB3)

  const endStr = fmtLocal(new Date(Date.now() + 30 * 60 * 1000))
  const setEnd = await setInputByFormLabel('截止时间', endStr)
  await sleep(700)
  const endVal = await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    if (!d) return '';
    const fi = [...d.querySelectorAll('.el-form-item')].find(f => (f.querySelector('.el-form-item__label')?.innerText || '').includes('截止时间'));
    return fi?.querySelector('input')?.value || '';
  })()`)
  T('B4 截止时间输入框接受键入的日期时间', setEnd && endVal === endStr, `set=${setEnd} val=${endVal} exp=${endStr}`)

  await evaluate(DLG_BTN('发布并通知学生'))
  await sleep(2400)
  const msgB5 = await msgs()
  const openB5 = await dialogOpen()
  T('B5 发布成功：提示「已发布到 1 个班级」、弹窗关闭', msgB5.includes('已发布到 1 个班级') && !openB5, `msg=${msgB5} open=${openB5}`)

  rowText = await evaluate(`(${ROW(PAPER)})?.innerText.replace(/\\s+/g, ' ').trim() || ''`)
  T('B6 行状态变为「进行中」，显示起止时间，操作变为「调整发布」',
    rowText.includes('进行中') && rowText.includes('~') && rowText.includes('调整发布'), rowText)

  const bindings = await evaluate(`(async () => {
    const t = localStorage.getItem('kxm_token');
    const r = await fetch('/api/exam/paper/${paperId}/classes', { headers: { Authorization: 'Bearer ' + t } });
    const j = await r.json();
    return j.data || [];
  })()`)
  T('B7 后端绑定记录：1 条，classId=44 且带班级名（数据结构）',
    bindings.length === 1 && bindings[0].classId === 44 && String(bindings[0].className || '').includes('数据结构'), JSON.stringify(bindings))

  // ============ C. 调整发布弹窗 ============
  await evaluate(ROW_BTN(PAPER, '调整发布'))
  await sleep(1700)
  dlg = await evaluate(DIALOG_INFO)
  const endVal2 = await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    if (!d) return '';
    const fi = [...d.querySelectorAll('.el-form-item')].find(f => (f.querySelector('.el-form-item__label')?.innerText || '').includes('截止时间'));
    return fi?.querySelector('input')?.value || '';
  })()`)
  T('C1 调整发布弹窗：标题正确，回显已发布班级（数据结构 + 撤回按钮）+ 已发布不可修改开考 + 只可延长提示 + 可追加班级只列未绑定的空班（禁选）',
    !!dlg && dlg.title === `调整发布：${PAPER}` && dlg.text.includes('已发布班级') && dlg.text.includes('撤回')
    && dlg.text.includes('不可修改') && dlg.text.includes('只允许延长截止时间')
    && dlg.text.includes('追加班级') && dlg.text.includes('暂无学生') && !dlg.text.includes('23级软件工程1班·数据结构 （'),
    dlg?.text?.slice(0, 220))
  T('C2 调整发布弹窗截止时间回填为刚发布的截止时间', endVal2 === endStr, `${endVal2} vs ${endStr}`)
  await evaluate(DLG_BTN('取消'))
  await sleep(700)

  // ============ D. 学生可见性 ============
  const r2 = await loginAs('23301101', 'kxm123456')
  await nav(`${BASE}/papers`, 3600)
  rowText = await evaluate(`(${ROW(PAPER)})?.innerText.replace(/\\s+/g, ' ').trim() || ''`)
  const allRows = await evaluate("[...document.querySelectorAll('.el-table__row')].filter(r => r.offsetParent !== null).map(r => r.innerText.replace(/\\s+/g, ' ').trim())")
  const hasNewBtn = await evaluate("[...document.querySelectorAll('button')].some(b => b.offsetParent !== null && b.innerText.trim() === '新建试卷')")
  T('D1 在班学生（23301101）可见：进行中 + 开始答题；无「新建试卷」按钮；列表无草稿卷',
    r2.code === 200 && rowText.includes(PAPER) && rowText.includes('进行中') && rowText.includes('开始答题')
    && !hasNewBtn && !allRows.some((x) => x.includes('草稿')), `row=${rowText} rows=${allRows.length}`)
  T('D2 学生列表不出现历史无绑定卷（示例考试）', !allRows.some((x) => x.includes('示例考试')), JSON.stringify(allRows.slice(0, 5)))

  const r3 = await loginAs('23301301', 'kxm123456')
  await nav(`${BASE}/papers`, 3200)
  const allRows463 = await evaluate("[...document.querySelectorAll('.el-table__row')].filter(r => r.offsetParent !== null).map(r => r.innerText.replace(/\\s+/g, ' ').trim())")
  T('D3 未入班学生（23301301）列表看不到该卷', r3.code === 200 && !allRows463.some((x) => x.includes(PAPER)), JSON.stringify(allRows463.slice(0, 6)))

  // ============ E. 答题页倒计时归零自动交卷 ============
  sql(`UPDATE kxm_exam.exam_examination SET end_time = DATE_ADD(NOW(), INTERVAL 50 SECOND) WHERE id=${paperId}`)
  await loginAs('23301101', 'kxm123456')
  await nav(`${BASE}/papers`, 3400)
  await evaluate(ROW_BTN(PAPER, '开始答题'))
  await sleep(3600)
  const takeUrl = await evaluate('location.hash + location.pathname')
  const takeTxt = await evaluate('document.body.innerText')
  T('E1 点「开始答题」进入答题页：显示倒计时「剩余」+ 交卷按钮',
    takeUrl.includes(`/papers/${paperId}/take`) && takeTxt.includes('剩余') && takeTxt.includes('交卷'),
    `url=${takeUrl}`)

  let resultShown = false
  let msgE2 = ''
  for (let i = 0; i < 48; i++) {
    await sleep(2000)
    resultShown = await evaluate(`(() => { const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null); return !!d && d.innerText.includes('交卷结果') })()`)
    if (resultShown) { msgE2 = await msgs(); break }
  }
  T('E2 倒计时归零不点按钮：自动交卷并弹出「交卷结果」', resultShown, `msg=${msgE2}`)
  T('E3 自动交卷提示「时间到，已自动交卷」', msgE2.includes('时间到，已自动交卷'), msgE2)
  const subStatus = sql(`SELECT r.submit_status FROM kxm_exam.exam_examination_record r JOIN kxm_exam.exam_examination e ON e.id=r.examination_id WHERE e.id=${paperId} AND r.user_id=403 ORDER BY r.id DESC LIMIT 1`)
  T('E4 后端记录：该学生答卷 submit_status=1（已交卷）', subStatus === '1', `submit_status=${subStatus}`)

  // ============ F. 已有学生开考的班级撤回被拒 ============
  await loginAs('T30101', 'kxm123456')
  await nav(`${BASE}/papers`, 3600)
  await evaluate(ROW_BTN(PAPER, '调整发布'))
  await sleep(1700)
  await evaluate(`(() => {
    const d = [...document.querySelectorAll('.el-dialog')].find(d => d.offsetParent !== null);
    if (!d) return false;
    const b = [...d.querySelectorAll('button')].find(b => b.innerText.trim() === '撤回' && b.offsetParent !== null);
    if (!b) return false; b.click(); return true;
  })()`)
  await sleep(900)
  const boxTxt = await evaluate("(() => { const b = document.querySelector('.el-message-box'); return b && b.offsetParent !== null ? b.innerText.replace(/\\s+/g, ' ') : '' })()")
  await evaluate("(() => { const b = document.querySelector('.el-message-box__btns .el-button--primary'); if (b) b.click() })()")
  await sleep(2000)
  const msgF = await msgs()
  T('F1 点「撤回」弹确认框，确认后被拒并提示「已有人开考」',
    boxTxt.includes('撤回') && msgF.includes('开考'), `box=${boxTxt.slice(0, 60)} msg=${msgF}`)
  const stillBound = sql(`SELECT COUNT(*) FROM kxm_exam.exam_paper_class WHERE examination_id=${paperId} AND class_id=44 AND is_deleted=0`)
  T('F2 撤回被拒后绑定仍在（class 44 仍 1 条）', stillBound === '1', `bind=${stillBound}`)

  T('G1 浏览器无未捕获 JS 异常', pageErrors.length === 0, pageErrors.slice(0, 3).join(' || '))
  T('G2 浏览器控制台无 error 日志', consoleErrors.length === 0, consoleErrors.slice(0, 3).join(' || '))

  console.log(`\n==== R3 前端验收：PASS=${pass} FAIL=${fail} ====`)
}

try {
  await main()
} catch (e) {
  console.error('SCRIPT ERROR:', e)
  fail++
} finally {
  try { ws && ws.close() } catch {}
  try { chrome.kill() } catch {}
  try { cleanup() } catch {}
  setTimeout(() => process.exit(fail > 0 ? 1 : 0), 800)
}