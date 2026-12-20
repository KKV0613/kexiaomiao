<template>
  <div class="dashboard">
    <section class="desk-hero">
      <div class="hero-copy">
        <h2 class="hero-title">欢迎回来，{{ userStore.displayName }}</h2>
        <p class="hero-desc">{{ roleDesc }}</p>
        <p class="hero-motto">
          <span class="motto-mark" aria-hidden="true"></span>
          今日宜：读一页书 · 写一行代码 · 把难题拆小一点
        </p>
      </div>
      <div class="hero-art" aria-hidden="true">
        <CatArt variant="scholar" :size="190" />
      </div>
    </section>

    <section class="stat-row" aria-label="数据概览">
      <button
        v-for="s in statCards"
        :key="s.label"
        type="button"
        class="stat"
        @click="router.push(s.to)"
      >
        <span class="stat-hole" aria-hidden="true"></span>
        <span class="num">{{ s.value }}</span>
        <span class="lbl">{{ s.label }}</span>
        <svg class="stat-go" viewBox="0 0 24 24" fill="none" aria-hidden="true">
          <path d="M5 12h13M13 6.5 18.5 12 13 17.5" />
        </svg>
      </button>
    </section>

    <!-- R1.5 学籍：学生登录后看到自己所属行政班 / 专业 / 年级 / 学院 -->
    <div v-if="userStore.isLoggedIn && userStore.isStudent" class="page-card block-gap">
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
      <p v-if="!userStore.user?.cohortId" class="page-desc block-tip">
        你还没有被分到行政班：课表和按班发布的试卷要等管理员分班后才能看到，请联系老师或管理员。
      </p>
    </div>

    <div class="page-card block-gap">
      <h3 class="page-title">快捷入口</h3>
      <p class="page-desc">常用功能一键直达</p>
      <div class="entry-grid">
        <button
          v-for="e in entries"
          :key="e.to"
          type="button"
          class="entry"
          @click="router.push(e.to)"
        >
          <span class="entry-main">
            <span class="entry-title">{{ e.title }}</span>
            <span class="entry-desc">{{ e.desc }}</span>
          </span>
          <svg class="entry-go" viewBox="0 0 24 24" fill="none" aria-hidden="true">
            <path d="M5 12h13M13 6.5 18.5 12 13 17.5" />
          </svg>
        </button>
      </div>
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
import CatArt from '@/components/CatArt.vue'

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
  if (userStore.isAdmin) {
    return [
      { label: '课程数', value: stats.courses, to: '/courses' },
      { label: '题库题目', value: stats.questions, to: '/subjects' },
      { label: '知识库任务', value: stats.tasks, to: '/kb-tasks' }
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
    { title: '试卷与考试', desc: '组卷、发布与在线答题', to: '/papers', roles: ['role_teacher', 'role_student'] },
    {
      title: '成绩',
      desc: userStore.isStudent ? '我的成绩与答卷复盘' : '成绩册与答卷复盘',
      to: '/records',
      roles: ['role_teacher', 'role_student']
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
  } else if (userStore.isTeacher) {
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
  } else if (userStore.isAdmin) {
    const [courses, questions, tasks] = await Promise.all([
      safe(() => fetchCourses({ pageNum: 1, pageSize: 1 }), (d) => d?.total ?? 0),
      safe(fetchSubjectStats, (d) => d?.total ?? 0),
      safe(() => fetchKbTasks({ pageNum: 1, pageSize: 1 }), (d) => d?.total ?? 0)
    ])
    stats.courses = courses
    stats.questions = questions
    stats.tasks = tasks
  }
})
</script>

