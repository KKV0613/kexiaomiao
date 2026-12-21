import { defineStore } from 'pinia'
import { fetchMe, fetchMenus, login as apiLogin, type MenuNode, type UserInfo } from '@/api'

function readRoles(): string[] {
  try {
    const raw = localStorage.getItem('kxm_roles')
    return raw ? (JSON.parse(raw) as string[]) : []
  } catch {
    return []
  }
}

let inflightProfile: Promise<void> | null = null

export const useUserStore = defineStore('user', {
  state: () => ({
    token: localStorage.getItem('kxm_token') || '',
    user: null as UserInfo | null,
    roles: readRoles(),
    menus: [] as MenuNode[],
    loaded: false
  }),
  getters: {
    isLoggedIn: (state) => !!state.token,
    displayName: (state) => state.user?.name || state.user?.username || '未登录',
    hasRole: (state) => (role: string | string[]) => {
      const need = Array.isArray(role) ? role : [role]
      return state.roles.some((r) => need.includes(r))
    },
    isAdmin: (state) => state.roles.includes('role_admin'),
    isTeacher: (state) => state.roles.includes('role_teacher'),
    isStudent: (state) => state.roles.includes('role_student'),
    /** 当前登录用户 id（课程归属判定用；未登录 / 未加载时为 0） */
    userId: (state) => Number(state.user?.id || 0),
    /** 课程建设：管理员与教师可新建课程（教师只能改自己的课程，由后端归属校验） */
    canManageCourse: (state) =>
      state.roles.includes('role_admin') || state.roles.includes('role_teacher'),
    /** 题库维护 / 组卷发布 / 成绩管理：管理员与教师 */
    canManageExam: (state) =>
      state.roles.includes('role_admin') || state.roles.includes('role_teacher'),
    /** 参加考试：仅学生（管理员与教师不参与作答） */
    canTakeExam: (state) => state.roles.includes('role_student')
  },
  actions: {
    setRoles(roles: string[]) {
      this.roles = roles || []
      localStorage.setItem('kxm_roles', JSON.stringify(this.roles))
    },
    async login(username: string, password: string) {
      const res = await apiLogin({ username, password })
      const payload = res.data.data
      this.token = payload.token
      this.user = payload.user
      this.setRoles(payload.roles || [])
      localStorage.setItem('kxm_token', payload.token)
      this.loaded = false
      return payload
    },
    async loadProfile() {
      if (!this.token) return
      if (this.loaded) return
      // Layout 与工作台会同时触发加载，这里复用同一个请求，避免重复拉 /auth/me 与菜单
      if (inflightProfile) return inflightProfile
      inflightProfile = (async () => {
        try {
          const [me, menus] = await Promise.all([fetchMe(), fetchMenus()])
          this.user = me.data.data
          this.menus = menus.data.data || []
          if (this.user?.roles?.length) {
            this.setRoles(this.user.roles)
          }
          this.loaded = true
        } catch {
          // 401 已由 request 拦截器统一清 token 并跳转登录；其它错误不产生未捕获 Promise 拒绝，下次进入页面会重试
          if (!localStorage.getItem('kxm_token')) {
            this.token = ''
            this.user = null
            this.roles = []
            this.menus = []
            this.loaded = false
          }
        } finally {
          inflightProfile = null
        }
      })()
      return inflightProfile
    },
    logout() {
      this.token = ''
      this.user = null
      this.roles = []
      this.menus = []
      this.loaded = false
      localStorage.removeItem('kxm_token')
      localStorage.removeItem('kxm_roles')
      // A4：退出登录时清空本机「问小喵」会话，避免下一位使用者看到上一位的提问记录
      try {
        const keys: string[] = []
        for (let i = 0; i < localStorage.length; i += 1) {
          const key = localStorage.key(i)
          if (key && key.startsWith('kxm_qa_sessions_v1_u')) keys.push(key)
        }
        keys.forEach((key) => localStorage.removeItem(key))
      } catch {
        /* 本地存储不可用时忽略 */
      }
    }
  }
})