<template>
  <el-container class="layout" :class="{ 'is-immersive': immersive }">
    <el-aside v-if="!immersive" width="220px" class="aside">
      <div class="brand">
        <CatArt variant="seal" :size="40" />
        <div class="brand-copy">
          <span class="brand-name">课小喵</span>
          <span class="brand-sub">猫学者的书斋</span>
        </div>
      </div>
      <div class="menu-caption"><span>书斋目录</span></div>
      <el-menu :default-active="active" router class="menu">
        <el-menu-item v-for="m in menus" :key="m.path" :index="m.path">
          <el-icon><component :is="m.icon" /></el-icon>
          <span class="menu-label">
            {{ m.title }}{{ m.path === '/messages' && unread > 0 ? `（${unread}）` : '' }}
            <!-- 学生端：有新发布到自己班级的试卷时在「试卷与考试」旁显示小红点，进入该页后清除 -->
            <span v-if="m.path === '/papers' && paperDot" class="red-dot" title="有新试卷" />
            <!-- 学生端：有新发布的成绩时在「成绩」旁显示小红点，进入该页后清除 -->
            <span v-if="m.path === '/records' && scoreDot" class="red-dot" title="有新发布的成绩" />
          </span>
        </el-menu-item>
      </el-menu>
      <div class="aside-foot">
        <div class="foot-scene">
          <CatArt variant="study" :size="166" class="aside-cat" />
        </div>
        <p class="foot-quote">慢一点，也是在往前走。</p>
        <p class="foot-ver">课小喵 v0.2 · Spring Cloud + Vue3</p>
      </div>
    </el-aside>

    <el-container>
      <el-header v-if="!immersive" class="header">
        <div class="header-left">
          <span class="env">dev</span>
          <el-tag size="small" :type="roleTagType" effect="dark">{{ roleLabel }}</el-tag>
          <span class="hint">{{ roleHint }}</span>
        </div>
        <div class="header-right">
          <template v-if="userStore.isLoggedIn">
            <el-tag v-for="r in userStore.roles" :key="r" size="small" type="info" class="role">{{ roleName(r) }}</el-tag>
            <el-dropdown @command="onCommand">
              <span class="user">
                <el-avatar :size="28">{{ userStore.displayName.slice(0, 1) }}</el-avatar>
                <span class="name">{{ userStore.displayName }}</span>
                <span v-if="identityText" class="identity" :title="identityText">{{ identityText }}</span>
              </span>
              <template #dropdown>
                <el-dropdown-menu>
                  <el-dropdown-item command="password">修改密码</el-dropdown-item>
                  <el-dropdown-item command="logout">退出登录</el-dropdown-item>
                </el-dropdown-menu>
              </template>
            </el-dropdown>
          </template>
          <el-button v-else type="primary" size="small" @click="router.push('/login')">登录</el-button>
        </div>
      </el-header>

      <el-main class="main" :class="{ 'main-immersive': immersive }">
        <router-view />
      </el-main>
    </el-container>

    <el-dialog v-model="pwdVisible" title="修改密码" width="400px">
      <el-form label-position="top">
        <el-form-item label="原密码">
          <el-input v-model="pwdForm.oldPassword" type="password" show-password placeholder="请输入原密码" />
        </el-form-item>
        <el-form-item label="新密码（6-32 位）">
          <el-input v-model="pwdForm.newPassword" type="password" show-password placeholder="请输入新密码" />
        </el-form-item>
        <el-form-item label="确认新密码">
          <el-input v-model="pwdForm.confirm" type="password" show-password placeholder="请再次输入新密码" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="pwdVisible = false">取消</el-button>
        <el-button type="primary" :loading="pwdLoading" @click="submitPwd">确定</el-button>
      </template>
    </el-dialog>
  </el-container>
</template>

<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { DataBoard, Notebook, Collection, Document, Medal, Upload, User, Bell, School, Calendar, Reading, ChatDotRound } from '@element-plus/icons-vue'
import { ElMessage } from 'element-plus'
import { fetchUnreadCount, fetchPapers, fetchMyRecords, changePassword } from '@/api'
import { useUserStore } from '@/stores/user'
import CatArt from '@/components/CatArt.vue'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()

interface NavItem {
  path: string
  title: string
  icon: any
  roles?: string[]
}

