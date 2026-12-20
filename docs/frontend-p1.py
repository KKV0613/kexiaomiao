# P1-3 前端页面验收（测试先行：真实 Chrome headless + CDP 驱动，不依赖额外 npm 包）
# 覆盖：构建产物以外的页面交互与异常态
#   - 路由守卫：未登录跳登录并带 redirect；学生直访 /subjects -> /403；过期 token -> 清 token 跳 /login
#   - 登录页：错误密码提示「账号或密码错误」、空输入提示、正常登录
#   - 刷新保持登录；退出登录
#   - Dashboard：/system/user/me、/system/menu/routes、自检 5 项（/auth/me、/system/user/me、/course/page、/exam/ping、/ai/health）
#   - CourseList：列表、搜索、空列表态、重置、点击查看跳详情
#   - CourseDetail：正常详情/章节区、章节空态、不存在课程（错误态不白屏）
#   - 接口 500 注入（CDP Fetch 拦截 /api/course/page 返回 500）：页面存活 + 错误提示 + 可恢复
#   - 角色差异：学生（无题库管理菜单、我的成绩、可答题）、教师（有题库管理、成绩管理）
# 用法：ai\.venv\Scripts\python.exe docs\frontend-p1.py
import base64
import hashlib
import hmac
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
from pathlib import Path
from websockets.sync.client import connect

WS_ROOT = Path(r'E:\大学论文\code\repo_check\kexiaomiao')
WEB = 'http://127.0.0.1:5173'
CHROME = r'C:\Program Files\Google\Chrome\Application\chrome.exe'
SHOT_DIR = WS_ROOT / 'docs' / 'screenshots' / 'p1-3'
JWT_SECRET = b'kexiaomiao-dev-secret-key-please-change-in-prod-2026'
DEBUG_PORT = 9333

PASS = 0
FAIL = 0
FAILED = []


def T(name, cond, detail=''):
    global PASS, FAIL
    if cond:
        PASS += 1
        print(f'[PASS] {name}  {detail}', flush=True)
    else:
        FAIL += 1
        FAILED.append(name)
        print(f'[FAIL] {name}  {detail}', flush=True)


class CDP:
    def __init__(self, ws_url):
        self.ws = connect(ws_url, max_size=None, open_timeout=15)
        self.id = 0
        self.fetch_enabled = False
        self.fetch_url_part = ''
        self.fetch_response = None
        self.js_errors = []

    def post(self, method, params=None):
        self.id += 1
        self.ws.send(json.dumps({'id': self.id, 'method': method, 'params': params or {}}))
        return self.id

    def _on_event(self, msg):
        method = msg.get('method')
        params = msg.get('params') or {}
        if method == 'Fetch.requestPaused':
            rid = params['requestId']
            url = params.get('request', {}).get('url', '')
            if self.fetch_enabled and self.fetch_url_part in url:
                if self.fetch_response is not None:
                    rcode, rpayload = self.fetch_response
                else:
                    rcode, rpayload = 500, {'code': 500, 'msg': '服务暂不可用，请稍后重试', 'data': None}
                body = base64.b64encode(json.dumps(rpayload, ensure_ascii=False).encode('utf-8')).decode()
                self.post('Fetch.fulfillRequest', {
                    'requestId': rid,
                    'responseCode': rcode,
                    'responsePhrase': 'OK' if rcode == 200 else 'Internal Server Error',
                    'responseHeaders': [{'name': 'Content-Type', 'value': 'application/json; charset=utf-8'}],
                    'body': body
                })
            else:
                self.post('Fetch.continueRequest', {'requestId': rid})
        elif method == 'Runtime.exceptionThrown':
            d = params.get('exceptionDetails', {})
            txt = d.get('text', '')
            exc = (d.get('exception') or {}).get('description', '')
            self.js_errors.append((txt + ' ' + exc)[:300])

    def send(self, method, params=None, timeout=30):
        mid = self.post(method, params)
        end = time.time() + timeout
        while True:
            left = end - time.time()
            if left <= 0:
                raise TimeoutError(f'CDP {method} timeout')
            msg = json.loads(self.ws.recv(timeout=left))
            if 'id' in msg and msg['id'] == mid:
                if 'error' in msg:
                    raise RuntimeError(f'CDP {method} error: {msg["error"]}')
                return msg.get('result', {})
            if 'method' in msg:
                self._on_event(msg)

    def eval(self, expr, await_promise=True, timeout=30):
        r = self.send('Runtime.evaluate', {
            'expression': expr, 'returnByValue': True,
            'awaitPromise': await_promise, 'userGesture': True
        }, timeout=timeout)
        if 'exceptionDetails' in r:
            raise RuntimeError('JS exception: ' + json.dumps(r['exceptionDetails'], ensure_ascii=False)[:300])
        return r.get('result', {}).get('value')

    def wait(self, expr, timeout=15, interval=0.18):
        end = time.time() + timeout
        last = None
        while time.time() < end:
            try:
                last = self.eval(expr)
                if last:
                    return last
            except Exception as e:
                last = e
            time.sleep(interval)
        return None

    def goto(self, url, timeout=20):
        self.send('Page.navigate', {'url': url})
        self.wait("document.readyState === 'complete'", timeout=timeout, interval=0.12)

    def reload(self):
        self.send('Page.reload', {'ignoreCache': True})
        time.sleep(0.3)
        self.wait("document.readyState === 'complete'", timeout=20, interval=0.12)

    def shot(self, name):
        SHOT_DIR.mkdir(parents=True, exist_ok=True)
        r = self.send('Page.captureScreenshot', {'format': 'png', 'captureBeyondViewport': False})
        (SHOT_DIR / f'{name}.png').write_bytes(base64.b64decode(r['data']))


