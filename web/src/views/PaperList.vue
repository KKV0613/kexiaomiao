<template>
  <div class="page-card paper-page">
    <CatArt variant="peek" :size="72" class="title-cat" />
    <h2 class="page-title">试卷与考试</h2>
    <p class="page-desc">
      {{ userStore.isStudent
        ? '这里只显示发布到你所在班级的试卷；在「开考时间 ~ 截止时间」内点击「开始答题」后才能看到卷面，到截止时间系统会自动收卷。'
        : '新建试卷先存为草稿；「发布」时选择本人教学班并设置开考/截止时间，发布后学生才会看到。已发布的卷可以追加班级、延长截止或撤回（该班无人开考时）。' }}
    </p>

    <div class="toolbar">
      <el-input
        v-model="keyword"
        class="search-input"
        placeholder="按试卷名搜索"
        clearable
        @keyup.enter="reload"
      />
      <el-button type="primary" plain @click="reload">查询</el-button>
      <el-button v-if="userStore.canManageExam" type="success" class="new-paper-btn" @click="openCreate">
        新建试卷
      </el-button>
    </div>

    <div v-loading="loading" class="exam-list-wrap">
      <div v-if="!rows.length && !loading" class="exam-empty">
        <p class="exam-empty-title">还没有试卷</p>
        <p class="exam-empty-desc">
          {{ userStore.isStudent
            ? '老师发布到你所在班级的试卷会显示在这里。'
            : '先新建一张草稿，选好题目后再发布到教学班。' }}
        </p>
        <el-button v-if="userStore.canManageExam" type="success" @click="openCreate">新建第一张试卷</el-button>
      </div>

      <ul v-else class="exam-list">
        <li v-for="row in rows" :key="row.id" class="exam-item">
          <div class="exam-main">
            <div class="exam-head">
              <h3 class="exam-name">{{ row.examinationName }}</h3>
              <span class="exam-state" :class="`tone-${stateTag(row).type}`">{{ stateTag(row).text }}</span>
              <button
                v-if="!userStore.isStudent && scoreStateOf(row)"
                type="button"
                class="score-state"
                :class="`tone-${scoreStateOf(row)!.type}`"
                title="去「成绩」页处理批改与发布"
                @click="router.push('/records')"
              >
                <span class="score-state-label">成绩</span>
                <span class="score-state-value">{{ scoreStateOf(row)!.text }}</span>
              </button>
            </div>

            <div class="exam-facts">
              <span v-if="!userStore.isStudent" class="fact fact-course">{{ courseNameOf(row.courseId) }}</span>
              <span class="fact">
                <span class="fact-k">总分</span>
                <span class="fact-v">{{ row.totalScore }}</span>
              </span>
              <span class="fact">
                <span class="fact-k">时长</span>
                <span class="fact-v">{{ row.examDurationMinute > 0 ? `${row.examDurationMinute} 分钟` : '不限时' }}</span>
              </span>
              <span v-if="row.startTime || row.endTime" class="fact fact-time">
                <span class="fact-k">时段</span>
                <span class="fact-v">{{ fmt(row.startTime) }}</span>
                <span class="time-sep">至</span>
                <span class="fact-v">{{ fmt(row.endTime) }}</span>
              </span>
              <span v-else class="fact fact-time">
                <span class="fact-k">时段</span>
                <span class="fact-muted">发布后设置</span>
              </span>
              <span class="fact fact-id">No. {{ row.id }}</span>
            </div>
          </div>

          <div class="exam-actions">
            <!-- 学生：已交卷=已完成，不再出现「开始答题」；作答中可「继续答题」 -->
            <template v-if="userStore.isStudent">
              <template v-if="row.myState === 1">
                <el-button v-if="stateOf(row) === 'running'" link type="warning" @click="take(row)">继续答题</el-button>
                <span v-else class="muted state-hint">已截止</span>
              </template>
              <template v-else-if="row.myState === 2">
                <el-tag type="success" size="small" effect="plain">已完成</el-tag>
                <el-button v-if="row.myScoreReleased" link type="primary" @click="router.push('/records')">查看成绩</el-button>
                <el-button
                  v-else-if="(!row.maxExamCnt || row.maxExamCnt === 0) && stateOf(row) === 'running'"
                  link
                  type="primary"
                  @click="take(row)"
                >再答一次</el-button>
              </template>
              <template v-else>
                <el-button v-if="stateOf(row) === 'running'" link type="warning" @click="take(row)">开始答题</el-button>
                <span v-else class="muted state-hint">{{ stateOf(row) === 'upcoming' ? '未到开考时间' : '已截止' }}</span>
              </template>
            </template>
            <!-- 教师 / 管理员 -->
            <template v-else>
              <el-button link type="primary" @click="preview(row)">卷面</el-button>
              <el-button v-if="row.status !== 1" link type="primary" @click="openEdit(row)">编辑</el-button>
              <el-button
                v-if="row.status === 1"
                link
                type="primary"
                @click="openPublish(row)"
              >调整发布</el-button>
              <el-button
                v-else
                link
                type="success"
                @click="openPublish(row)"
              >发布</el-button>
              <el-button
                v-if="stateOf(row) === 'running'"
                link
                type="warning"
                :loading="closingId === row.id"
                @click="onCloseExam(row)"
              >结束考试</el-button>
              <el-button link type="danger" @click="onDelete(row)">删除</el-button>
            </template>
          </div>
        </li>
      </ul>
    </div>

    <div v-if="total > 0" class="list-foot">
      <el-pagination
        layout="total, prev, pager, next"
        :total="total"
        :page-size="pageSize"
        :current-page="pageNum"
        @current-change="onPage"
      />
    </div>

    <!-- 卷面预览 -->
    <el-drawer v-model="drawer" :title="paper?.examinationName || '卷面'" size="620px">
      <el-descriptions :column="2" border size="small" style="margin-bottom: 14px">
        <el-descriptions-item label="总分">{{ paper?.totalScore }}</el-descriptions-item>
        <el-descriptions-item label="时长">
          {{ paper?.durationMinute > 0 ? `${paper.durationMinute} 分钟` : '不限时' }}
        </el-descriptions-item>
        <el-descriptions-item label="题量">{{ paper?.questionCount }}</el-descriptions-item>
        <el-descriptions-item label="阅卷方式">
          {{ paper?.gradeMode === 1 ? 'AI 辅助评分（主观题）' : '人工阅卷（主观题）' }}
        </el-descriptions-item>
        <el-descriptions-item label="开考时间">{{ fmt(paper?.startTime) }}</el-descriptions-item>
        <el-descriptions-item label="截止时间">{{ fmt(paper?.endTime) }}</el-descriptions-item>
      </el-descriptions>
      <div v-for="(q, i) in paper?.questions || []" :key="i" class="qitem">
        <div class="qhead">
          <el-tag size="small">{{ q.typeName }}</el-tag>
          <span class="idx">{{ i + 1 }}.</span>
          <span class="stem" v-html="q.subjectName"></span>
          <span class="score">{{ q.score }} 分</span>
        </div>
        <div v-if="q.options?.length" class="opts">
          <div v-for="o in q.options" :key="o.id" class="opt">
            <b>{{ o.optionName }}.</b>
            <span v-html="o.optionContent"></span>
          </div>
        </div>
        <div v-if="q.answer" class="ans">
          <el-tag type="success" size="small">答案：{{ plain(q.answer) || '—' }}</el-tag>
          <span v-if="q.analysis" class="analysis">解析：{{ plain(q.analysis) }}</span>
        </div>
      </div>
    </el-drawer>

    <!-- 新建 / 编辑草稿 -->
    <el-dialog v-model="dialog" :title="dialogTitle" width="640px">
      <el-form :model="form" label-width="96px">
        <el-form-item label="试卷名" required>
          <el-input v-model="form.examinationName" placeholder="例如：数据库原理 期中测试" maxlength="100" />
        </el-form-item>
        <el-form-item label="所属课程" required>
          <el-select v-model="form.courseId" placeholder="只能选自己教的课程" filterable style="width: 100%">
            <el-option v-for="c in myCourses" :key="c.id" :label="c.courseName" :value="c.id" />
          </el-select>
        </el-form-item>
        <el-form-item label="作答时长">
          <el-input-number v-model="form.durationMinute" :min="0" :max="240" />
          <span class="tip">分钟；0 表示不限时（只受截止时间约束）</span>
        </el-form-item>
        <el-form-item label="阅卷方式">
          <el-radio-group v-model="form.gradeMode">
            <el-radio :value="0">主观题人工阅卷</el-radio>
            <el-radio :value="1">主观题 AI 辅助评分</el-radio>
          </el-radio-group>
        </el-form-item>
        <el-form-item label="组卷方式">
          <el-radio-group v-model="mode">
            <el-radio value="random">随机抽单选题</el-radio>
            <el-radio value="manual">手动选题</el-radio>
          </el-radio-group>
        </el-form-item>
        <el-form-item v-if="mode === 'random'" label="抽题数量">
          <el-input-number v-model="form.randomCount" :min="1" :max="50" />
        </el-form-item>
        <el-form-item v-else label="选择题目">
          <el-select v-model="picked" multiple filterable style="width: 100%" placeholder="从题库中选择">
            <el-option
              v-for="item in pool"
              :key="`${item.type}-${item.id}`"
              :value="`${item.type}-${item.id}`"
              :label="`[${item.typeName}] ${plain(item.subjectName).slice(0, 40)}`"
            />
          </el-select>
        </el-form-item>
      </el-form>
      <el-alert
        type="info"
        :closable="false"
        show-icon
        :title="editingId
          ? '保存后仍是草稿，学生看不到；改好后再去列表点「发布」选择教学班并设置开考 / 截止时间。'
          : '保存后是草稿，学生看不到；请到列表点「发布」选择教学班并设置开考 / 截止时间。'"
      />
      <template #footer>
        <el-button @click="dialog = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="onSave">{{ editingId ? '保存修改' : '保存为草稿' }}</el-button>
      </template>
    </el-dialog>

    <!-- 发布 / 调整发布：选教学班 + 开考时间 + 截止时间 + 撤回 -->
    <el-dialog
      v-model="pubDialog"
      :title="`${pubPaper?.status === 1 ? '调整发布' : '发布试卷'}：${pubPaper?.examinationName || ''}`"
      width="600px"
    >
      <template v-if="pubPaper">
        <div class="pub-scope">
          <span class="pub-scope-label">所属课程</span>
          <strong class="pub-scope-course">{{ courseNameOf(pubPaper.courseId) }}</strong>
          <span class="pub-scope-note">仅列出这门课下开设的教学班（班级 · 所教课程）</span>
        </div>
        <!-- 已发布：已发班级 + 撤回 -->
        <div v-if="pubPaper.status === 1" class="bound-box">
          <div class="bound-title">已发布班级</div>
          <div v-for="b in bindings" :key="b.id" class="bound-row">
            <span class="bound-name">{{ b.className || `班级 #${b.classId}` }}</span>
            <span class="bound-time">发布于 {{ fmt(b.createTime) }}</span>
            <el-button link type="danger" @click="onRecall(b)">撤回</el-button>
          </div>
          <div v-if="!bindings.length" class="muted">暂无绑定班级</div>
        </div>

        <el-form label-width="96px">
          <el-form-item :label="pubPaper.status === 1 ? '追加班级' : '发布到班级'">
            <div v-if="!pickableClasses.length" class="pc-empty">
              {{ pubPaper.status === 1
                ? '该课程下没有可追加的班级（或你开的班级都已发布）。'
                : '该课程下还没有你开的教学班，请先到「我的授课」里开班并让学生加入。' }}
            </div>
            <el-checkbox-group v-else v-model="pubPicked" class="cls-group">
              <el-checkbox
                v-for="c in pickableClasses"
                :key="c.id"
                :value="c.id"
                :disabled="c.memberCount <= 0 && !boundIds.includes(c.id)"
              >
                {{ c.className }}
                <span class="cls-meta">
                  （{{ c.memberCount }} 人{{ c.memberCount <= 0 ? '，暂无学生不能发布' : '' }}）
                </span>
              </el-checkbox>
            </el-checkbox-group>
          </el-form-item>

          <el-form-item v-if="pubPaper.status !== 1" label="开考时间">
            <el-date-picker
              v-model="pubForm.startTime"
              type="datetime"
              placeholder="不填 = 立即开考"
              value-format="YYYY-MM-DDTHH:mm:ss"
              style="width: 100%"
            />
          </el-form-item>
          <el-form-item v-else label="开考时间">
            <span>{{ fmt(pubPaper.startTime) }}（已发布，不可修改）</span>
          </el-form-item>

          <el-form-item label="截止时间" required>
            <el-date-picker
              v-model="pubForm.endTime"
              type="datetime"
              placeholder="必须晚于开考时间"
              value-format="YYYY-MM-DDTHH:mm:ss"
              style="width: 100%"
            />
            <div v-if="pubPaper?.examDurationMinute > 0" class="tip-block">
              本卷考试时长 {{ pubPaper.examDurationMinute }} 分钟：截止时间不能早于开考后 {{ pubPaper.examDurationMinute }} 分钟；如需提前收卷，请发布后在试卷列表点「结束考试」。
            </div>
            <div v-if="pubPaper.status === 1" class="tip-block">
              已发布只允许延长截止时间（当前截止：{{ fmt(pubPaper.endTime) }}），缩短会被拒绝。
            </div>
          </el-form-item>
        </el-form>
      </template>
      <template #footer>
        <el-button @click="pubDialog = false">取消</el-button>
        <el-button type="primary" :loading="pubSaving" @click="onSubmitPublish">
          {{ pubPaper?.status === 1 ? '保存调整' : '发布并通知学生' }}
        </el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, onUnmounted, reactive, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { useRouter } from 'vue-router'