/** 菜单按角色裁剪：学生看不到题库管理；教师看不到"我的成绩"入口（教师进"成绩管理"） */
const ALL_NAV: NavItem[] = [
  { path: '/dashboard', title: '工作台', icon: DataBoard },
  { path: '/admin/edu', title: '教务管理', icon: School, roles: ['role_admin'] },
  { path: '/timetable', title: '我的课表', icon: Calendar, roles: ['role_student'] },
  { path: '/teaching', title: '我的授课', icon: Reading, roles: ['role_teacher'] },
  { path: '/courses', title: '课程广场', icon: Notebook },
  { path: '/qa', title: '问小喵', icon: ChatDotRound, roles: ['role_teacher', 'role_student'] },
  { path: '/classes', title: '班级', icon: User, roles: ['role_admin', 'role_teacher', 'role_student'] },
  { path: '/subjects', title: '题库管理', icon: Collection, roles: ['role_admin', 'role_teacher'] },
  { path: '/kb-tasks', title: '知识库任务', icon: Upload, roles: ['role_admin', 'role_teacher'] },
  { path: '/papers', title: '试卷与考试', icon: Document, roles: ['role_teacher', 'role_student'] },
  { path: '/records', title: '成绩', icon: Medal, roles: ['role_teacher', 'role_student'] },
  { path: '/messages', title: '消息', icon: Bell }
]

const menus = computed(() => {
  // 未登录访客：只开放课程广场（任务书「公开信息浏览」），其余页面需登录
  if (!userStore.isLoggedIn) return ALL_NAV.filter((m) => m.path === '/courses')
  return ALL_NAV.filter((m) => {
    if (!m.roles) return true
    if (userStore.roles.length === 0) return true
    return userStore.roles.some((r) => m.roles!.includes(r))
  })
})

const active = computed(() => {
  if (route.path.startsWith('/courses')) return '/courses'
  if (route.path.startsWith('/papers')) return '/papers'
  return route.path
})

/** 沉浸式考场（/papers/:id/take）：隐藏侧边栏与顶栏，只显示答题界面 */
const immersive = computed(() => !!route.meta.immersive)

// 修改密码（所有登录角色可用）
const pwdVisible = ref(false)
const pwdLoading = ref(false)
const pwdForm = ref({ oldPassword: '', newPassword: '', confirm: '' })
async function submitPwd() {
  if (!pwdForm.value.oldPassword || !pwdForm.value.newPassword) {
    ElMessage.warning('请填写原密码和新密码')
    return
  }
  if (pwdForm.value.newPassword.length < 6) {
    ElMessage.warning('新密码至少 6 位')
    return
  }
  if (pwdForm.value.newPassword !== pwdForm.value.confirm) {
    ElMessage.warning('两次输入的新密码不一致')
    return
  }
  pwdLoading.value = true
  try {
    await changePassword(pwdForm.value.oldPassword, pwdForm.value.newPassword)
    ElMessage.success('密码修改成功')
    pwdVisible.value = false
    pwdForm.value = { oldPassword: '', newPassword: '', confirm: '' }
  } catch (e) {
    // 错误提示已由拦截器处理
  } finally {
    pwdLoading.value = false
  }
}

/** 站内消息未读数（A2）：顶栏菜单「消息（N）」；进页面/切路由时刷新 */
const unread = ref(0)
async function refreshUnread() {
  if (!userStore.isLoggedIn) {
    unread.value = 0
    return
  }
  try {
    const res = await fetchUnreadCount()
    unread.value = res.data.data?.count || 0
  } catch {
    /* 忽略：未读数失败不影响页面 */
  }
}

/**
 * 学生端「试卷与考试」新试卷小红点：
 * 拉一次当前可见试卷（已发布 + 绑定本班），与 localStorage 里该学生“已见过的试卷 id 集合”对比，
 * 有新增就亮红点；进入 /papers 页面时把当前列表记为已见并清掉红点。纯前端实现，不改后端接口。
 */
const paperDot = ref(false)
const PAPER_SEEN_PREFIX = 'kxm_seen_papers_'

