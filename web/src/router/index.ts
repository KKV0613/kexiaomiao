import { createRouter, createWebHistory } from 'vue-router'
import { ElMessage } from 'element-plus'
import { examLocked, examLockPath } from '@/utils/examLock'

/** 角色编码：role_admin 管理员 / role_teacher 教师 / role_student 学生 */
const ADMIN = 'role_admin'
const TEACHER = 'role_teacher'
const STUDENT = 'role_student'

function roles(): string[] {
  try {
    const raw = localStorage.getItem('kxm_roles')
    return raw ? (JSON.parse(raw) as string[]) : []
  } catch {
    return []
  }
}

const router = createRouter({
  history: createWebHistory(),
  routes: [
    {
      path: '/login',
      name: 'login',
      component: () => import('@/views/Login.vue'),
      meta: { public: true }
    },
    {
      path: '/',
      component: () => import('@/views/Layout.vue'),
      redirect: '/dashboard',
      children: [
        {
          path: 'dashboard',
          name: 'dashboard',
          component: () => import('@/views/Dashboard.vue'),
          meta: { title: '工作台' }
        },
        {
          // 公开浏览：未登录也能看课程广场（A1/F8 任务书「公开信息浏览」）
          path: 'courses',
          name: 'courses',
          component: () => import('@/views/CourseList.vue'),
          meta: { title: '课程广场', public: true }
        },
        {
          path: 'courses/:id',
          name: 'course-detail',
          component: () => import('@/views/CourseDetail.vue'),
          meta: { title: '课程详情', public: true }
        },
        {
          // A4：问小喵 RAG 问答（课程内课件检索 + 引用出处）
          path: 'qa',
          name: 'qa',
          component: () => import('@/views/CourseQa.vue'),
          meta: { title: '问小喵', roles: [TEACHER, STUDENT] }
        },
        {
          // A2/F8：班级（教师建班出码 / 学生凭码入班）
          path: 'classes',
          name: 'classes',
          component: () => import('@/views/Classes.vue'),
          meta: { title: '班级' }
        },
        {
          // A2/F8：站内消息（只看自己的）
          path: 'messages',
          name: 'messages',
          component: () => import('@/views/Messages.vue'),
          meta: { title: '消息' }
        },
        {
          // 题库维护：仅管理员与教师
          path: 'subjects',
          name: 'subjects',
          component: () => import('@/views/SubjectBank.vue'),
          meta: { title: '题库管理', roles: [ADMIN, TEACHER] }
        },
        {
          // 知识库任务监控：解析失败重试的运维入口，仅管理员与教师
          path: 'kb-tasks',
          name: 'kb-tasks',
          component: () => import('@/views/KbTaskMonitor.vue'),
          meta: { title: '知识库任务', roles: [ADMIN, TEACHER] }
        },
        {
          path: 'papers',
          name: 'papers',
          component: () => import('@/views/PaperList.vue'),
          meta: { title: '试卷与考试', roles: [TEACHER, STUDENT] }
        },
        {
          // 参加考试：仅学生（教师不参加自己出的卷，管理员只做后台管理）
          path: 'papers/:id/take',
          name: 'paper-take',
          component: () => import('@/views/ExamTake.vue'),
          meta: { title: '在线答题', roles: [STUDENT], immersive: true }
        },
        {
          path: 'records',
          name: 'records',
          component: () => import('@/views/MyRecords.vue'),
          meta: { title: '成绩', roles: [TEACHER, STUDENT] }
        },
        {
          // R2 学生：我的课表（按行政班）+ 一键加入本班教学班
          path: 'timetable',
          name: 'timetable',
          component: () => import('@/views/Timetable.vue'),
          meta: { title: '我的课表', roles: [STUDENT] }
        },
        {
          // R2 教师：我的授课（开班 / 邀请码 / 成员）
          path: 'teaching',
          name: 'teaching',
          component: () => import('@/views/MyTeaching.vue'),
          meta: { title: '我的授课', roles: [TEACHER] }
        },
        {
          // R1 教务基础：行政班 / 学生分班 / 排课，仅管理员
          path: 'admin/edu',
          name: 'admin-edu',
          component: () => import('@/views/EduAdmin.vue'),
          meta: { title: '教务管理', roles: [ADMIN] }
        },
        {
          path: '403',
          name: 'forbidden',
          component: () => import('@/views/Forbidden.vue'),
          meta: { title: '无权访问' }
        }
      ]
    },
    { path: '/:pathMatch(.*)*', redirect: '/dashboard' }
  ]
})

router.beforeEach((to) => {
  // 沉浸式考场：作答中拦截一切离开跳转（只有交卷成功才解锁）
  if (examLocked.value && to.path !== examLockPath.value) {
    ElMessage.warning('考试进行中，交卷后才能离开')
    return { path: examLockPath.value, replace: true }
  }
  const token = localStorage.getItem('kxm_token')
  if (!to.meta.public && !token) {
    return { path: '/login', query: { redirect: to.fullPath } }
  }
  if (to.path === '/login' && token) {
    return { path: '/dashboard' }
  }
  const need = to.meta.roles as string[] | undefined
  if (need && need.length) {
    const mine = roles()
    const pass = mine.length === 0 ? true : mine.some((r) => need.includes(r))
    if (!pass) return { path: '/403' }
  }
  return true
})

export default router