import {
  closePaperEarly, createPaper, deletePaper, fetchClasses, fetchCourses, fetchPaper, fetchPaperBindings, fetchPapers,
  fetchSubjects, fetchScoreConsole, publishPaper, recallPaper, updatePaper,
  type ClassVO, type QuestionVO, type ScoreConsoleVO
} from '@/api'
import { useUserStore } from '@/stores/user'
import CatArt from '@/components/CatArt.vue'

const userStore = useUserStore()
const router = useRouter()

const rows = ref<any[]>([])
const total = ref(0)
const pageNum = ref(1)
const pageSize = ref(10)
const keyword = ref('')
const loading = ref(false)
const dialog = ref(false)
const editingId = ref<number | null>(null)
const dialogTitle = computed(() => (editingId.value ? '编辑草稿试卷' : '新建试卷（保存为草稿）'))
const drawer = ref(false)
const saving = ref(false)
const paper = ref<any>(null)
const mode = ref<'random' | 'manual'>('random')
const pool = ref<QuestionVO[]>([])
const picked = ref<string[]>([])
const nowTick = ref(Date.now())
let clock: any = null

const myCourses = ref<any[]>([])

const form = reactive<any>({
  examinationName: '',
  courseId: undefined as number | undefined,
  durationMinute: 60,
  gradeMode: 0,
  randomCount: 5,
  maxExamCnt: 1
})