async function refreshPaperDot() {
  if (!userStore.isLoggedIn || !userStore.isStudent) {
    paperDot.value = false
    return
  }
  try {
    if (!userStore.userId) {
      await userStore.loadProfile().catch(() => {})
    }
    const res = await fetchPapers({ pageNum: 1, pageSize: 100 })
    const ids: number[] = (res.data.data?.list || []).map((p: any) => Number(p.id))
    const key = PAPER_SEEN_PREFIX + (userStore.userId || 'me')
    const onPapersPage = route.path.startsWith('/papers')
    const raw = localStorage.getItem(key)
    if (raw == null || onPapersPage) {
      // 首次使用（或正停留在试卷页）：当前列表记为已见，不弹红点
      localStorage.setItem(key, JSON.stringify(ids))
      paperDot.value = false
      return
    }
    let seen: number[] = []
    try {
      seen = JSON.parse(raw) || []
    } catch {
      seen = []
    }
    const seenSet = new Set(seen.map(Number))
    paperDot.value = ids.some((id) => !seenSet.has(id))
  } catch {
    /* 忽略：红点失败不影响页面 */
  }
}

/**
 * 学生端「成绩」新发布成绩小红点：
 * 「我的成绩」接口只返回已发布成绩，与 localStorage 里已见过的答卷 id 对比；
 * 有新成绩就亮红点，进入 /records 后记为已见并清除。
 */
const scoreDot = ref(false)
const SCORE_SEEN_PREFIX = 'kxm_seen_scores_'

async function refreshScoreDot() {
  if (!userStore.isLoggedIn || !userStore.isStudent) {
    scoreDot.value = false
    return
  }
  try {
    if (!userStore.userId) {
      await userStore.loadProfile().catch(() => {})
    }
    const res = await fetchMyRecords()
    const ids: number[] = (res.data.data || []).map((r: any) => Number(r.recordId)).filter((n) => !Number.isNaN(n))
    const key = SCORE_SEEN_PREFIX + (userStore.userId || 'me')
    const onRecordsPage = route.path.startsWith('/records')
    const raw = localStorage.getItem(key)
    if (raw == null || onRecordsPage) {
      localStorage.setItem(key, JSON.stringify(ids))
      scoreDot.value = false
      return
    }
    let seen: number[] = []
    try {
      seen = JSON.parse(raw) || []
    } catch {
      seen = []
    }
    const seenSet = new Set(seen.map(Number))
    scoreDot.value = ids.some((id) => !seenSet.has(id))
  } catch {
    /* 忽略：红点失败不影响页面 */
  }
}

watch(() => route.path, () => {
  refreshUnread()
  refreshPaperDot()
  refreshScoreDot()
})
// 切回标签页时补查一次（教师刚发布完试卷/成绩，学生页面不用整页刷新也能亮红点）
function onWindowFocus() {
  refreshUnread()
  refreshPaperDot()
  refreshScoreDot()
}
window.addEventListener('focus', onWindowFocus)
// 消息页标已读后通知这里即时刷新角标
window.addEventListener('kxm-unread-changed', refreshUnread)

const roleLabel = computed(() => {
  if (!userStore.isLoggedIn) return '访客'
  if (userStore.isAdmin) return '管理员'
  if (userStore.isTeacher) return '教师'
  if (userStore.isStudent) return '学生'
  return '未分配角色'
})

/** 顶栏角色券：把内部角色码翻成中文 */
const ROLE_NAMES: Record<string, string> = {
  role_admin: '管理员',
  role_teacher: '教师',
  role_student: '学生'
}
function roleName(r: string) {
  return ROLE_NAMES[r] || r
}

const roleTagType = computed(() =>
  !userStore.isLoggedIn ? 'info' : userStore.isAdmin ? 'danger' : userStore.isTeacher ? 'warning' : 'success'
)

/** R1.5 学籍：学生顶栏显示「行政班 · 专业」；未分班明确提示；教师/管理员不显示 */
const identityText = computed(() => {
  if (!userStore.isLoggedIn || !userStore.isStudent) return ''
  const u = userStore.user
  if (!u?.cohortId) return '未分班'
  return [u.cohortName, u.major].filter(Boolean).join(' · ')
})

