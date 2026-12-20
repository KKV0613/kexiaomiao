<template>
  <el-container class="layout">
    <el-aside width="220px" class="aside">
      <div class="brand">
        <div class="logo">课</div>
        <span>课小喵</span>
      </div>
      <el-menu :default-active="active" router class="menu">
        <el-menu-item v-for="m in menus" :key="m.path" :index="m.path">
          <el-icon><component :is="m.icon" /></el-icon>
          <span>{{ m.title }}{{ m.path === '/messages' && unread > 0 ? `（${unread}）` : '' }}</span>
        </el-menu-item>
      </el-menu>
      <div class="aside-foot">v0.2 · 角色权限 · Spring Cloud + Vue3</div>
    </el-aside>

    <el-container>
      <el-header class="header">
        <div class="header-left">
          <span class="env">dev</span>
          <el-tag size="small" :type="roleTagType" effect="dark">{{ roleLabel }}</el-tag>
          <span class="hint">{{ roleHint }}</span>
        </div>
        <div class="header-right">
          <template v-if="userStore.isLoggedIn">
            <el-tag v-for="r in userStore.roles" :key="r" size="small" type="info" class="role">{{ r }}</el-tag>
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

      <el-main class="main">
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
import { DataBoard, Notebook, Collection, Document, Medal, Upload, User, Bell, School, Calendar, Reading } from '@element-plus/icons-vue'
import { ElMessage } from 'element-plus'
import { fetchUnreadCount, changePassword } from '@/api'
import { useUserStore } from '@/stores/user'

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
  { path: '/classes', title: '班级', icon: User, roles: ['role_admin', 'role_teacher', 'role_student'] },
  { path: '/subjects', title: '题库管理', icon: Collection, roles: ['role_admin', 'role_teacher'] },
  { path: '/kb-tasks', title: '知识库任务', icon: Upload, roles: ['role_admin', 'role_teacher'] },
  { path: '/papers', title: '试卷与考试', icon: Document },
  { path: '/records', title: '成绩', icon: Medal },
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
watch(() => route.path, refreshUnread)
// 消息页标已读后通知这里即时刷新角标
window.addEventListener('kxm-unread-changed', refreshUnread)

const roleLabel = computed(() => {
  if (!userStore.isLoggedIn) return '访客'
  if (userStore.isAdmin) return '管理员'
  if (userStore.isTeacher) return '教师'
  if (userStore.isStudent) return '学生'
  return '未分配角色'
})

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
  if (userStore.isAdmin) return '全部权限：用户/课程/题库/组卷/成绩'
  if (userStore.isTeacher) return '课程建设 · 题库维护 · 组卷发布 · 全班成绩'
  if (userStore.isStudent) return '在线考试 · 我的成绩与复盘'
  return '请联系管理员分配角色'
})

onMounted(() => {
  if (userStore.isLoggedIn) {
    userStore.loadProfile()
    refreshUnread()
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
}

.aside {
  background: #0f172a;
  color: #cbd5e1;
  display: flex;
  flex-direction: column;
}

.brand {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 18px 20px;
  font-weight: 600;
  color: #fff;
}

.logo {
  width: 30px;
  height: 30px;
  border-radius: 9px;
  background: linear-gradient(135deg, #6366f1, #22d3ee);
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 15px;
}

.menu {
  border-right: none;
  background: transparent;
  --el-menu-bg-color: transparent;
  --el-menu-text-color: #cbd5e1;
  --el-menu-hover-bg-color: rgba(99, 102, 241, 0.16);
  --el-menu-active-color: #fff;
}

.aside-foot {
  margin-top: auto;
  padding: 14px 20px;
  font-size: 11px;
  color: #64748b;
}

.header {
  background: #fff;
  display: flex;
  align-items: center;
  justify-content: space-between;
  border-bottom: 1px solid #e5e7eb;
}

.header-left {
  display: flex;
  align-items: center;
  gap: 10px;
}

.env {
  background: #dcfce7;
  color: #15803d;
  font-size: 11px;
  padding: 2px 8px;
  border-radius: 999px;
}

.hint {
  font-size: 12px;
  color: #94a3b8;
}

.header-right {
  display: flex;
  align-items: center;
  gap: 10px;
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
}

.name {
  font-size: 13px;
  color: #334155;
}

.main {
  padding: 20px;
}

.identity {
  font-size: 12px;
  color: #475569;
  background: #f1f5f9;
  padding: 2px 9px;
  border-radius: 999px;
  white-space: nowrap;
}
</style>