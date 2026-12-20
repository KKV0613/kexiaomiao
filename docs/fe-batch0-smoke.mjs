// 批次0 前端验收（真实 Chromium + CDP）：修 5 个"看得见的硬伤"
//   ① 答题页选项排版（<p> 块级导致 A. 与选项内容错位）  ② 乱码测试卷清理
//   ③ 知识库任务页文案/重复行                              ④ 管理员不再能答题（无入口 + 路由 403）
//   ⑤ 工作台去掉"服务连通性"自检页，改成用户概览
// 用法：node docs/fe-batch0-smoke.mjs
import { spawn } from 'node:child_process'
import { mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const PORT = 9224
const BASE = 'http://127.0.0.1:5173'
const profile = mkdtempSync(join(tmpdir(), 'kxm-cdp-'))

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
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.text)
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

// 选项排版检测：b 标签与选项内容同行（top 差 < 10px）、选项高度单行（<= 46px）、选项内 <p> 必须是 inline
const OPTION_JS = `(() => {
  const els = [...document.querySelectorAll('.qcard .optgroup .el-radio, .qcard .optgroup .el-checkbox')];
  let total = 0, misaligned = 0, pBlock = 0, tall = 0;
  const bad = [];
  for (const el of els) {
    const b = el.querySelector('.el-radio__label b, .el-checkbox__label b');
    if (!b) continue;
    total++;
    const sib = b.nextElementSibling;
    const br = b.getBoundingClientRect();
    if (sib) {
      const sr = sib.getBoundingClientRect();
      if (Math.abs(br.top - sr.top) > 10) { misaligned++; bad.push('top:' + Math.round(br.top) + '/' + Math.round(sr.top)); }
      const ps = [...sib.querySelectorAll('p')];
      if (ps.some(p => getComputedStyle(p).display !== 'inline')) { pBlock++; bad.push('p-block'); }
    }
    if (el.getBoundingClientRect().height > 46) { tall++; bad.push('h:' + Math.round(el.getBoundingClientRect().height)); }
  }
  return { total, misaligned, pBlock, tall, bad: bad.slice(0, 6), qcards: document.querySelectorAll('.qcard').length };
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
  await nav(`${BASE}/login`, 2000)

  // ============ 1. 学生视角：答题页选项排版 ============
  let r = await loginAs('student', 'student123')
  T('学生登录', r.code === 200, JSON.stringify(r.roles || r.msg))
  await nav(`${BASE}/papers/1/take`, 3500)
  const opt = await evaluate(OPTION_JS)
  T('答题页加载题卡与选项', opt.qcards >= 1 && opt.total >= 4, JSON.stringify(opt))
  T('选项排版：A. 与内容同行（无错位）', opt.total > 0 && opt.misaligned === 0, `misaligned=${opt.misaligned} bad=${opt.bad.join(',')}`)
  T('选项排版：选项内 <p> 渲染为行内（不换行）', opt.total > 0 && opt.pBlock === 0, `pBlock=${opt.pBlock}`)
  T('选项排版：每个选项单行高度正常', opt.total > 0 && opt.tall === 0, `tall=${opt.tall} bad=${opt.bad.join(',')}`)

  // 学生工作台：用户概览（非自检页）
  await nav(`${BASE}/dashboard`, 3000)
  let txt = await evaluate('document.body.innerText')
  T('学生工作台显示快捷入口与学习概况', txt.includes('快捷入口') && txt.includes('已交卷'), txt.slice(0, 80).replace(/\n/g, ' '))
  T('学生工作台没有“服务连通性/自检”字样', !txt.includes('服务连通性') && !txt.includes('自检一次'))

  // ============ 2. 管理员视角：工作台 / 试卷 / 答题限制 ============
  r = await loginAs('admin', 'admin123')
  T('管理员登录', r.code === 200, JSON.stringify(r.roles || r.msg))
  await nav(`${BASE}/dashboard`, 3000)
  txt = await evaluate('document.body.innerText')
  T('管理员工作台：欢迎语 + 快捷入口 + 统计卡', txt.includes('欢迎回来') && txt.includes('快捷入口') && txt.includes('课程数'), txt.slice(0, 90).replace(/\n/g, ' '))
  T('管理员工作台不再出现“服务连通性 / 自检一次”', !txt.includes('服务连通性') && !txt.includes('自检一次'))
  T('管理员工作台不再暴露接口路径（/course/page、/auth/me 等）', !txt.includes('/course/page') && !txt.includes('/auth/me') && !txt.includes('/exam/ping'))

  await nav(`${BASE}/papers`, 3000)
  txt = await evaluate('document.body.innerText')
  const tableText = await evaluate("document.querySelector('.el-table__body')?.innerText || ''")
  T('试卷列表正常加载且无乱码卷名（无 ????）', txt.includes('试卷与考试') && !tableText.includes('?????') && !tableText.includes('??????'), tableText.slice(0, 80).replace(/\n/g, ' '))
  const adminTakeBtns = await evaluate("[...document.querySelectorAll('.el-table__body button')].filter(b=>b.innerText.includes('开始答题')).length")
  T('管理员在试卷列表看不到「开始答题」按钮', adminTakeBtns === 0, `btns=${adminTakeBtns}`)

  // 卷面抽屉：选项排版（同样带 <p>）
  const opened = await evaluate(`(() => {
    const rows = [...document.querySelectorAll('.el-table__body tbody tr')]
    const row = rows.find(r => r.innerText.includes('示例考试')) || rows[0]
    if (!row) return false
    const btn = [...row.querySelectorAll('button')].find(b => b.innerText.trim() === '卷面')
    if (!btn) return false
    btn.click()
    return true
  })()`)
  await sleep(1800)
  const drawerOpt = await evaluate(`(() => {
    const ps = [...document.querySelectorAll('.el-drawer .opt p')];
    return { cnt: ps.length, block: ps.filter(p => getComputedStyle(p).display !== 'inline').length };
  })()`)
  T('管理员卷面抽屉可打开，选项 <p> 为行内排版', opened && drawerOpt.cnt > 0 && drawerOpt.block === 0, JSON.stringify(drawerOpt))

  // 管理员直接访问答题页 → 403 路由守卫
  await nav(`${BASE}/papers/1/take`, 2500)
  const takePath = await evaluate('location.pathname')
  txt = await evaluate('document.body.innerText')
  T('管理员访问 /papers/1/take 被拦到 403 页', takePath === '/403' || txt.includes('无权'), `path=${takePath}`)

  // ============ 3. 知识库任务页（管理员） ============
  await nav(`${BASE}/kb-tasks`, 3200)
  const kb = await evaluate(`(() => {
    const rows = [...document.querySelectorAll('.el-table__body tbody tr')];
    const names = rows.map(r => (r.querySelectorAll('td')[1]?.innerText || '').trim()).filter(Boolean);
    const texts = rows.map(r => r.innerText.replace(/\\s+/g, ' ').trim());
    let badDetail = 0;
    for (const r of rows) {
      const tag = (r.querySelector('.el-tag')?.innerText || '').trim();
      const t = r.innerText;
      if (tag.includes('向量化') && !t.includes('向量化中')) badDetail++;
      if (tag.includes('解析中') && !t.includes('解析中')) badDetail++;
      if (tag.includes('排队中') && !t.includes('排队中')) badDetail++;
    }
    return { rows: rows.length, names, uniq: [...new Set(names)].length, texts: texts.slice(0, 4), badDetail,
             hasSuccess: texts.some(t => t.includes('已完成') && t.includes('个切片')) };
  })()`)
  T('任务页有任务行且文件名不重复（同课件只显示最新一条）', kb.rows >= 1 && kb.rows === kb.uniq, `rows=${kb.rows} uniq=${kb.uniq} names=${kb.names.join('|')}`)
  T('任务页行内详情与状态文案一致（非“一律解析进行中”）', kb.badDetail === 0, `badDetail=${kb.badDetail}`)
  T('已完成任务显示切片数', kb.hasSuccess, kb.texts.join(' || ').slice(0, 120))

  const beforeErr = consoleErrors.length + pageErrors.length
  T('页面全程无 JS 报错', beforeErr === 0, pageErrors.concat(consoleErrors).slice(-3).join(' | '))
}

try {
  await main()
} catch (e) {
  T('脚本执行', false, e.message)
} finally {
  console.log(`\nRESULT: ${pass} passed, ${fail} failed`)
  try { ws?.close() } catch {}
  chrome.kill()
  process.exit(fail ? 1 : 0)
}