// 发布 / 调整发布
const pubDialog = ref(false)
const pubPaper = ref<any>(null)
const pubClasses = ref<ClassVO[]>([])
const bindings = ref<any[]>([])
const pubPicked = ref<number[]>([])
const closingId = ref<number | null>(null)
const pubSaving = ref(false)
const pubForm = reactive<{ startTime: string; endTime: string }>({ startTime: '', endTime: '' })

const boundIds = computed(() => bindings.value.map((b) => b.classId))
const pickableClasses = computed(() => {
  // 教师只能发布到自己的教学班；管理员不限
  const mine = userStore.isAdmin
    ? pubClasses.value
    : pubClasses.value.filter((c) => c.teacherId === userStore.userId)
  // 已发布的卷：追加模式下已绑定的班不再出现在勾选列表（撤回要在上面单独点）
  if (pubPaper.value?.status === 1) {
    return mine.filter((c) => !boundIds.value.includes(c.id))
  }
  return mine
})

const pickedSubjects = computed(() =>
  picked.value.map((v) => {
    const [type, id] = v.split('-').map(Number)
    return { type, id }
  })
)

function plain(s?: string) {
  return (s || '').replace(/<[^>]+>/g, '').replace(/&ldquo;|&rdquo;/g, '"').trim()
}