const roleHint = computed(() => {
  if (!userStore.isLoggedIn) return '未登录：可浏览课程广场与课程简介，加入课程、测验与提问需先登录'
  if (userStore.isAdmin) return '平台运营：用户 / 课程 / 题库 / 知识库'
  if (userStore.isTeacher) return '课程建设 · 题库维护 · 组卷发布 · 问小喵答疑'
  if (userStore.isStudent) return '问小喵答疑 · 在线考试 · 我的成绩与复盘'
  return '请联系管理员分配角色'
})

onMounted(async () => {
  if (userStore.isLoggedIn) {
    await userStore.loadProfile().catch(() => {})
    refreshUnread()
    refreshPaperDot()
    refreshScoreDot()
  }
})

function onCommand(cmd: string) {
  if (cmd === 'logout') {
    userStore.logout()
    router.replace('/login')
  } else if (cmd === 'password') {
    pwdVisible.value = true
  }
}
</script>

<style scoped>
.layout {
  height: 100%;
  background: transparent;
}

.aside {
  position: relative;
  background:
    radial-gradient(120% 55% at 0% 0%, rgba(169, 136, 84, 0.16) 0%, rgba(169, 136, 84, 0) 60%),
    linear-gradient(180deg, #263f35 0%, #1e332b 55%, #182a23 100%);
  color: #cfd9d2;
  display: flex;
  flex-direction: column;
  border-right: 1px solid rgba(169, 136, 84, 0.45);
  box-shadow: 4px 0 24px -14px rgba(20, 30, 25, 0.6);
  overflow: hidden;
}

.aside::after {
  content: '';
  position: absolute;
  top: 0;
  bottom: 0;
  right: 5px;
  width: 1px;
  background: rgba(201, 180, 140, 0.18);
  pointer-events: none;
}

.brand {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 22px 18px 16px;
  border-bottom: 1px solid rgba(169, 136, 84, 0.26);
}

.brand-copy {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.brand-name {
  font-family: var(--kx-serif);
  font-size: 21px;
  font-weight: 700;
  letter-spacing: 0.14em;
  color: #f6efe0;
  line-height: 1.2;
  white-space: nowrap;
}

.brand-sub {
  font-family: var(--kx-serif);
  font-size: 10.5px;
  letter-spacing: 0.3em;
  color: #c9b48c;
  white-space: nowrap;
}

.menu-caption {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 16px 22px 6px;
  font-family: var(--kx-serif);
  font-size: 11px;
  letter-spacing: 0.32em;
  color: rgba(201, 180, 140, 0.78);
}

.menu-caption::after {
  content: '';
  flex: 1;
  height: 1px;
  background: rgba(169, 136, 84, 0.3);
}

.menu {
  border-right: none;
  background: transparent;
  padding: 2px 10px 8px;
  overflow-y: auto;
  --el-menu-bg-color: transparent;
  --el-menu-text-color: #cfd9d2;
  --el-menu-hover-bg-color: rgba(246, 239, 224, 0.08);
  --el-menu-active-color: #22382f;
  --el-menu-border-color: transparent;
}

.menu :deep(.el-menu-item) {
  height: 43px;
  line-height: 43px;
  margin: 3px 0;
  padding: 0 13px !important;
  border-radius: 9px;
  font-family: var(--kx-serif);
  font-size: 14.5px;
  font-weight: 500;
  letter-spacing: 0.06em;
  color: #cfd9d2;
  transition: background-color 0.18s ease, color 0.18s ease, box-shadow 0.18s ease;
}

.menu :deep(.el-menu-item .el-icon) {
  color: #9db1a4;
  font-size: 17px;
  transition: color 0.18s ease;
}

.menu :deep(.el-menu-item:hover) {
  background: rgba(246, 239, 224, 0.09);
  color: #f6efe0;
}

.menu :deep(.el-menu-item:hover .el-icon) {
  color: #e9dfc9;
}

.menu :deep(.el-menu-item.is-active) {
  background: #f3ecdb;
  color: #22382f;
  font-weight: 700;
  box-shadow:
    inset 0 0 0 1px rgba(169, 136, 84, 0.4),
    0 2px 0 rgba(9, 18, 14, 0.35),
    0 10px 18px -12px rgba(0, 0, 0, 0.55);
}

.menu :deep(.el-menu-item.is-active .el-icon) {
  color: #7a3038;
}

.menu-label {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  flex: 1;
  min-width: 0;
}

.menu :deep(.el-menu-item.is-active .menu-label)::after {
  content: '';
  width: 5px;
  height: 5px;
  margin-left: auto;
  background: #a98854;
  transform: rotate(45deg);
  border-radius: 0.5px;
  flex-shrink: 0;
}

.red-dot {
  display: inline-block;
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: #b23b3b;
  box-shadow: 0 0 0 2px rgba(178, 59, 59, 0.22);
}

.aside-foot {
  margin-top: auto;
  padding: 10px 12px 14px;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 3px;
  text-align: center;
  border-top: 1px solid rgba(169, 136, 84, 0.22);
  background: linear-gradient(180deg, rgba(0, 0, 0, 0) 0%, rgba(0, 0, 0, 0.16) 100%);
}

.foot-scene {
  display: flex;
  justify-content: center;
  margin-bottom: 2px;
  animation: foot-float 6s ease-in-out infinite;
}

.aside-cat {
  opacity: 0.97;
}

@keyframes foot-float {
  0%, 100% { transform: translateY(0); }
  50% { transform: translateY(-3px); }
}

@media (prefers-reduced-motion: reduce) {
  .foot-scene { animation: none; }
}

.foot-quote {
  margin: 0;
  font-family: var(--kx-serif);
  font-size: 12.5px;
  letter-spacing: 0.14em;
  color: #d8cdb6;
}

.foot-ver {
  margin: 0;
  font-size: 10.5px;
  letter-spacing: 0.05em;
  color: rgba(201, 180, 140, 0.55);
}

.header {
  height: 60px;
  background: rgba(251, 248, 240, 0.94);
  backdrop-filter: blur(6px);
  display: flex;
  align-items: center;
  justify-content: space-between;
  border-bottom: 1px solid #d8cfbc;
  box-shadow: 0 3px 0 -2px rgba(169, 136, 84, 0.22);
  padding: 0 28px;
  position: relative;
  z-index: 5;
}

.header-left {
  display: flex;
  align-items: center;
  gap: 12px;
  min-width: 0;
}

.env {
  background: transparent;
  color: #7a3038;
  border: 1px solid rgba(122, 48, 56, 0.45);
  font-family: var(--kx-serif);
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.14em;
  text-transform: uppercase;
  padding: 1px 8px;
  border-radius: 3px;
  line-height: 1.5;
}

.hint {
  font-family: var(--kx-serif);
  font-size: 12.5px;
  letter-spacing: 0.03em;
  color: #7c7c6f;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.header-right {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-shrink: 0;
}

.role {
  margin-right: 2px;
}

.user {
  display: flex;
  align-items: center;
  gap: 8px;
  cursor: pointer;
  outline: none;
  padding: 4px 9px 4px 5px;
  border-radius: 999px;
  transition: background-color 0.18s ease;
}

.user:hover {
  background: #f0eadc;
}

.user :deep(.el-avatar) {
  background: #2f4a3f;
  color: #f6efe0;
  font-family: var(--kx-serif);
  font-weight: 700;
  border: 1px solid #a98854;
  box-shadow: 0 0 0 2px #fbf8f0, 0 0 0 3px rgba(169, 136, 84, 0.45);
}

.name {
  font-family: var(--kx-serif);
  font-size: 14px;
  font-weight: 600;
  color: #2c3830;
}

.identity {
  font-size: 11.5px;
  color: #5f645b;
  background: #f0eadc;
  border: 1px solid #e0d7c4;
  padding: 1px 9px;
  border-radius: 999px;
  white-space: nowrap;
}

.main {
  padding: 24px 28px 36px;
  background-color: transparent;
  background-image:
    linear-gradient(90deg, transparent 0, transparent 42px, rgba(122, 48, 56, 0.06) 42px, rgba(122, 48, 56, 0.06) 43px, transparent 43px),
    repeating-linear-gradient(180deg, transparent 0, transparent 35px, rgba(47, 74, 63, 0.035) 35px, rgba(47, 74, 63, 0.035) 36px);
  background-attachment: local;
}

.main-immersive {
  padding: 0;
  background-image: none;
  background-color: #f4efe4;
  min-height: 100vh;
}

@media (max-width: 1100px) {
  .main {
    padding: 18px 18px 28px;
  }
  .hint {
    display: none;
  }
}
</style>