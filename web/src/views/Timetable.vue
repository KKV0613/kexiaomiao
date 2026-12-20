<template>
  <div class="tt-page">
    <header class="page-head">
      <div>
        <h2 class="page-title">我的课表</h2>
        <p class="page-desc">
          按你所在行政班自动排出这学期的课。老师已开班的课可以直接「加入」；还没开班的等老师开班后再加入。
          <el-button link type="primary" class="inline-link" @click="router.push('/classes')">查看我加入的班级</el-button>
        </p>
      </div>
      <div class="head-actions">
        <el-select v-model="termFilter" placeholder="全部学期" clearable class="w-180">
          <el-option label="全部学期" value="" />
          <el-option v-for="t in termOptions" :key="t" :label="t" :value="t" />
        </el-select>
        <el-button :icon="Refresh" :loading="loading" @click="load">刷新</el-button>
      </div>
    </header>

    <section class="tt-card" v-loading="loading">
      <div class="tt-legend">
        <span class="lg"><i class="dot joined" />已加入教学班</span>
        <span class="lg"><i class="dot open" />可加入</span>
        <span class="lg"><i class="dot idle" />老师未开班</span>
        <span class="lg-count">本学期 {{ filtered.length }} 门课</span>
      </div>

      <div v-if="!filtered.length && !loading" class="tt-empty">
        <el-empty description="你所在的行政班还没有排课，请联系教务老师" :image-size="90" />
      </div>

      <div v-else class="tt-grid" :style="{ gridTemplateColumns: `76px repeat(${days.length}, minmax(0, 1fr))` }">
        <!-- 表头 -->
        <div class="tt-corner" />
        <div v-for="d in days" :key="'h' + d" class="tt-day-head">{{ weekdayName(d) }}</div>

        <!-- 每个大节一行 -->
        <template v-for="sec in sections" :key="sec">
          <div class="tt-sec">
            <span class="sec-idx">{{ sec }}</span>
            <span class="sec-time">{{ sectionTime[sec] }}</span>
          </div>
          <div v-for="d in days" :key="d + '-' + sec" class="tt-cell">
            <article
              v-for="it in cellItems(d, sec)"
              :key="it.key"
              class="tt-item"
              :class="it.joined ? 'joined' : it.classId ? 'open' : 'idle'"
            >
              <div class="ti-name">{{ it.courseName }}</div>
              <div class="ti-meta">
                {{ it.teacherName || '待定教师' }}<template v-if="it.room"> · {{ it.room }}</template>
              </div>
              <div class="ti-foot">
                <span v-if="it.joined" class="ti-state">已加入</span>
                <el-button
                  v-else-if="it.classId"
                  size="small"
                  type="primary"
                  :loading="joiningId === it.teachingId"
                  @click="onJoin(it)"
                >加入</el-button>
                <span v-else class="ti-state muted">未开班</span>
              </div>
            </article>
          </div>
        </template>
      </div>
    </section>

    <!-- 课程清单 -->
    <section v-if="filtered.length" class="list-card">
      <div class="lc-head">本学期课程清单</div>
      <ul class="lc-list">
        <li v-for="row in filtered" :key="row.id" class="lc-row">
          <span class="lc-name">{{ row.courseName }}</span>
          <span class="lc-teacher">{{ row.teacherName || '待定教师' }}</span>
          <span class="lc-term">{{ row.term }}</span>
          <span class="lc-status">
            <el-tag v-if="row.joined" size="small" type="success" effect="light">已加入</el-tag>
            <el-button v-else-if="row.classId" link type="primary" @click="onJoin(row)">一键加入本班</el-button>
            <el-tag v-else size="small" type="info" effect="plain">老师未开班</el-tag>
          </span>
        </li>
      </ul>
    </section>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import { Refresh } from '@element-plus/icons-vue'
import { fetchTimetable, joinTeaching, type TimetableVO } from '@/api'

const router = useRouter()
const loading = ref(false)
const list = ref<TimetableVO[]>([])
const joiningId = ref<number | null>(null)
const termFilter = ref('')

const sections = ['1-2', '3-4', '5-6', '7-8', '9-10']
const sectionTime: Record<string, string> = {
  '1-2': '08:00',
  '3-4': '10:00',
  '5-6': '14:00',
  '7-8': '16:00',
  '9-10': '19:00'
}

const termOptions = computed(() => Array.from(new Set(list.value.map((r) => r.term).filter(Boolean))))
const filtered = computed(() => (termFilter.value ? list.value.filter((r) => r.term === termFilter.value) : list.value))

// 只显示有课的星期，至少显示周一到周五
const days = computed(() => {
  const used = new Set<number>()
  for (const row of filtered.value) for (const s of row.slots || []) if (s.weekday) used.add(s.weekday)
  const base = [1, 2, 3, 4, 5]
  for (const d of used) if (d > 5) base.push(d)
  return base.sort((a, b) => a - b)
})

interface CellItem {
  key: string
  teachingId: number
  courseName: string
  teacherName?: string
  room?: string
  joined: boolean
  classId?: number | null
}

const cellMap = computed(() => {
  const map = new Map<string, CellItem[]>()
  for (const row of filtered.value) {
    for (const s of row.slots || []) {
      const key = `${s.weekday}-${s.sections}`
      const arr = map.get(key) || []
      arr.push({
        key: `${row.id}-${key}-${arr.length}`,
        teachingId: row.id,
        courseName: row.courseName,
        teacherName: row.teacherName,
        room: s.room,
        joined: row.joined,
        classId: row.classId
      })
      map.set(key, arr)
    }
  }
  return map
})