function fmt(s?: string) {
  if (!s) return '—'
  return String(s).replace('T', ' ').slice(0, 16)
}

function courseNameOf(id?: number) {
  if (!id) return '—'
  const c = myCourses.value.find((x) => x.id === id)
  return c?.courseName || `课程 #${id}`
}

function stateOf(row: any): 'draft' | 'upcoming' | 'running' | 'ended' {
  if (row?.status !== 1) return 'draft'
  const now = nowTick.value
  if (row.startTime && new Date(row.startTime).getTime() > now) return 'upcoming'
  if (row.endTime && new Date(row.endTime).getTime() < now) return 'ended'
  return 'running'
}

function stateTag(row: any): { text: string; type: 'info' | 'warning' | 'success' | 'danger' } {
  // 学生端：后端回填了「我的作答状态」——作答中显示 作答中，已交卷显示 已完成
  if (userStore.isStudent) {
    if (row?.myState === 1) return { text: '作答中', type: 'warning' }
    if (row?.myState === 2) return { text: '已完成', type: 'success' }
  }
  switch (stateOf(row)) {
    case 'draft':
      return { text: '草稿', type: 'info' }
    case 'upcoming':
      return { text: '未开始', type: 'warning' }
    case 'running':
      return { text: '进行中', type: 'success' }
    default:
      return { text: '已截止', type: 'danger' }
  }
}

/** 教师/管理员：按成绩发布台汇总这张卷的进度（待批改 > 已发布 x/y 班 > 待发布/进行中/全部缺考） */
const scoreMap = ref<Record<number, { pending: number; released: number; total: number; submitted: number; ended: number }>>({})
function scoreStateOf(row: any): { text: string; type: 'info' | 'warning' | 'success' | 'danger' } | null {
  const s = scoreMap.value[row?.id]
  if (!s || s.total === 0) return null
  if (s.pending > 0) return { text: `待批改 ${s.pending}`, type: 'warning' }
  if (s.released === s.total) return { text: '已发布', type: 'success' }
  if (s.released > 0) return { text: `已发布 ${s.released}/${s.total} 班`, type: 'success' }
  if (s.submitted === 0) {
    return s.ended === s.total ? { text: '全部缺考', type: 'info' } : { text: '暂无交卷', type: 'info' }
  }
  // 还有班级没截止 → 考试进行中，不能发布；全部截止且主观题已批完才显示待发布
  if (s.ended < s.total) return { text: '进行中', type: 'success' }
  return { text: '待发布', type: 'danger' }
}