def set_input(cdp, placeholder, value):
    js = (
        "(()=>{const els=[...document.querySelectorAll('input')].filter(e=>e.placeholder===%s);"
        "const el=els[0]; if(!el) return false;"
        "const s=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set;"
        "s.call(el,%s); el.dispatchEvent(new Event('input',{bubbles:true})); return true;})()"
        % (json.dumps(placeholder), json.dumps(value))
    )
    ok = cdp.eval(js)
    time.sleep(0.15)
    return ok


def click_btn(cdp, text):
    js = (
        "(()=>{const norm=s=>(s||'').replace(/\\s/g,''); const want=norm(%s);"
        "const b=[...document.querySelectorAll('button')].find(x=>norm(x.innerText).includes(want));"
        "if(!b) return false; b.click(); return true;})()" % json.dumps(text)
    )
    ok = cdp.eval(js)
    time.sleep(0.15)
    return ok


def body_text(cdp):
    return cdp.eval('document.body.innerText') or ''


def wait_msg(cdp, substr, timeout=6):
    js = (
        "(()=>{const t=[...document.querySelectorAll('.el-message')].map(e=>e.innerText).join('|');"
        "return t.includes(%s) ? t : '';})()" % json.dumps(substr)
    )
    return cdp.wait(js, timeout=timeout)


def clear_msgs(cdp):
    cdp.eval("document.querySelectorAll('.el-message').forEach(e=>e.remove())")


def ui_login(cdp, username, password):
    set_input(cdp, '学号 / 工号', username)
    set_input(cdp, '请输入密码', password)
    click_btn(cdp, '登录')


def wait_dashboard(cdp, display_name, timeout=15):
    js = (
        "(()=>{const el=document.querySelector('.header .name');"
        "return location.pathname==='/dashboard' && el && el.innerText.trim()===%s && "
        "document.body.innerText.includes('欢迎回来') ? true : '';})()" % json.dumps(display_name)
    )
    return cdp.wait(js, timeout=timeout)


def expired_token():
    def b64(b):
        return base64.urlsafe_b64encode(b).rstrip(b'=').decode()
    now = int(time.time())
    head = b64(json.dumps({'alg': 'HS384'}, separators=(',', ':')).encode())
    payload = {
        'jti': 'p1-3-expired', 'iss': 'kexiaomiao', 'sub': '1', 'uid': 1, 'uname': 'admin',
        'name': '管理员', 'tenant': 'gitee', 'roles': ['role_admin'],
        'iat': now - 7200, 'exp': now - 3600
    }
    body = b64(json.dumps(payload, ensure_ascii=False, separators=(',', ':')).encode())
    sig = b64(hmac.new(JWT_SECRET, f'{head}.{body}'.encode(), hashlib.sha384).digest())
    return f'{head}.{body}.{sig}'


