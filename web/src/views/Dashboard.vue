<template>
  <div>
    <div class="page-card">
      <h2 class="page-title">欢迎回来，{{ userStore.displayName }}</h2>
      <p class="page-desc">{{ roleDesc }}</p>

      <el-row :gutter="14" class="stat-row">
        <el-col v-for="s in statCards" :key="s.label" :span="6">
          <div class="stat" @click="router.push(s.to)">
            <div class="num">{{ s.value }}</div>
            <div class="lbl">{{ s.label }}</div>
          </div>
        </el-col>
      </el-row>
    </div>

    <!-- R1.5 学籍：学生登录后看到自己所属行政班 / 专业 / 年级 / 学院 -->
    <div v-if="userStore.isLoggedIn && userStore.isStudent" class="page-card" style="margin-top: 16px">
      <h3 class="page-title">我的学籍</h3>
      <p class="page-desc">由学校教务统一分配；信息有误请联系管理员在「教务管理」中修改。</p>
      <el-descriptions :column="3" border>
        <el-descriptions-item label="姓名">{{ userStore.user?.name || '-' }}</el-descriptions-item>
        <el-descriptions-item label="身份">学生</el-descriptions-item>
        <el-descriptions-item label="行政班">
          <template v-if="userStore.user?.cohortId">{{ userStore.user?.cohortName }}</template>
          <el-tag v-else type="warning" size="small">未分班</el-tag>
        </el-descriptions-item>
        <el-descriptions-item label="年级">{{ userStore.user?.grade || '-' }}</el-descriptions-item>
        <el-descriptions-item label="专业">{{ userStore.user?.major || '-' }}</el-descriptions-item>
        <el-descriptions-item label="学院">{{ userStore.user?.college || '-' }}</el-descriptions-item>
      </el-descriptions>
      <p v-if="!userStore.user?.cohortId" class="page-desc" style="margin-top: 10px">
        你还没有被分到行政班：课表和按班发布的试卷要等管理员分班后才能看到，请联系老师或管理员。
      </p>
    </div>
    <div class="page-card" style="margin-top: 16px">
      <h3 class="page-title">快捷入口</h3>
      <p class="page-desc">常用功能一键直达</p>
      <el-row :gutter="14">
        <el-col v-for="e in entries" :key="e.to" :span="6">
          <div class="entry" @click="router.push(e.to)">
            <div class="entry-title">{{ e.title }}</div>
            <div class="entry-desc">{{ e.desc }}</div>
          </div>
        </el-col>
      </el-row>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive } from 'vue'
import { useRouter } from 'vue-router'
import {
  fetchAnswerStats,
  fetchCourses,
  fetchKbTasks,
  fetchPapers,
  fetchSubjectStats
} from '@/api'
import { useUserStore } from '@/stores/user'

const router = useRouter()
const userStore = useUserStore()

const stats = reactive({
  courses: '-',
  questions: '-',
  papers: '-',
  tasks: '-',
  submitted: '-',
  best: '-',
  avg: '-'
})

const roleDesc = computed(() => {
  if (userStore.isTeacher) return '常用功能都在这里：管理课程与课件、维护题库、组卷发布和查看成绩。'
  if (userStore.isAdmin) return '平台运行概览与常用管理入口都在这里。'
  if (userStore.isStudent) return '可以先去课程广场看看课程，或参加老师已发布的考试。'
  return '请联系管理员分配角色。'
})

const statCards = computed(() => {
  if (userStore.isStudent) {
    return [
      { label: '已交卷', value: stats.submitted, to: '/records' },
      { label: '最高分', value: stats.best, to: '/records' },
      { label: '平均分', value: stats.avg, to: '/records' },
      { label: '可考试卷', value: stats.papers, to: '/papers' }
    ]
  }
  return [
    { label: '课程数', value: stats.courses, to: '/courses' },
    { label: '题库题目', value: stats.questions, to: '/subjects' },
    { label: '试卷数', value: stats.papers, to: '/papers' },
    { label: '知识库任务', value: stats.tasks, to: '/kb-tasks' }
  ]
})

const entries = computed(() => {
  const all = [
    { title: '课程广场', desc: '浏览与进入课程', to: '/courses', roles: ['role_admin', 'role_teacher', 'role_student'] },
    { title: '题库管理', desc: '按知识点与难度维护题目', to: '/subjects', roles: ['role_admin', 'role_teacher'] },
    { title: '试卷与考试', desc: '组卷、发布与在线答题', to: '/papers', roles: ['role_admin', 'role_teacher', 'role_student'] },
    {
      title: '成绩',
      desc: userStore.isStudent ? '我的成绩与答卷复盘' : '成绩册与答卷复盘',
      to: '/records',
      roles: ['role_admin', 'role_teacher', 'role_student']
    },
    { title: '知识库任务', desc: '课件解析与向量化监控', to: '/kb-tasks', roles: ['role_admin', 'role_teacher'] }
  ]
  return all.filter((e) => userStore.roles.some((r) => e.roles.includes(r)))
})

async function safe(fn: () => Promise<any>, pick: (d: any) => any) {
  try {
    const r = await fn()
    return pick(r?.data?.data)
  } catch {
    return '-'
  }
}

onMounted(async () => {
  await userStore.loadProfile()
  if (userStore.isStudent) {
    const s = await safe(fetchAnswerStats, (d) => d)
    if (s && s !== '-') {
      stats.submitted = s.submitted ?? 0
      stats.best = s.bestScore ?? 0
      stats.avg = s.avgScore ?? 0
    }
    stats.papers = await safe(() => fetchPapers({ pageNum: 1, pageSize: 1 }), (d) => d?.total ?? 0)
  } else if (userStore.isTeacher || userStore.isAdmin) {
    const [courses, questions, papers, tasks] = await Promise.all([
      safe(() => fetchCourses({ pageNum: 1, pageSize: 1 }), (d) => d?.total ?? 0),
      safe(fetchSubjectStats, (d) => d?.total ?? 0),
      safe(() => fetchPapers({ pageNum: 1, pageSize: 1 }), (d) => d?.total ?? 0),
      safe(() => fetchKbTasks({ pageNum: 1, pageSize: 1 }), (d) => d?.total ?? 0)
    ])
    stats.courses = courses
    stats.questions = questions
    stats.papers = papers
    stats.tasks = tasks
  }
})
</script>

<style scoped>
.stat-row {
  margin-top: 4px;
}

.stat {
  background: #f8fafc;
  border: 1px solid #e2e8f0;
  border-radius: 10px;
  padding: 14px 16px;
  cursor: pointer;
  transition: border-color 0.15s;
}

.stat:hover {
  border-color: #a5b4fc;
}

.num {
  font-size: 24px;
  font-weight: 700;
  color: #0f172a;
}

.lbl {
  font-size: 12px;
  color: #64748b;
  margin-top: 2px;
}

.entry {
  background: #fff;
  border: 1px solid #e2e8f0;
  border-radius: 10px;
  padding: 14px 16px;
  cursor: pointer;
  transition: border-color 0.15s;
}

.entry:hover {
  border-color: #a5b4fc;
}

.entry-title {
  font-size: 15px;
  font-weight: 600;
  color: #1e293b;
}

.entry-desc {
  font-size: 12px;
  color: #64748b;
  margin-top: 4px;
}
</style>