async function loadScoreConsole() {
  if (userStore.isStudent) {
    scoreMap.value = {}
    return
  }
  try {
    const res = await fetchScoreConsole()
    const list: ScoreConsoleVO[] = res.data.data || []
    const map: Record<number, { pending: number; released: number; total: number; submitted: number; ended: number }> = {}
    for (const b of list) {
      const m = (map[b.examId] ||= { pending: 0, released: 0, total: 0, submitted: 0, ended: 0 })
      m.total++
      m.submitted += b.submittedCount || 0
      m.pending += b.pendingReviewCount || 0
      if (b.ended) m.ended++
      if (b.scoreReleased === 1) m.released++
    }
    scoreMap.value = map
  } catch {
    scoreMap.value = {}
  }
}

async function loadCourses() {
  try {
    const cr = await fetchCourses({ pageNum: 1, pageSize: 100, mine: !userStore.isAdmin })
    myCourses.value = cr.data.data.list || []
  } catch {
    myCourses.value = []
  }
}

async function reload() {
  loading.value = true
  try {
    const res = await fetchPapers({
      pageNum: pageNum.value,
      pageSize: pageSize.value,
      keyword: keyword.value || undefined
    })
    rows.value = res.data.data.list || []
    total.value = res.data.data.total || 0
    nowTick.value = Date.now()
  } finally {
    loading.value = false
  }
  loadScoreConsole()
}

function onPage(p: number) {
  pageNum.value = p
  reload()
}

async function preview(row: any) {
  try {
    const res = await fetchPaper(row.id)
    paper.value = res.data.data
    drawer.value = true
  } catch {
    /* 拦截器已提示 */
  }
}

function take(row: any) {
  router.push(`/papers/${row.id}/take`)
}

async function onDelete(row: any) {
  try {
    await ElMessageBox.confirm(
      row.status === 1
        ? `试卷「${row.examinationName}」已发布，删除后学生将无法再看到，确定删除？`
        : `删除草稿试卷「${row.examinationName}」？`,
      '提示',
      { type: 'warning' }
    )
  } catch {
    return
  }
  try {
    await deletePaper(row.id)
    ElMessage.success('已删除')
    reload()
  } catch {
    /* 拦截器已提示 */
  }
}

/** 手动选题池：包含全部题型（0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空），每类最多 100 题 */
async function ensurePool() {
  if (pool.value.length) return
  try {
    const types = [0, 1, 2, 3, 4]
    const results = await Promise.all(
      types.map((t) => fetchSubjects({ type: t, pageNum: 1, pageSize: 100 }).catch(() => null))
    )
    pool.value = results.flatMap((res: any) => res?.data?.data?.list || [])
  } catch {
    pool.value = []
  }
}

async function openCreate() {
  editingId.value = null
  form.examinationName = ''
  form.courseId = undefined
  form.durationMinute = 60
  form.gradeMode = 0
  form.randomCount = 5
  form.maxExamCnt = 1
  mode.value = 'random'
  picked.value = []
  await ensurePool()
  await loadCourses()
  dialog.value = true
}

/** R5 补：编辑草稿——回显原卷面（手动选题池补齐卷面里已选但不在前 100 题里的题目，保证回显不丢题） */
async function openEdit(row: any) {
  try {
    const res = await fetchPaper(row.id)
    const p = res.data.data
    await ensurePool()
    await loadCourses()
    const qs = p?.questions || []
    const keys = qs.map((q: any) => `${q.type}-${q.id}`)
    const existing = new Set(pool.value.map((x) => `${x.type}-${x.id}`))
    for (const q of qs) {
      const k = `${q.type}-${q.id}`
      if (!existing.has(k)) {
        pool.value.push(q)
      }
    }
    editingId.value = row.id
    form.examinationName = p.examinationName || ''
    form.courseId = p.courseId
    form.durationMinute = p.durationMinute ?? 60
    form.gradeMode = p.gradeMode ?? 0
    form.randomCount = 5
    form.maxExamCnt = p.maxExamCnt ?? 1
    mode.value = 'manual'
    picked.value = keys
    dialog.value = true
  } catch {
    /* 拦截器已提示 */
  }
}

async function openPublish(row: any) {
  pubPaper.value = row
  pubPicked.value = []
  pubClasses.value = []
  bindings.value = []
  pubForm.startTime = ''
  pubForm.endTime = ''
  pubDialog.value = true
  if (!row.courseId) {
    ElMessage.warning('该试卷未关联课程，不能发布')
    pubDialog.value = false
    return
  }
  try {
    const [clsRes, bindRes] = await Promise.all([fetchClasses(row.courseId), fetchPaperBindings(row.id)])
    pubClasses.value = clsRes.data.data || []
    bindings.value = bindRes.data.data || []
    if (row.status === 1 && row.endTime) {
      pubForm.endTime = row.endTime
    }
  } catch {
    /* 拦截器已提示 */
  }
}