function cellItems(weekday: number, sec: string): CellItem[] {
  return cellMap.value.get(`${weekday}-${sec}`) || []
}

function weekdayName(d: number) {
  return ['', '周一', '周二', '周三', '周四', '周五', '周六', '周日'][d] || ''
}

async function load() {
  loading.value = true
  try {
    const res = await fetchTimetable()
    list.value = res.data.data || []
  } catch {
    /* 拦截器已提示 */
  } finally {
    loading.value = false
  }
}

async function onJoin(row: TimetableVO | CellItem) {
  const teachingId = 'teachingId' in row ? row.teachingId : row.id
  joiningId.value = teachingId
  try {
    const res = await joinTeaching(teachingId)
    ElMessage.success(`已加入「${res.data.data.className}」`)
    await load()
  } catch {
    /* 拦截器已提示 */
  } finally {
    joiningId.value = null
  }
}

onMounted(load)
</script>

<style scoped>
.tt-page {
  padding: 4px 2px 12px;
}
.page-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
  margin-bottom: 16px;
  flex-wrap: wrap;
}
.page-title {
  margin: 0 0 6px;
  font-size: 22px;
  font-weight: 700;
  color: #262b27;
}
.page-desc {
  margin: 0;
  font-size: 13px;
  line-height: 1.7;
  color: #7c7c6f;
  max-width: 760px;
}
.inline-link {
  margin-left: 4px;
  font-size: 13px;
}
.head-actions {
  display: flex;
  align-items: center;
  gap: 10px;
}
.w-180 { width: 180px; }

.tt-card {
  background: #fdfbf5;
  border: 1px solid #f0eadc;
  border-radius: 16px;
  padding: 14px 16px 16px;
  box-shadow: 0 6px 18px rgba(15, 23, 42, 0.04);
}
.tt-legend {
  display: flex;
  align-items: center;
  gap: 16px;
  padding-bottom: 12px;
  margin-bottom: 6px;
  border-bottom: 1px solid #f0eadc;
  font-size: 12.5px;
  color: #7c7c6f;
  flex-wrap: wrap;
}
.lg {
  display: inline-flex;
  align-items: center;
  gap: 6px;
}
.dot {
  width: 7px;
  height: 7px;
  border-radius: 50%;
  display: inline-block;
}
.dot.joined { background: #4f7a5a; }
.dot.open { background: #2f4a3f; }
.dot.idle { background: #e0d7c4; }
.lg-count {
  margin-left: auto;
  color: #8b8a7e;
}

.tt-grid {
  display: grid;
  gap: 6px;
  align-items: stretch;
}
.tt-corner {
  min-height: 34px;
}
.tt-day-head {
  text-align: center;
  font-size: 13px;
  font-weight: 650;
  color: #4b544c;
  padding: 8px 0;
  background: #f6f1e5;
  border-radius: 8px;
}
.tt-sec {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 2px;
  background: #f6f1e5;
  border-radius: 8px;
  padding: 6px 0;
}
.sec-idx {
  font-size: 12.5px;
  font-weight: 650;
  color: #4b544c;
}
.sec-time {
  font-size: 10.5px;
  color: #b3ab99;
}
.tt-cell {
  min-height: 86px;
  display: flex;
  flex-direction: column;
  gap: 6px;
  padding: 4px;
  border-radius: 10px;
  background: #fdfbf5;
  border: 1px dashed #f0eadc;
}

.tt-item {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding: 8px 10px;
  border-radius: 10px;
  border-left: 3px solid #e0d7c4;
  background: #f6f1e5;
}
.tt-item.joined {
  border-left-color: #4f7a5a;
  background: #eef1ed;
}
.tt-item.open {
  border-left-color: #2f4a3f;
  background: #f3ecdb;
}
.ti-name {
  font-size: 13px;
  font-weight: 650;
  color: #262b27;
  line-height: 1.35;
}
.ti-meta {
  font-size: 11.5px;
  color: #8b8a7e;
  line-height: 1.4;
}
.ti-foot {
  margin-top: 4px;
}
.ti-state {
  font-size: 11.5px;
  color: #4f7a5a;
  font-weight: 550;
}
.ti-state.muted {
  color: #b3ab99;
  font-weight: 400;
}

.tt-empty {
  padding: 24px 0;
}

/* 清单 */
.list-card {
  margin-top: 14px;
  background: #fdfbf5;
  border: 1px solid #f0eadc;
  border-radius: 16px;
  padding: 12px 16px 6px;
  box-shadow: 0 6px 18px rgba(15, 23, 42, 0.04);
}
.lc-head {
  font-size: 13.5px;
  font-weight: 650;
  color: #262b27;
  padding-bottom: 8px;
  border-bottom: 1px solid #f0eadc;
}
.lc-list {
  list-style: none;
  margin: 0;
  padding: 0;
}
.lc-row {
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 10px 2px;
  border-bottom: 1px dashed #f3eee2;
  font-size: 13px;
}
.lc-row:last-child {
  border-bottom: none;
}
.lc-name {
  flex: 0 0 auto;
  min-width: 140px;
  font-weight: 600;
  color: #262b27;
}
.lc-teacher {
  flex: 0 0 auto;
  min-width: 90px;
  color: #7c7c6f;
}
.lc-term {
  flex: 1;
  color: #b3ab99;
  font-size: 12px;
}
.lc-status {
  flex: 0 0 auto;
}
</style>