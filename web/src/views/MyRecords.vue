<template>
  <div class="page-card">
    <h2 class="page-title">{{ isManager ? '成绩管理' : '我的成绩' }}</h2>
    <p class="page-desc">
      记录来自 exam_examination_record（一次作答一条）与 exam_answer（逐题得分）。
      <span v-if="isManager">教师 / 管理员可见全部学生的交卷记录。</span>
      <span v-else>你只能看到自己的答卷，教师与管理员可查看全部。</span>
    </p>

    <!-- 教师 / 管理员：全班成绩 -->
    <template v-if="isManager">
      <el-row :gutter="12" class="stats">
        <el-col :span="8"><div class="stat"><div class="num">{{ total }}</div><div class="lbl">答卷总数</div></div></el-col>
        <el-col :span="8"><div class="stat"><div class="num">{{ avgScore }}</div><div class="lbl">平均分（本页）</div></div></el-col>
        <el-col :span="8"><div class="stat"><div class="num">{{ pendingCount }}</div><div class="lbl">待复核（本页）</div></div></el-col>
      </el-row>

      <div class="toolbar">
        <el-input v-model="examIdFilter" placeholder="按试卷 ID 过滤（可空）" clearable style="width: 220px" />
        <el-button type="primary" @click="reloadAll">查询</el-button>
      </div>

      <el-table :data="rows" v-loading="loading" style="width: 100%">
        <el-table-column prop="recordId" label="答卷号" width="90" />
        <el-table-column label="答卷人" width="130">
          <template #default="{ row }">{{ nameOf(row.userId) }}</template>
        </el-table-column>
        <el-table-column prop="examName" label="试卷" min-width="220" />
        <el-table-column label="得分" width="120">
          <template #default="{ row }">
            <b class="score">{{ row.score }}</b><span class="muted"> / {{ row.totalScore ?? '—' }}</span>
          </template>
        </el-table-column>
        <el-table-column label="对/错" width="100">
          <template #default="{ row }">{{ row.correctNumber }} / {{ row.inCorrectNumber }}</template>
        </el-table-column>
        <el-table-column label="状态" width="100">
          <template #default="{ row }">
            <el-tag :type="row.submitStatus === 1 ? 'success' : 'warning'" size="small">
              {{ row.submitStatus === 1 ? '已交卷' : '作答中' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="endTime" label="交卷时间" width="180" />
        <el-table-column label="操作" width="100">
          <template #default="{ row }">
            <el-button link type="primary" @click="open(row)">复盘</el-button>
          </template>
        </el-table-column>
      </el-table>

      <el-pagination
        style="margin-top: 16px"
        layout="total, prev, pager, next"
        :total="total"
        :page-size="pageSize"
        :current-page="pageNum"
        @current-change="onPage"
      />
    </template>

    <!-- 学生：只看自己 -->
    <template v-else>
      <el-row :gutter="12" class="stats">
        <el-col :span="8"><div class="stat"><div class="num">{{ stats.submitted ?? 0 }}</div><div class="lbl">已交卷次数</div></div></el-col>
        <el-col :span="8"><div class="stat"><div class="num">{{ stats.bestScore ?? 0 }}</div><div class="lbl">最高分</div></div></el-col>
        <el-col :span="8"><div class="stat"><div class="num">{{ stats.avgScore ?? 0 }}</div><div class="lbl">平均分</div></div></el-col>
      </el-row>

      <el-table :data="rows" v-loading="loading" style="width: 100%">
        <el-table-column prop="recordId" label="答卷号" width="90" />
        <el-table-column prop="examName" label="试卷" min-width="220" />
        <el-table-column label="得分" width="120">
          <template #default="{ row }">
            <b class="score">{{ row.score }}</b><span class="muted"> / {{ row.totalScore ?? '—' }}</span>
          </template>
        </el-table-column>
        <el-table-column label="对/错" width="100">
          <template #default="{ row }">{{ row.correctNumber }} / {{ row.inCorrectNumber }}</template>
        </el-table-column>
        <el-table-column label="状态" width="100">
          <template #default="{ row }">
            <el-tag :type="row.submitStatus === 1 ? 'success' : 'warning'" size="small">
              {{ row.submitStatus === 1 ? '已交卷' : '作答中' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="startTime" label="开始时间" width="180" />
        <el-table-column label="操作" width="120">
          <template #default="{ row }">
            <el-button link type="primary" @click="open(row)">复盘</el-button>
          </template>
        </el-table-column>
      </el-table>
    </template>

    <el-drawer v-model="drawer" :title="detail?.examName || '答卷复盘'" size="640px">
      <el-descriptions :column="3" border size="small" style="margin-bottom: 14px">
        <el-descriptions-item label="得分">{{ detail?.score }} / {{ detail?.totalScore }}</el-descriptions-item>
        <el-descriptions-item label="对/错">{{ detail?.correctNumber }} / {{ detail?.inCorrectNumber }}</el-descriptions-item>
        <el-descriptions-item label="交卷时间">{{ detail?.endTime || '—' }}</el-descriptions-item>
      </el-descriptions>

      <div v-for="(a, i) in detail?.answers || []" :key="i" class="aitem">
        <div class="ahead">
          <el-tag size="small">{{ a.typeName }}</el-tag>
          <span class="stem">{{ plain(a.subjectName) }}</span>
          <span :class="a.markStatus === 1 ? (a.correct ? 'ok' : 'bad') : 'pending'">
            {{ a.score }}/{{ a.fullScore }}
          </span>
        </div>
        <div class="aline">
          <span class="lbl">学生答案</span>
          <span class="val">{{ plain(a.answer) || '（未作答）' }}</span>
        </div>
        <div class="aline">
          <span class="lbl">正确答案</span>
          <span class="val ok-text">{{ plain(a.rightAnswer) || '—' }}</span>
        </div>
        <div v-if="a.markStatus !== 1" class="aline">
          <span class="lbl">状态</span>
          <span class="val pending">待教师 / AI 复核</span>
        </div>
      </div>
    </el-drawer>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { fetchAllRecords, fetchAnswerStats, fetchMyRecords, fetchRecord, fetchUserBrief } from '@/api'
import { useUserStore } from '@/stores/user'

const userStore = useUserStore()
const isManager = computed(() => userStore.canManageExam)

const rows = ref<any[]>([])
const stats = ref<Record<string, number>>({})
const loading = ref(false)
const drawer = ref(false)
const detail = ref<any>(null)

const pageNum = ref(1)
const pageSize = ref(10)
const total = ref(0)
const examIdFilter = ref('')

const avgScore = computed(() => {
  const scored = rows.value.filter((r) => r.submitStatus === 1 && typeof r.score === 'number')
  if (!scored.length) return 0
  const sum = scored.reduce((acc, r) => acc + r.score, 0)
  return Math.round((sum / scored.length) * 10) / 10
})

const pendingCount = computed(() => rows.value.filter((r) => r.submitStatus !== 1).length)

/** userId -> 姓名缓存，避免每行重复请求 */
const nameCache = ref<Record<number, string>>({})

function nameOf(userId?: number) {
  if (!userId) return '—'
  return nameCache.value[userId] || `#${userId}`
}

async function loadNames() {
  const ids = Array.from(new Set(rows.value.map((r) => r.userId).filter(Boolean))) as number[]
  const missing = ids.filter((id) => !nameCache.value[id])
  if (!missing.length) return
  const results = await Promise.all(
    missing.map((id) =>
      fetchUserBrief(id)
        .then((res) => res.data.data)
        .catch(() => null)
    )
  )
  const next = { ...nameCache.value }
  results.forEach((u, i) => {
    if (u?.name) next[missing[i]] = u.name
  })
  nameCache.value = next
}

function plain(s?: string) {
  return (s || '').replace(/<[^>]+>/g, '').replace(/&ldquo;|&rdquo;/g, '"').trim()
}

async function reload() {
  loading.value = true
  try {
    if (isManager.value) {
      const params: { pageNum: number; pageSize: number; examId?: number } = {
        pageNum: pageNum.value,
        pageSize: pageSize.value
      }
      const id = Number(examIdFilter.value)
      if (examIdFilter.value && !Number.isNaN(id)) params.examId = id
      const res = await fetchAllRecords(params)
      rows.value = res.data.data.list || []
      total.value = res.data.data.total || 0
      loadNames()
    } else {
      const [list, st] = await Promise.all([fetchMyRecords(), fetchAnswerStats()])
      rows.value = list.data.data || []
      stats.value = st.data.data || {}
    }
  } finally {
    loading.value = false
  }
}

function reloadAll() {
  pageNum.value = 1
  reload()
}

function onPage(p: number) {
  pageNum.value = p
  reload()
}

async function open(row: any) {
  const res = await fetchRecord(row.recordId)
  detail.value = res.data.data
  drawer.value = true
}

onMounted(reload)
</script>

<style scoped>
.stats {
  margin-bottom: 16px;
}

.toolbar {
  display: flex;
  gap: 10px;
  margin-bottom: 14px;
}

.stat {
  background: #f8fafc;
  border: 1px solid #e2e8f0;
  border-radius: 10px;
  padding: 12px 14px;
}

.num {
  font-size: 22px;
  font-weight: 700;
  color: #0f172a;
}

.lbl {
  font-size: 12px;
  color: #64748b;
}

.score {
  color: #4f46e5;
  font-size: 16px;
}

.muted {
  color: #94a3b8;
  font-size: 12px;
}

.aitem {
  border-bottom: 1px dashed #e2e8f0;
  padding: 12px 0;
}

.ahead {
  display: flex;
  gap: 8px;
  align-items: baseline;
  margin-bottom: 6px;
}

.stem {
  flex: 1;
  color: #1f2937;
  line-height: 1.6;
}

.aline {
  display: flex;
  gap: 10px;
  margin-left: 6px;
  font-size: 13px;
  line-height: 1.8;
}

.lbl {
  color: #94a3b8;
  width: 60px;
  flex: none;
}

.val {
  color: #334155;
}

.ok-text {
  color: #16a34a;
}

.ok {
  color: #16a34a;
  font-weight: 600;
}

.bad {
  color: #dc2626;
  font-weight: 600;
}

.pending {
  color: #d97706;
  font-weight: 600;
}
</style>