function fmtMin(d: Date) {
  const p = (n: number) => String(n).padStart(2, '0')
  return `${p(d.getMonth() + 1)}-${p(d.getDate())} ${p(d.getHours())}:${p(d.getMinutes())}`
}

async function onSubmitPublish() {
  if (!pubPaper.value) return
  const isDraft = pubPaper.value.status !== 1
  if (isDraft) {
    if (!pubPicked.value.length) {
      ElMessage.warning('请选择至少一个班级')
      return
    }
    if (!pubForm.endTime) {
      ElMessage.warning('请设置截止时间')
      return
    }
  } else {
    const extended = pubForm.endTime && new Date(pubForm.endTime).getTime() > new Date(pubPaper.value.endTime || 0).getTime()
    if (!pubPicked.value.length && !extended) {
      ElMessage.warning('请选择要追加的班级，或把截止时间延长')
      return
    }
  }

  // 考试时长约束：截止时间不得早于开考时间 + 考试时长（提前收卷走列表的「结束考试」）
  const duration = Number(pubPaper.value.examDurationMinute || 0)
  const endTime = pubForm.endTime ? new Date(pubForm.endTime) : null
  if (duration > 0 && endTime) {
    const existingEnd = pubPaper.value.endTime ? new Date(pubPaper.value.endTime) : null
    const isNewEnd = isDraft || !existingEnd || endTime.getTime() > existingEnd.getTime()
    if (isNewEnd) {
      const rawStart = isDraft ? pubForm.startTime : pubPaper.value.startTime
      const base = rawStart ? new Date(rawStart) : new Date()
      if (!rawStart || Number.isNaN(base.getTime())) base.setTime(Date.now())
      base.setSeconds(0, 0)
      const earliest = new Date(base.getTime() + duration * 60000)
      if (endTime.getTime() < earliest.getTime()) {
        ElMessage.warning(
          `考试时长为 ${duration} 分钟，截止时间不能早于开考后 ${duration} 分钟（最早 ${fmtMin(earliest)}）；如需提前收卷，请发布后在试卷列表点「结束考试」`
        )
        return
      }
    }
  }

  pubSaving.value = true
  try {
    const payload: any = { classIds: pubPicked.value, endTime: pubForm.endTime || undefined }
    if (isDraft && pubForm.startTime) payload.startTime = pubForm.startTime
    const res = await publishPaper(pubPaper.value.id, payload)
    const d = res.data.data
    if (isDraft) {
      ElMessage.success(`已发布到 ${d.classCount} 个班级，本次通知 ${d.receiverCount} 名学生`)
    } else {
      ElMessage.success(`已保存：新增 ${d.addedCount} 个班级，通知 ${d.receiverCount} 名学生`)
    }
    pubDialog.value = false
    reload()
  } catch {
    /* 拦截器已提示 */
  } finally {
    pubSaving.value = false
  }
}

async function onCloseExam(row: any) {
  try {
    await ElMessageBox.confirm(
      `确认提前结束《${row.examinationName}》？\n\n结束后该试卷的所有班级立即截止：学生不能再开考或提交，未交卷的学生按缺考处理（缺考不阻塞成绩发布，也不计入平均分/及格率/优秀率/分数段）。\n\n此操作作用于整张试卷的全部班级，且不可撤销。`,
      '结束考试（提前收卷）',
      { type: 'warning', confirmButtonText: '结束考试' }
    )
  } catch {
    return
  }
  closingId.value = row.id
  try {
    const res = await closePaperEarly(row.id)
    if (res.data.data?.alreadyClosed) {
      ElMessage.info('这场考试此前已截止，无需重复结束')
    } else {
      ElMessage.success('已结束考试，未交卷的学生已按缺考处理')
    }
    reload()
  } catch {
    /* 拦截器已提示 */
  } finally {
    closingId.value = null
  }
}

async function onRecall(b: any) {
  try {
    await ElMessageBox.confirm(
      `把「${pubPaper.value?.examinationName}」从班级「${b.className || '#' + b.classId}」撤回？\n仅当该班还没有学生开考时才能撤回。`,
      '撤回确认',
      { type: 'warning' }
    )
  } catch {
    return
  }
  try {
    const res = await recallPaper(pubPaper.value.id, b.classId)
    const d = res.data.data
    ElMessage.success(d.remaining > 0 ? `已撤回，该卷仍发布在 ${d.remaining} 个班级` : '已撤回，该卷已没有发布班级，回到草稿')
    bindings.value = (await fetchPaperBindings(pubPaper.value.id)).data.data || []
    if (d.remaining === 0) {
      pubDialog.value = false
      reload()
    }
  } catch {
    /* 拦截器已提示 */
  }
}

