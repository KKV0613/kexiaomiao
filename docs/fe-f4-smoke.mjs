// F4-5 前端课件页 / 知识库任务页 冒烟（真实 Chromium + CDP）
// 目的：不只看接口，确认页面在真实浏览器里能渲染、能发出正确请求、没有 JS 运行时报错。
// 用法：node docs/fe-f4-smoke.mjs
import { spawn } from 'node:child_process'
import { mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const CHROME = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const PORT = 9223
const BASE = 'http://127.0.0.1:5173'
const profile = mkdtempSync(join(tmpdir(), 'kxm-cdp-'))

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
let pass = 0
let fail = 0
function T(name, ok, detail = '') {
  if (ok) {
    console.log(`[PASS] ${name}  ${detail}`)
    pass++
  } else {
    console.log(`[FAIL] ${name}  ${detail}`)
    fail++
  }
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
      if (pending.has(id)) {
        pending.delete(id)
        reject(new Error(`timeout ${method}`))
      }
    }, 30000)
  })
}

async function evaluate(expression) {
  const r = await send('Runtime.evaluate', {
    expression,
    awaitPromise: true,
    returnByValue: true
  })
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.text)
  return r.result.value
}

async function main() {
  // 等 CDP 端口起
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
  await new Promise((res, rej) => {
    ws.onopen = res
    ws.onerror = rej
  })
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

  await send('Page.navigate', { url: `${BASE}/login` })
  await sleep(2500)

  // 用页面内的同源 /api 代理登录，拿真 token（不硬编码，避免文档里的旧 token 失效）
  const login = await evaluate(`(async () => {
    const r = await fetch('/api/auth/login', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'admin', password: 'admin123' })
    })
    const j = await r.json()
    if (j.code !== 200) return { code: j.code, msg: j.msg }
    localStorage.setItem('kxm_token', j.data.token)
    localStorage.setItem('kxm_roles', JSON.stringify(j.data.roles || []))
    return { code: 200, roles: j.data.roles }
  })()`)
  T('管理员登录并写入 localStorage', login.code === 200, JSON.stringify(login.roles || login.msg))

  // 记录页面实际发出的课件相关请求
  const calls = []
  ws.addEventListener('message', (ev) => {
    const m = JSON.parse(ev.data)
    if (m.method === 'Network.requestWillBeSent' && /\/api\/course\/material/.test(m.params.request.url)) {
      calls.push(m.params.request.method + ' ' + m.params.request.url.replace(BASE, ''))
    }
  })
  await send('Network.enable')

  // 课程详情：课件列表应渲染出表格/空态，且发出 /material/page
  await send('Page.navigate', { url: `${BASE}/courses/1` })
  await sleep(3500)
  const detailText = await evaluate('document.body.innerText')
  T('课程详情出现「课件与知识库」区块', detailText.includes('课件与知识库'))
  T('课程详情出现上传入口（管理员可写；A1 起教师只能写自己的课程，示例课程归属 admin）', detailText.includes('上传课件'))
  T('课程详情发出了课件列表请求', calls.some((c) => c.includes('/course/material/page')), calls.join(' | '))

  const before = consoleErrors.length + pageErrors.length
  // 知识库任务页
  await send('Page.navigate', { url: `${BASE}/kb-tasks` })
  await sleep(3000)
  const kbText = await evaluate('document.body.innerText')
  T('任务页渲染标题与筛选', kbText.includes('知识库任务监控') && kbText.includes('自动刷新'))
  T('任务页发出了任务列表请求', calls.some((c) => c.includes('/course/material/task/page')))
  const after = consoleErrors.length + pageErrors.length
  T('两个页面无 JS 运行时报错', after === before, pageErrors.concat(consoleErrors).slice(-3).join(' | '))

  // 学生视角：/kb-tasks 应被路由守卫挡到 403（真要换 student 的 token，否则角色会被 /system/user/me 覆盖成教师）
  const loginStu = await evaluate(`(async () => {
    const r = await fetch('/api/auth/login', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'student', password: 'student123' })
    })
    const j = await r.json()
    if (j.code !== 200) return { code: j.code, msg: j.msg }
    localStorage.setItem('kxm_token', j.data.token)
    localStorage.setItem('kxm_roles', JSON.stringify(j.data.roles || []))
    return { code: 200, roles: j.data.roles }
  })()`)
  T('学生登录成功', loginStu.code === 200, JSON.stringify(loginStu.roles || loginStu.msg))
  await send('Page.navigate', { url: `${BASE}/kb-tasks` })
  await sleep(2500)
  const studentText = await evaluate('document.body.innerText')
  T('学生访问任务监控被拦到 403', studentText.includes('无权') || studentText.includes('403'), studentText.slice(0, 30).replace(/\n/g, ' '))
  T('学生侧边栏看不到知识库任务入口', !studentText.includes('知识库任务'))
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