<style scoped>
.dashboard {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

/* —— 书斋案头：欢迎横幅 —— */
.desk-hero {
  position: relative;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 24px;
  padding: 28px 34px;
  border-radius: 12px;
  color: #f3ecdb;
  background:
    radial-gradient(70% 120% at 88% 20%, rgba(201, 180, 140, 0.18) 0%, rgba(201, 180, 140, 0) 62%),
    linear-gradient(135deg, #2c473c 0%, #22382f 58%, #1b2e27 100%);
  border: 1px solid rgba(169, 136, 84, 0.55);
  box-shadow:
    0 24px 44px -30px rgba(25, 34, 28, 0.75),
    0 4px 12px -8px rgba(38, 34, 24, 0.3);
  overflow: hidden;
}

.desk-hero::before {
  content: '';
  position: absolute;
  inset: 7px;
  border: 1px solid rgba(201, 180, 140, 0.28);
  border-radius: 7px;
  pointer-events: none;
}

.desk-hero::after {
  content: '';
  position: absolute;
  right: -70px;
  top: -90px;
  width: 260px;
  height: 260px;
  border-radius: 50%;
  border: 1px solid rgba(201, 180, 140, 0.16);
  pointer-events: none;
}

.hero-copy {
  position: relative;
  z-index: 1;
  min-width: 0;
}

.hero-title {
  margin: 0 0 8px;
  font-family: var(--kx-serif);
  font-size: 28px;
  font-weight: 700;
  letter-spacing: 0.05em;
  color: #faf4e6;
  line-height: 1.3;
}

.hero-desc {
  margin: 0 0 18px;
  font-size: 14px;
  line-height: 1.75;
  color: #cfdbd4;
  max-width: 60ch;
}

.hero-motto {
  display: inline-flex;
  align-items: center;
  gap: 9px;
  margin: 0;
  padding: 5px 14px 5px 11px;
  border: 1px solid rgba(201, 180, 140, 0.4);
  border-radius: 999px;
  font-family: var(--kx-serif);
  font-size: 12.5px;
  letter-spacing: 0.1em;
  color: #e2d2b4;
  background: rgba(12, 24, 19, 0.22);
}

.motto-mark {
  width: 6px;
  height: 6px;
  background: #c9b48c;
  transform: rotate(45deg);
  flex-shrink: 0;
}

.hero-art {
  position: relative;
  z-index: 1;
  flex-shrink: 0;
  margin: -6px 4px -8px 0;
  animation: cat-float 7s ease-in-out infinite;
}

@keyframes cat-float {
  0%,
  100% {
    transform: translateY(0);
  }
  50% {
    transform: translateY(-6px);
  }
}

@media (prefers-reduced-motion: reduce) {
  .hero-art {
    animation: none;
  }
}

/* —— 借阅卡式统计 —— */
.stat-row {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 14px;
}

.stat {
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 2px;
  padding: 18px 20px 16px;
  text-align: left;
  cursor: pointer;
  font-family: inherit;
  background: #fbf8f0;
  border: 1px solid #d8cfbc;
  border-radius: 10px;
  box-shadow: 0 12px 26px -22px rgba(48, 41, 28, 0.5);
  transition: transform 0.18s ease, border-color 0.18s ease, box-shadow 0.18s ease;
}

.stat::before {
  content: '';
  position: absolute;
  inset: 4px;
  border: 1px solid rgba(47, 74, 63, 0.1);
  border-radius: 6px;
  pointer-events: none;
}

.stat:hover {
  transform: translateY(-2px);
  border-color: #a98854;
  box-shadow: 0 18px 30px -22px rgba(48, 41, 28, 0.6);
}

.stat:hover .stat-go {
  opacity: 1;
  transform: translateX(2px);
}

.stat-hole {
  position: absolute;
  top: 12px;
  right: 13px;
  width: 9px;
  height: 9px;
  border-radius: 50%;
  background: #efe8d8;
  border: 1px solid #cfc3ac;
  box-shadow: inset 0 1px 2px rgba(60, 50, 35, 0.25);
}

.num {
  font-family: var(--kx-serif);
  font-size: 32px;
  font-weight: 700;
  line-height: 1.2;
  color: #2f4a3f;
  font-variant-numeric: tabular-nums;
  letter-spacing: 0.01em;
}

.stat:nth-child(2n) .num {
  color: #7a3038;
}

.lbl {
  font-family: var(--kx-serif);
  font-size: 13px;
  letter-spacing: 0.12em;
  color: #64685e;
}

.stat-go {
  position: absolute;
  right: 16px;
  bottom: 14px;
  width: 16px;
  height: 16px;
  stroke: #a98854;
  stroke-width: 1.8;
  stroke-linecap: round;
  stroke-linejoin: round;
  opacity: 0;
  transition: opacity 0.18s ease, transform 0.18s ease;
}

/* —— 书目录式快捷入口 —— */
.entry-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  column-gap: 34px;
}

.entry {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 14px;
  width: 100%;
  padding: 15px 6px;
  text-align: left;
  cursor: pointer;
  font-family: inherit;
  background: transparent;
  border: none;
  border-bottom: 1px dashed #d8cfbc;
  transition: padding-left 0.18s ease, background-color 0.18s ease;
}

.entry:hover {
  padding-left: 12px;
  background: linear-gradient(90deg, rgba(240, 234, 220, 0.65) 0%, rgba(240, 234, 220, 0) 85%);
}

.entry-main {
  display: flex;
  flex-direction: column;
  gap: 3px;
  min-width: 0;
}

.entry-title {
  display: inline-flex;
  align-items: center;
  gap: 9px;
  font-family: var(--kx-serif);
  font-size: 16px;
  font-weight: 700;
  letter-spacing: 0.04em;
  color: #26302a;
}

.entry-title::before {
  content: '';
  width: 5px;
  height: 5px;
  background: #a98854;
  transform: rotate(45deg);
  flex-shrink: 0;
  transition: background-color 0.18s ease;
}

.entry:hover .entry-title {
  color: #7a3038;
}

.entry:hover .entry-title::before {
  background: #7a3038;
}

.entry-desc {
  padding-left: 14px;
  font-size: 12.5px;
  color: #64685e;
}

.entry-go {
  width: 18px;
  height: 18px;
  flex-shrink: 0;
  stroke: #a98854;
  stroke-width: 1.8;
  stroke-linecap: round;
  stroke-linejoin: round;
  transition: transform 0.18s ease, stroke 0.18s ease;
}

.entry:hover .entry-go {
  transform: translateX(3px);
  stroke: #7a3038;
}

.block-gap {
  margin-top: 0;
}

.block-tip {
  margin-top: 10px;
  margin-bottom: 0;
}

@media (max-width: 1000px) {
  .stat-row {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
  .entry-grid {
    grid-template-columns: 1fr;
  }
  .hero-art {
    display: none;
  }
}
</style>