async function onSave() {
  if (!form.examinationName) {
    ElMessage.warning('请填试卷名')
    return
  }
  if (!form.courseId) {
    ElMessage.warning('请选择所属课程')
    return
  }
  if (mode.value === 'manual' && !pickedSubjects.value.length) {
    ElMessage.warning('请至少选一道题')
    return
  }
  saving.value = true
  try {
    const payload: any = {
      examinationName: form.examinationName,
      durationMinute: form.durationMinute,
      gradeMode: form.gradeMode,
      maxExamCnt: form.maxExamCnt,
      status: 0,
      type: 0,
      courseId: form.courseId
    }
    if (mode.value === 'random') {
      payload.randomCount = form.randomCount
    } else {
      payload.subjects = pickedSubjects.value
    }
    if (editingId.value) {
      await updatePaper(editingId.value, payload)
      ElMessage.success('已保存修改（仍是草稿）')
    } else {
      await createPaper(payload)
      ElMessage.success('已保存为草稿，可到列表点「发布」')
    }
    dialog.value = false
    reload()
  } catch {
    /* 拦截器已提示 */
  } finally {
    saving.value = false
  }
}

onMounted(() => {
  reload()
  loadCourses()
  clock = setInterval(() => {
    nowTick.value = Date.now()
  }, 10000)
})

onUnmounted(() => {
  if (clock) clearInterval(clock)
})
</script>

<style scoped>
.paper-page {
  position: relative;
}

.title-cat {
  position: absolute;
  top: 14px;
  right: 22px;
  opacity: 0.9;
  pointer-events: none;
}

.pub-scope {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 8px;
  margin-bottom: 14px;
  padding: 9px 13px;
  background: #f3ecdb;
  border: 1px dashed #d8c8a8;
  border-radius: 7px;
  font-family: var(--kx-serif);
}

.pub-scope-label {
  font-size: 11px;
  letter-spacing: 0.16em;
  color: #7a3038;
  border: 1px solid rgba(122, 48, 56, 0.45);
  border-radius: 3px;
  padding: 0 6px;
  line-height: 1.6;
}

.pub-scope-course {
  font-size: 15px;
  font-weight: 700;
  letter-spacing: 0.05em;
  color: #2f4a3f;
}

.pub-scope-note {
  font-size: 12px;
  color: #7c7c6f;
  letter-spacing: 0.02em;
}

.paper-page .page-title {
  padding-right: 88px;
}

.paper-page .page-desc {
  max-width: 68ch;
  padding-right: 36px;
  margin-bottom: 18px;
}

.toolbar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 10px;
  margin-bottom: 18px;
}

.toolbar :deep(.el-button + .el-button) {
  margin-left: 0;
}

.search-input {
  width: 240px;
  max-width: 100%;
}

.new-paper-btn {
  margin-left: auto;
}

.exam-list-wrap {
  min-height: 160px;
  container-type: inline-size;
}

.exam-list {
  list-style: none;
  margin: 0;
  padding: 0;
  border-top: 1px solid #d8cfbc;
}

.exam-item {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  align-items: center;
  gap: 8px 18px;
  padding: 13px 6px 12px;
  border-bottom: 1px dashed #d8cfbc;
  transition: background-color 0.18s ease;
}

.exam-item:hover {
  background: rgba(47, 74, 63, 0.035);
}

.exam-main {
  min-width: 0;
}

.exam-head {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 5px 8px;
}

.exam-name {
  margin: 0;
  font-family: var(--kx-serif);
  font-size: 16px;
  font-weight: 700;
  letter-spacing: 0.02em;
  line-height: 1.45;
  color: var(--kx-ink);
  overflow-wrap: anywhere;
}

.exam-state,
.score-state {
  display: inline-flex;
  align-items: center;
  border: 1px solid transparent;
  border-radius: 999px;
  font-family: var(--kx-sans);
  font-size: 12px;
  font-weight: 600;
  line-height: 1.5;
  white-space: nowrap;
}

.exam-state {
  padding: 1px 9px;
  letter-spacing: 0.04em;
}

.score-state {
  gap: 5px;
  padding: 1px 9px;
  cursor: pointer;
  transition: border-color 0.18s ease, background-color 0.18s ease, transform 0.18s ease;
}

.score-state:hover {
  transform: translateY(-1px);
}

.score-state:focus-visible {
  outline: 2px solid #2f4a3f;
  outline-offset: 2px;
}

.score-state-label {
  opacity: 0.78;
}

.score-state-value {
  font-variant-numeric: tabular-nums;
}

.tone-info {
  background: #f0ece1;
  border-color: #d8cfbc;
  color: #5c5f58;
}

.tone-warning {
  background: #f7eedc;
  border-color: #ddc497;
  color: #82551d;
}

