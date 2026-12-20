<template>
  <div class="teach-page">
    <header class="page-head">
      <div>
        <h2 class="page-title">我的授课</h2>
        <p class="page-desc">
          只显示排给你本人的课，每条授课对应一个行政班。点「开班」会生成 1 个教学班和 8 位邀请码，仅该行政班学生可用；学生也能在「我的课表」里一键加入。
        </p>
      </div>
      <el-button :icon="Refresh" :loading="loading" @click="load">刷新</el-button>
    </header>

    <div v-loading="loading" class="teach-grid">
      <el-empty
        v-if="!loading && !list.length"
        class="empty-block"
        description="还没有排给你的课，请联系教务在「教务管理 → 排课」里安排"
      />
      <article v-for="row in list" :key="row.id" class="teach-card">
        <div class="tc-head">
          <div class="tc-title-wrap">
            <h3 class="tc-title">{{ row.courseName }}</h3>
            <div class="tc-sub">{{ row.cohortName || '未指定行政班' }}</div>
          </div>
          <span class="tc-term">{{ row.term }}</span>
        </div>

        <ul class="tc-slots">
          <li v-for="(s, i) in sortedSlots(row)" :key="i" class="tc-slot">
            <span class="ts-day">{{ weekdayName(s.weekday) }}</span>
            <span class="ts-time">{{ s.sections }}节</span>
            <span class="ts-rest">
              {{ s.weeks }}<template v-if="s.room"> · {{ s.room }}</template>
            </span>
          </li>
          <li v-if="!row.slots || !row.slots.length" class="tc-slot muted">
            {{ row.scheduleDesc || '上课时间待定' }}
          </li>
        </ul>

        <div class="tc-foot">
          <template v-if="row.classId">
            <span class="pill ok">已开班</span>
            <el-button link type="primary" @click="openClassInfo(row)">邀请码 / 成员</el-button>
          </template>
          <template v-else>
            <span class="pill idle">未开班</span>
            <el-button size="small" type="primary" plain :loading="openingId === row.id" @click="onOpen(row)">开班</el-button>
          </template>
        </div>
      </article>
    </div>

    <!-- 教学班信息 -->
    <el-drawer v-model="drawer" :title="`${drawerTitle} · 教学班`" size="540px">
      <div v-loading="drawerLoading">
        <div v-if="currentClass" class="class-info">
          <div class="ci-row">
            <span class="ci-label">班级名称</span>
            <span class="ci-value">{{ currentClass.className }}</span>
          </div>
          <div class="ci-row">
            <span class="ci-label">邀请码</span>
            <span class="ci-value">
              <span class="code">{{ currentClass.inviteCode }}</span>
              <el-button link type="primary" @click="copyCode">复制</el-button>
            </span>
          </div>
          <div class="ci-row">
            <span class="ci-label">已加入</span>
            <span class="ci-value">{{ members.length }} 人 <em class="ci-note">（仅本行政班学生有效）</em></span>
          </div>
        </div>
        <el-table :data="members" v-loading="memberLoading" empty-text="还没有学生加入，可提醒学生在「我的课表」点一键加入">
          <el-table-column label="学号" width="130">
            <template #default="{ row }"><span class="mono">{{ row.identifier || '-' }}</span></template>
          </el-table-column>
          <el-table-column label="姓名" min-width="110">
            <template #default="{ row }">{{ row.name || `用户 #${row.userId}` }}</template>
          </el-table-column>
          <el-table-column prop="joinedAt" label="加入时间" width="180" />
        </el-table>
      </div>
    </el-drawer>
  </div>
</template>

<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { ElMessage } from 'element-plus'
import { Refresh } from '@element-plus/icons-vue'
import {
  fetchClassMembers,
  fetchClasses,
  fetchMyTeachings,
  openTeachingClass,
  type ClassMemberVO,
  type ClassVO,
  type TeachingSlot,
  type TeachingVO
} from '@/api'

const loading = ref(false)
const list = ref<TeachingVO[]>([])
const openingId = ref<number | null>(null)

const drawer = ref(false)
const drawerTitle = ref('')
const drawerLoading = ref(false)
const memberLoading = ref(false)
const currentClass = ref<ClassVO | null>(null)
const members = ref<ClassMemberVO[]>([])

const DAY_ORDER: Record<string, number> = { '1-2': 1, '3-4': 2, '5-6': 3, '7-8': 4, '9-10': 5 }

function weekdayName(d: number) {
  return ['', '周一', '周二', '周三', '周四', '周五', '周六', '周日'][d] || ''
}

function sortedSlots(row: TeachingVO): TeachingSlot[] {
  const slots = [...(row.slots || [])]
  return slots.sort((a, b) => (a.weekday || 0) - (b.weekday || 0) || (DAY_ORDER[a.sections] || 9) - (DAY_ORDER[b.sections] || 9))
}