def main():
    global PASS, FAIL
    SHOT_DIR.mkdir(parents=True, exist_ok=True)
    profile = tempfile.mkdtemp(prefix='kxm-p13-')
    proc = subprocess.Popen([
        CHROME, '--headless=new', f'--remote-debugging-port={DEBUG_PORT}',
        f'--user-data-dir={profile}', '--no-first-run', '--no-default-browser-check',
        '--disable-gpu', '--window-size=1440,960', '--lang=zh-CN', 'about:blank'
    ], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    cdp = None
    try:
        ws_url = None
        for _ in range(60):
            try:
                with urllib.request.urlopen(f'http://127.0.0.1:{DEBUG_PORT}/json/list', timeout=2) as r:
                    tabs = json.loads(r.read().decode())
                page = [t for t in tabs if t.get('type') == 'page']
                if page:
                    ws_url = page[0]['webSocketDebuggerUrl']
                    break
            except Exception:
                pass
            time.sleep(0.25)
        if not ws_url:
            raise RuntimeError('Chrome CDP 未就绪')
        cdp = CDP(ws_url)
        cdp.send('Page.enable')
        cdp.send('Runtime.enable')
        cdp.send('Network.enable')
        cdp.send('Network.setCacheDisabled', {'cacheDisabled': True})
        cdp.send('Emulation.setDeviceMetricsOverride', {
            'width': 1440, 'height': 900, 'deviceScaleFactor': 1, 'mobile': False
        })

        # ---------------- 0. 未登录状态 / 路由守卫 ----------------
        print('\n=== 0. 未登录与路由守卫 ===', flush=True)
        cdp.goto(WEB + '/login')
        cdp.eval('localStorage.clear()')
        cdp.reload()
        has_card = cdp.wait("!!document.querySelector('.login-card') && document.body.innerText.includes('课小喵')")
        T('0.1 登录页正常渲染（课小喵 / 账号密码表单）', bool(has_card))

        # A1/F8 公开浏览：/courses 改为公开页，未登录可看课程广场；其余页面仍需登录
        cdp.goto(WEB + '/courses')
        pub_ok = cdp.wait("location.pathname === '/courses' && document.body.innerText.includes('课程广场') && document.body.innerText.includes('示例课程')", timeout=10)
        pub_txt = body_text(cdp)
        pub_menus = cdp.eval("[...document.querySelectorAll('.el-menu-item')].map(e=>e.innerText.trim())") or []
        T('0.2 未登录访问 /courses：公开浏览课程广场（不跳登录），侧边栏仅课程广场、顶栏有「登录」',
          bool(pub_ok) and '示例课程' in pub_txt and '登录' in pub_txt and len(pub_menus) == 1 and '课程广场' in pub_menus[0],
          f'path={cdp.eval("location.pathname")} menus={pub_menus}')
        pub_btn = cdp.eval("[...document.querySelectorAll('button')].filter(b=>b.innerText.trim()==='新建课程').length")
        T('0.2b 未登录课程广场没有「新建课程」按钮', pub_btn == 0, f'btns={pub_btn}')

        cdp.goto(WEB + '/papers')
        cdp.wait("location.pathname === '/login'", timeout=8)
        path0 = cdp.eval('location.pathname')
        search0 = cdp.eval('location.search')
        T('0.3 未登录访问 /papers（需登录页）→ 跳 /login 且带 redirect=/papers', path0 == '/login' and 'redirect' in (search0 or '') and 'papers' in (search0 or ''), f'path={path0} search={search0}')

        # ---------------- 1. 登录页异常 ----------------
        print('\n=== 1. 登录页异常提示 ===', flush=True)
        ui_login(cdp, 'admin', 'wrongpass')
        msg1 = wait_msg(cdp, '账号或密码错误', timeout=8)
        path1 = cdp.eval('location.pathname')
        tok1 = cdp.eval("localStorage.getItem('kxm_token')")
        T('1.1 错误密码：提示「账号或密码错误」且停留在登录页', bool(msg1) and path1 == '/login' and not tok1, f'msg={msg1} path={path1} token={tok1}')
        cdp.shot('01-login-error')
        clear_msgs(cdp)

        set_input(cdp, '学号 / 工号', '')
        set_input(cdp, '请输入密码', '')
        click_btn(cdp, '登录')
        msg2 = wait_msg(cdp, '请输入账号和密码', timeout=6)
        path2 = cdp.eval('location.pathname')
        T('1.2 空账号密码：提示「请输入账号和密码」且不发起登录', bool(msg2) and path2 == '/login', f'msg={msg2}')
        clear_msgs(cdp)

        # ---------------- 2. admin 登录 / 刷新保持 ----------------
        print('\n=== 2. admin 登录与刷新保持 ===', flush=True)
        ui_login(cdp, 'admin', 'admin123')
        landed = cdp.wait("location.pathname === '/papers'", timeout=12)
        tok = cdp.eval("localStorage.getItem('kxm_token')")
        roles = cdp.eval("localStorage.getItem('kxm_roles')")
        header_txt = cdp.eval("document.querySelector('.header')?.innerText || ''") or ''
        T('2.1 admin 正常登录（带 redirect 回原目标页 /papers），token/roles 落地，头部显示管理员', bool(landed) and bool(tok) and 'role_admin' in (roles or '') and '管理员' in header_txt,
          f'path={cdp.eval("location.pathname")} roles={roles}')

        cdp.goto(WEB + '/dashboard')
        ok_admin = wait_dashboard(cdp, '管理员')
        T('2.2 进入工作台 /dashboard：显示「欢迎回来，管理员」', bool(ok_admin), f'path={cdp.eval("location.pathname")}')
        cdp.shot('02-dashboard')

        clear_msgs(cdp)
        cdp.reload()
        ok_reload = wait_dashboard(cdp, '管理员', timeout=15)
        T('2.3 刷新页面后保持登录（仍是 /dashboard 且用户信息重新拉取成功）', bool(ok_reload), f'path={cdp.eval("location.pathname")}')

        # ---------------- 3. Dashboard ----------------
        print('\n=== 3. Dashboard 用户概览 ===', flush=True)
        dash_txt = body_text(cdp)
        T('3.1 工作台展示欢迎语与统计卡（课程数/题库题目/试卷数/知识库任务）',
          ('欢迎回来' in dash_txt and all(k in dash_txt for k in ['课程数', '题库题目', '试卷数', '知识库任务'])),
          f'text={dash_txt[:120]}')
        entries = cdp.eval("[...document.querySelectorAll('.entry .entry-title')].map(e=>e.innerText.trim())") or []
        T('3.2 快捷入口含 课程广场/题库管理/试卷与考试', all(any(k in e for e in entries) for k in ['课程广场', '题库管理', '试卷与考试']),
          f'entries={entries}')
        T('3.3 工作台不再出现「服务连通性 / 自检一次」开发自检页', ('服务连通性' not in dash_txt and '自检一次' not in dash_txt),
          f'hasSelfCheck={"服务连通性" in dash_txt or "自检一次" in dash_txt}')
        jumped = cdp.eval(
            "(()=>{const e=[...document.querySelectorAll('.entry')].find(x=>x.innerText.includes('题库管理'));"
            "if(!e) return ''; e.click(); return 'clicked';})()")
        ok_jump = cdp.wait("location.pathname === '/subjects'", timeout=10)
        T('3.4 点击快捷入口「题库管理」跳转到 /subjects', jumped == 'clicked' and bool(ok_jump), f'path={cdp.eval("location.pathname")}')
        cdp.goto(WEB + '/dashboard')
        cdp.wait("location.pathname === '/dashboard' && document.body.innerText.includes('快捷入口')", timeout=12)
        cdp.shot('03-dashboard-overview')
        # 侧边栏菜单（admin）
        side_menus = cdp.eval("[...document.querySelectorAll('.el-menu-item')].map(e=>e.innerText.trim())") or []
        T('3.5 admin 侧边栏含 工作台/课程广场/题库管理/试卷与考试/成绩', all(any(k in m for m in side_menus) for k in ['工作台', '课程广场', '题库管理', '试卷与考试', '成绩']), f'menus={side_menus}')

        # ---------------- 4. CourseList ----------------
        print('\n=== 4. 课程广场（列表/搜索/空态/异常） ===', flush=True)
        cdp.goto(WEB + '/courses')
        rows_js = "[...document.querySelectorAll('.el-table__body tbody tr')].map(tr=>[...tr.querySelectorAll('td')].map(td=>td.innerText.trim()))"
        cdp.wait(f"({rows_js}).length >= 1 && document.querySelector('.page-title')?.innerText.includes('课程广场')", timeout=12)
        rows = cdp.eval(rows_js) or []
        total_txt = cdp.eval("document.querySelector('.el-pagination__total')?.innerText || ''") or ''
        T('4.1 课程广场列表加载：标题正确、行数≥1、分页显示总数', len(rows) >= 1 and '共' in total_txt, f'rows={len(rows)} total={total_txt}')
        cdp.shot('04-courses')
        first_course = rows[0]
        course_id, course_name = first_course[0], first_course[1]

        set_input(cdp, '按课程名搜索', course_name)
        click_btn(cdp, '查询')
        time.sleep(0.5)
        cdp.wait("document.querySelector('.el-pagination__total')?.innerText.includes('共')", timeout=8)
        time.sleep(0.5)
        rows_s = cdp.eval(rows_js) or []
        T('4.2 按课程名搜索：结果非空且包含该课程', len(rows_s) >= 1 and any(course_name in r[1] for r in rows_s), f'keyword={course_name} rows={len(rows_s)}')

        set_input(cdp, '按课程名搜索', '不存在的课程zzz')
        click_btn(cdp, '查询')
        empty_ok = cdp.wait(
            "(()=>{const e=document.querySelector('.el-table__empty-text'); const rows=document.querySelectorAll('.el-table__body tbody tr').length;"
            "return e && e.innerText.includes('暂无数据') && rows===0 ? e.innerText.trim() : '';})()", timeout=10)
        total_empty = cdp.eval("document.querySelector('.el-pagination__total')?.innerText || ''") or ''
        T('4.3 搜索不存在关键词：空列表态「暂无数据」、0 行、分页总数 0', bool(empty_ok) and '0' in total_empty, f'empty={empty_ok} total={total_empty}')
        cdp.shot('05-courses-empty')

        click_btn(cdp, '重置')
        reset_ok = cdp.wait(f"({rows_js}).length >= 1", timeout=10)
        T('4.4 点击「重置」后列表恢复（原课程回来）', bool(reset_ok), f'rows={len(cdp.eval(rows_js) or [])}')

        # ---------------- 5. CourseDetail ----------------
        print('\n=== 5. 课程详情（正常/空章节/不存在/接口500） ===', flush=True)
        clicked = cdp.eval("(()=>{const tr=document.querySelector('.el-table__body tbody tr'); if(!tr) return false;"
                           "const b=[...tr.querySelectorAll('button')].find(x=>x.innerText.includes('查看')); if(!b) return false; b.click(); return true;})()")
        cdp.wait(f"location.pathname === '/courses/{course_id}'", timeout=10)
        detail_ok = cdp.wait(
            "(()=>{const h2=document.querySelector('.detail h2'); return h2 && h2.innerText.trim() !== '' && document.body.innerText.includes('章节结构') ? h2.innerText.trim() : '';})()",
            timeout=25)
        body_detail = body_text(cdp)
        chapter_form = cdp.eval("(()=>{const s=document.querySelectorAll('.chapter').length; const e=document.querySelector('.el-empty'); return 'chapters='+s+' empty='+(e?e.innerText.trim():'none')})()") or ''
        has_chapter_ui = bool(cdp.eval("document.querySelectorAll('.chapter').length > 0 || !!document.querySelector('.el-empty')"))
        T('5.1 点击「查看」进入课程详情：课程名/教师/章节区渲染（有章节列表或空态）',
          bool(clicked) and bool(detail_ok) and '教师' in body_detail and has_chapter_ui, f'path={cdp.eval("location.pathname")} h2={detail_ok} chapters={chapter_form}')
        cdp.shot('06-course-detail')

        clear_msgs(cdp)
        cdp.goto(WEB + '/courses/999999')
        time.sleep(0.6)
        err_detail = wait_msg(cdp, '课程不存在', timeout=6)
        still_ok = cdp.wait("document.body.innerText.includes('课程详情') && document.body.innerText.includes('无法查看该课程')", timeout=6)
        T('5.2 不存在课程 id=999999：不白屏（仍渲染页面骨架 + 无法查看占位），弹出「课程不存在」提示', bool(still_ok) and bool(err_detail), f'msg={err_detail}')
        cdp.shot('07-course-notfound')
        clear_msgs(cdp)

        # 5.3 章节空态：拦截章节接口返回空数组，验证 el-empty 文案
        cdp.fetch_url_part = '/chapters'
        cdp.fetch_response = (200, {'code': 200, 'msg': '操作成功', 'data': []})
        cdp.fetch_enabled = True
        cdp.send('Fetch.enable', {'patterns': [{'urlPattern': '*chapters*', 'requestStage': 'Request'}]})
        cdp.goto(WEB + f'/courses/{course_id}')
        empty_ch = cdp.wait(
            "(()=>{const e=document.querySelector('.el-empty'); return e && e.innerText.includes('该课程还没有章节') && document.body.innerText.includes('章节结构') ? e.innerText.replace(/\\s+/g,' ').trim() : '';})()",
            timeout=10)
        T('5.3 课程章节为空：显示空态提示「该课程还没有章节，P1 起支持教师编排」', bool(empty_ch), f'{empty_ch}')
        cdp.shot('07b-course-empty-chapters')
        cdp.fetch_enabled = False
        cdp.fetch_response = None
        cdp.send('Fetch.disable')

        # ---------------- 6. 接口 500 注入 ----------------
        print('\n=== 6. 接口 500 注入（/api/course/page） ===', flush=True)
        cdp.fetch_url_part = '/api/course/page'
        cdp.fetch_enabled = True
        cdp.send('Fetch.enable', {'patterns': [{'urlPattern': '*api/course/page*', 'requestStage': 'Request'}]})
        cdp.goto(WEB + '/courses')
        err500 = wait_msg(cdp, '服务暂不可用', timeout=10)
        alive = cdp.wait("!!document.querySelector('.page-title') && document.querySelector('.page-title').innerText.includes('课程广场')", timeout=6)
        rows500 = cdp.eval("document.querySelectorAll('.el-table__body tbody tr').length")
        T('6.1 课程列表接口 500：页面存活不白屏，弹出统一错误提示「服务暂不可用，请稍后重试」，表格为空',
          bool(err500) and bool(alive) and rows500 == 0, f'msg={err500} rows={rows500}')
        cdp.shot('08-courses-500')
        clear_msgs(cdp)

        cdp.fetch_enabled = False
        cdp.send('Fetch.disable')
        cdp.goto(WEB + '/courses')
        recover = cdp.wait(f"({rows_js}).length >= 1", timeout=10)
        T('6.2 解除 500 注入后重新进入课程广场：列表恢复正常', bool(recover), f'rows={len(cdp.eval(rows_js) or [])}')

        # ---------------- 7. 学生角色 ----------------
        print('\n=== 7. 学生角色：菜单/越权/我的成绩/试卷/答题 ===', flush=True)
        cdp.eval('localStorage.clear()')
        cdp.goto(WEB + '/login')
        cdp.wait("!!document.querySelector('.login-card')")
        ui_login(cdp, 'student', 'student123')
        ok_stu = wait_dashboard(cdp, '李同学')
        stu_menus = cdp.eval("[...document.querySelectorAll('.el-menu-item')].map(e=>e.innerText.trim())") or []
        header_stu = cdp.eval("document.querySelector('.header')?.innerText || ''") or ''
        T('7.1 学生登录成功：头部显示李同学/role_student，菜单无「题库管理」',
          bool(ok_stu) and 'role_student' in header_stu and '李同学' in header_stu and any('成绩' in m for m in stu_menus) and not any('题库管理' in m for m in stu_menus),
          f'header={header_stu.replace(chr(10)," ")[:60]} menus={stu_menus}')

        cdp.goto(WEB + '/subjects')
        forb = cdp.wait(
            "(()=>{return location.pathname==='/403' && document.body.innerText.includes('403') && document.body.innerText.includes('当前角色无权访问这个页面') ? true : '';})()",
            timeout=8)
        T('7.2 学生直接访问 /subjects：被路由守卫重定向到 /403 无权页', bool(forb), f'path={cdp.eval("location.pathname")}')
        cdp.shot('09-forbidden')
        click_btn(cdp, '回到工作台')
        back_dash = cdp.wait("location.pathname === '/dashboard'", timeout=8)
        T('7.3 /403 页点击「回到工作台」→ 返回 /dashboard', bool(back_dash))

        cdp.goto(WEB + '/records')
        rec_ok = cdp.wait("document.body.innerText.includes('我的成绩') && document.querySelectorAll('.stat').length === 3 && document.querySelectorAll('.el-table__body tbody tr').length >= 1", timeout=12)
        rec_rows = cdp.eval("[...document.querySelectorAll('.el-table__body tbody tr')].length")
        T('7.4 学生「成绩」页：标题为我的成绩、3 个统计卡片、列表区渲染', bool(rec_ok), f'rows={rec_rows}')
        cdp.shot('10-records-student')

        cdp.reload()
        keep_stu = cdp.wait("location.pathname === '/records' && document.body.innerText.includes('我的成绩')", timeout=12)
        T('7.5 学生刷新 /records 仍保持登录与本页（不跳登录）', bool(keep_stu), f'path={cdp.eval("location.pathname")}')

        cdp.goto(WEB + '/papers')
        papers_ok = cdp.wait(f"({rows_js}).length >= 1 && document.body.innerText.includes('试卷与考试')", timeout=12)
        stu_has_create = cdp.eval("[...document.querySelectorAll('button')].some(b=>b.innerText.includes('新建试卷'))")
        stu_take_btns = cdp.eval("[...document.querySelectorAll('.el-table__body button')].filter(b=>b.innerText.includes('开始答题')).length")
        T('7.6 学生「试卷与考试」：列表加载、无「新建试卷」按钮、有已发布卷的「开始答题」入口',
          bool(papers_ok) and not stu_has_create and stu_take_btns >= 1, f'takeBtns={stu_take_btns}')

        cdp.goto(WEB + '/papers/1/take')
        take_ok = cdp.wait(
            "(()=>{const qs=document.querySelectorAll('.qcard').length; return qs>=1 && document.body.innerText.includes('共 ') ? qs : 0;})()", timeout=15)
        take_head = cdp.eval("document.querySelector('.take-head')?.innerText.replace(/\\s+/g,' ') || ''") or ''
        option_cnt = cdp.eval("document.querySelectorAll('.qcard .el-radio, .qcard .el-checkbox').length")
        T('7.7 学生进入在线答题页 /papers/1/take：题卡加载(≥1)、头部共 N 题、选项渲染', bool(take_ok) and option_cnt >= 1,
          f'qcards={take_ok} options={option_cnt} head={take_head[:70]}')
        cdp.shot('11-exam-take')

        # ---------------- 8. 过期 token ----------------
        print('\n=== 8. token 过期自动跳登录 ===', flush=True)
        exp = expired_token()
        cdp.eval(f"localStorage.setItem('kxm_token', {json.dumps(exp)}); localStorage.setItem('kxm_roles', JSON.stringify(['role_admin']))")
        clear_msgs(cdp)
        cdp.goto(WEB + '/dashboard')
        kicked = cdp.wait("location.pathname === '/login'", timeout=12)
        exp_msg = wait_msg(cdp, '登录已过期', timeout=4)
        tok_after = cdp.eval("localStorage.getItem('kxm_token')")
        roles_after = cdp.eval("localStorage.getItem('kxm_roles')")
        T('8.1 携带过期 token 进工作台：自动清 token 并跳回 /login，提示「登录已过期，请重新登录」且多条并发 401 只提示一次',
          bool(kicked) and bool(exp_msg) and not tok_after and str(exp_msg).count('登录已过期') == 1, f'path={cdp.eval("location.pathname")} token={tok_after} roles={roles_after} msg={exp_msg}')
        cdp.shot('12-token-expired')
        clear_msgs(cdp)

        cdp.goto(WEB + '/papers')
        redir = cdp.wait("location.pathname === '/login'", timeout=8)
        T('8.2 过期被踢后访问 /papers（需登录页）：重新登录前仍被守卫拦回 /login', bool(redir), f'path={cdp.eval("location.pathname")} search={cdp.eval("location.search")}')

        # ---------------- 9. 教师角色 + 其余管理页 ----------------
        print('\n=== 9. 教师角色：题库管理/试卷/成绩管理 + 退出登录 ===', flush=True)
        cdp.goto(WEB + '/login')
        cdp.wait("!!document.querySelector('.login-card')")
        ui_login(cdp, 'teacher', 'teacher123')
        ok_tea = wait_dashboard(cdp, '张老师')
        tea_menus = cdp.eval("[...document.querySelectorAll('.el-menu-item')].map(e=>e.innerText.trim())") or []
        header_tea = cdp.eval("document.querySelector('.header')?.innerText || ''") or ''
        T('9.1 教师登录成功：头部显示张老师/role_teacher，菜单含「题库管理」',
          bool(ok_tea) and 'role_teacher' in header_tea and '张老师' in header_tea and any('题库管理' in m for m in tea_menus), f'menus={tea_menus}')

        cdp.goto(WEB + '/subjects')
        subj_ok = cdp.wait(f"({rows_js}).length >= 1 && document.body.innerText.includes('题库管理')", timeout=12)
        stat_nums = cdp.eval("[...document.querySelectorAll('.stat .num')].map(e=>e.innerText.trim())") or []
        T('9.2 教师「题库管理」：6 个统计卡片 + 题目列表加载', bool(subj_ok) and len(stat_nums) == 6, f'stats={stat_nums}')
        cdp.shot('13-subjects-teacher')

        cdp.goto(WEB + '/papers')
        tea_paper_ok = cdp.wait(f"({rows_js}).length >= 1 && document.body.innerText.includes('试卷与考试')", timeout=12)
        tea_create = cdp.eval("[...document.querySelectorAll('button')].some(b=>b.innerText.includes('新建试卷'))")
        tea_delete = cdp.eval("[...document.querySelectorAll('.el-table__body button')].some(b=>b.innerText.includes('删除'))")
        T('9.3 教师「试卷与考试」：列表加载、有「新建试卷」和「删除」操作', bool(tea_paper_ok) and bool(tea_create) and bool(tea_delete))

        cdp.goto(WEB + '/records')
        tea_rec = cdp.wait("document.body.innerText.includes('成绩管理') && document.body.innerText.includes('答卷总数') && document.querySelectorAll('.el-table__body tbody tr').length >= 1", timeout=12)
        tea_rec_rows = cdp.eval("document.querySelectorAll('.el-table__body tbody tr').length")
        T('9.4 教师「成绩」页：显示成绩管理（全班成绩）统计与列表区', bool(tea_rec), f'rows={tea_rec_rows}')
        cdp.shot('14-records-teacher')

        # 退出登录（Element Plus 下拉默认 hover 触发，用真实鼠标移动/点击验证）
        user_rect = cdp.eval(
            "(()=>{const el=document.querySelector('.header .user'); if(!el) return null; const r=el.getBoundingClientRect();"
            "return {x:r.left+r.width/2, y:r.top+r.height/2};})()")
        logout_item = False
        logout_clicked = False
        if user_rect:
            cdp.send('Input.dispatchMouseEvent', {'type': 'mouseMoved', 'x': user_rect['x'], 'y': user_rect['y'], 'button': 'none'})
            cdp.wait(
                "(()=>{const it=[...document.querySelectorAll('.el-dropdown-menu__item')].find(x=>x.innerText.includes('退出登录'));"
                "if(!it) return false; const r=it.getBoundingClientRect(); return r.width>0 ? true : '';})()", timeout=4)
            item_rect = cdp.eval(
                "(()=>{const it=[...document.querySelectorAll('.el-dropdown-menu__item')].find(x=>x.innerText.includes('退出登录'));"
                "if(!it) return null; const r=it.getBoundingClientRect(); if(r.width<=0) return null;"
                "return {x:r.left+r.width/2, y:r.top+r.height/2};})()")
            if item_rect:
                logout_item = True
                logout_clicked = cdp.eval(
                    "(()=>{const it=[...document.querySelectorAll('.el-dropdown-menu__item')].find(x=>x.innerText.includes('退出登录'));"
                    "if(!it) return false; it.click(); return true;})()")
        time.sleep(0.3)
        cdp.wait("location.pathname === '/login'", timeout=6)
        out_path = cdp.eval('location.pathname')
        out_tok = cdp.eval("localStorage.getItem('kxm_token')")
        T('9.5 悬停右上角用户 → 点击「退出登录」→ 清 token 并回 /login', logout_item and logout_clicked and out_path == '/login' and not out_tok,
          f'hoverMenu={logout_item} clicked={logout_clicked} path={out_path} token={out_tok}')

        # 未捕获 JS 异常
        T('10. 全程无未捕获 JS 运行时异常', len(cdp.js_errors) == 0, f'errors={cdp.js_errors[:3]}')
    except Exception as e:
        T('脚本执行异常', False, f'{type(e).__name__}: {e}')
    finally:
        if cdp:
            try:
                cdp.ws.close()
            except Exception:
                pass
        try:
            proc.terminate()
            proc.wait(timeout=5)
        except Exception:
            proc.kill()
        shutil.rmtree(profile, ignore_errors=True)

    print(f'\n===== P1-3 前端页面: PASS={PASS} FAIL={FAIL} =====', flush=True)
    if FAILED:
        print('FAILED: ' + ' ; '.join(FAILED), flush=True)
    sys.exit(1 if FAIL else 0)


if __name__ == '__main__':
    main()