.tone-success {
  background: #e9f1e8;
  border-color: #bcd3c0;
  color: #326046;
}

.tone-danger {
  background: #f4e6e4;
  border-color: #ddbcb8;
  color: #77323a;
}

.exam-facts {
  display: flex;
  align-items: baseline;
  flex-wrap: wrap;
  gap: 4px 16px;
  margin-top: 7px;
  font-size: 12.5px;
  line-height: 1.55;
}

.fact {
  display: inline-flex;
  align-items: baseline;
  flex-wrap: wrap;
  gap: 2px 5px;
  min-width: 0;
}

.fact-course {
  font-weight: 600;
  color: #3f4a42;
}

.fact-k {
  color: #666b61;
}

.fact-v {
  font-weight: 600;
  color: #333a33;
  font-variant-numeric: tabular-nums;
}

.fact-muted {
  color: #666b61;
}

.fact-time {
  max-width: 100%;
}

.fact-id {
  color: #686d63;
  font-variant-numeric: tabular-nums;
  letter-spacing: 0.02em;
}

.time-sep {
  color: #878578;
  font-size: 12px;
}

.exam-actions {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  justify-content: flex-end;
  gap: 2px;
  justify-self: end;
  min-width: 0;
}

.exam-actions :deep(.el-button + .el-button) {
  margin-left: 0;
}

.exam-actions :deep(.el-button.is-link) {
  height: auto;
  padding: 4px 7px;
  font-size: 13px;
}

.exam-actions .muted {
  margin: 0 4px;
}

.exam-empty {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 6px;
  padding: 50px 16px 46px;
  border-top: 1px solid #d8cfbc;
  border-bottom: 1px dashed #d8cfbc;
  text-align: center;
}

.exam-empty-title {
  margin: 0;
  font-family: var(--kx-serif);
  font-size: 16px;
  font-weight: 700;
  color: #2f4a3f;
}

.exam-empty-desc {
  margin: 0 0 8px;
  max-width: 40ch;
  font-size: 13px;
  line-height: 1.7;
  color: #5f645b;
}

.list-foot {
  display: flex;
  justify-content: flex-end;
  margin-top: 18px;
}

@container (max-width: 520px) {
  .exam-item {
    grid-template-columns: minmax(0, 1fr);
    gap: 4px;
  }

  .exam-actions {
    justify-self: start;
    justify-content: flex-start;
    padding-top: 1px;
  }
}

@media (max-width: 1000px) {
  .list-foot {
    justify-content: center;
  }
}

@media (max-width: 640px) {
  .new-paper-btn {
    margin-left: 0;
  }

  .paper-page .page-desc {
    padding-right: 0;
  }
}

.time-text {
  color: #43483f;
  font-size: 13px;
}

.muted {
  color: #8b8a7e;
  font-size: 12px;
}

.state-hint {
  margin-left: 4px;
}

.tip {
  margin-left: 8px;
  color: #64685e;
  font-size: 12px;
}

.tip-block {
  margin-top: 4px;
  color: #64685e;
  font-size: 12px;
  line-height: 1.5;
}

.pc-empty {
  color: #64685e;
  margin: 4px 0;
  line-height: 1.7;
}

.cls-group {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 4px;
}

.cls-group :deep(.el-checkbox) {
  height: auto;
  margin-right: 0;
  white-space: normal;
}

.cls-meta {
  color: #64685e;
  font-size: 12px;
}

.bound-box {
  background: #f6f1e5;
  border: 1px solid #e0d7c4;
  border-radius: 10px;
  padding: 10px 14px;
  margin-bottom: 14px;
}

.bound-title {
  font-size: 13px;
  font-weight: 600;
  color: #43483f;
  margin-bottom: 6px;
}

.bound-row {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 4px 0;
  font-size: 13px;
}

.bound-name {
  flex: 1;
  color: #262b27;
}

.bound-time {
  color: #8b8a7e;
  font-size: 12px;
}

.qitem {
  border-bottom: 1px dashed #e0d7c4;
  padding: 12px 0;
}

.qhead {
  display: flex;
  gap: 8px;
  align-items: baseline;
  line-height: 1.6;
}

.idx {
  font-weight: 600;
}

.stem {
  flex: 1;
}

.score {
  color: #2f4a3f;
  font-size: 12px;
}

.opts {
  margin: 8px 0 6px 26px;
  color: #43483f;
}

.opt {
  line-height: 1.7;
  display: flex;
  gap: 4px;
  align-items: baseline;
}

.opt :deep(p) {
  display: inline;
  margin: 0;
}

.ans {
  margin-left: 26px;
  display: flex;
  gap: 10px;
  align-items: baseline;
  flex-wrap: wrap;
}

.analysis {
  color: #64685e;
  font-size: 12px;
}
</style>