async function load() {
  loading.value = true
  try {
    const res = await fetchMyTeachings()
    list.value = res.data.data || []
  } catch {
    /* 拦截器已提示 */
  } finally {
    loading.value = false
  }
}

async function onOpen(row: TeachingVO) {
  openingId.value = row.id
  try {
    await openTeachingClass(row.id)
    ElMessage.success('开班成功，已生成 8 位邀请码')
    await load()
  } catch {
    /* 拦截器已提示 */
  } finally {
    openingId.value = null
  }
}

async function openClassInfo(row: TeachingVO) {
  drawerTitle.value = `${row.cohortName || ''} · ${row.courseName}`
  drawer.value = true
  drawerLoading.value = true
  currentClass.value = null
  members.value = []
  try {
    const res = await fetchClasses(row.courseId)
    const all = res.data.data || []
    const found = all.find((c) => c.teachingId === row.id) || all.find((c) => c.id === row.classId)
    currentClass.value = found || null
    if (found) {
      memberLoading.value = true
      try {
        const mRes = await fetchClassMembers(found.id)
        members.value = mRes.data.data || []
      } finally {
        memberLoading.value = false
      }
    }
  } catch {
    /* 拦截器已提示 */
  } finally {
    drawerLoading.value = false
  }
}

async function copyCode() {
  if (!currentClass.value) return
  try {
    await navigator.clipboard.writeText(currentClass.value.inviteCode)
    ElMessage.success('邀请码已复制')
  } catch {
    ElMessage.info(`邀请码：${currentClass.value.inviteCode}`)
  }
}

onMounted(load)
</script>

<style scoped>
.teach-page {
  padding: 4px 2px 12px;
}
.page-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
  margin-bottom: 18px;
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
  max-width: 880px;
}

.teach-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(360px, 1fr));
  gap: 14px;
  min-height: 140px;
}
.empty-block {
  grid-column: 1 / -1;
}

.teach-card {
  display: flex;
  flex-direction: column;
  background: #fdfbf5;
  border: 1px solid #f0eadc;
  border-radius: 16px;
  padding: 16px 18px 12px;
  box-shadow: 0 6px 18px rgba(15, 23, 42, 0.04);
  transition: box-shadow 0.18s, border-color 0.18s;
}
.teach-card:hover {
  border-color: #e0d7c4;
  box-shadow: 0 12px 28px rgba(15, 23, 42, 0.08);
}

.tc-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 10px;
  padding-bottom: 10px;
  border-bottom: 1px solid #f0eadc;
}
.tc-title {
  margin: 0;
  font-size: 16px;
  font-weight: 650;
  color: #262b27;
  line-height: 1.4;
}
.tc-sub {
  margin-top: 3px;
  font-size: 12.5px;
  color: #7c7c6f;
}
.tc-term {
  flex: 0 0 auto;
  padding: 2px 8px;
  border-radius: 999px;
  background: #f3ecdb;
  color: #2f4a3f;
  font-size: 11.5px;
  font-weight: 600;
  white-space: nowrap;
}

.tc-slots {
  list-style: none;
  margin: 10px 0 8px;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 6px;
}
.tc-slot {
  display: flex;
  align-items: baseline;
  gap: 8px;
  font-size: 13px;
  color: #2f3a33;
  padding: 5px 10px;
  background: #f6f1e5;
  border-radius: 9px;
}
.ts-day {
  flex: 0 0 auto;
  min-width: 34px;
  font-weight: 650;
  color: #2f4a3f;
}
.ts-time {
  flex: 0 0 auto;
  min-width: 44px;
  color: #262b27;
}
.ts-rest {
  color: #8b8a7e;
  font-size: 12.5px;
}
.tc-slot.muted {
  color: #b3ab99;
  background: transparent;
  padding-left: 0;
}

.tc-foot {
  margin-top: auto;
  padding-top: 10px;
  border-top: 1px dashed #f0eadc;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
}
.pill {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 12.5px;
}
.pill::before {
  content: '';
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: currentColor;
}
.pill.ok { color: #4f7a5a; }
.pill.idle { color: #8b8a7e; }

/* 抽屉 */
.class-info {
  margin-bottom: 14px;
  padding: 12px 14px;
  background: #f6f1e5;
  border-radius: 12px;
}
.ci-row {
  display: flex;
  align-items: center;
  gap: 10px;
  line-height: 2;
  font-size: 13.5px;
}
.ci-label {
  flex: 0 0 64px;
  color: #8b8a7e;
  font-size: 12.5px;
}
.ci-value {
  color: #262b27;
  font-weight: 550;
}
.ci-note {
  color: #8b8a7e;
  font-style: normal;
  font-weight: 400;
  font-size: 12px;
}
.code {
  font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  letter-spacing: 2px;
  font-weight: 700;
  font-size: 16px;
  color: #2f4a3f;
  margin-right: 6px;
}
.mono {
  font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  font-size: 13px;
}
</style>