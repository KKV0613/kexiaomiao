<template>
  <div class="page-card" v-loading="loading">
    <div class="take-head">
      <div>
        <h2 class="page-title" style="margin-bottom: 4px">{{ exam?.examName || '答题' }}</h2>
        <p class="page-desc">
          共 {{ exam?.questions?.length || 0 }} 题 · 满分 {{ exam?.totalScore }} 分 · 时长 {{ exam?.durationMinute || '不限' }} 分钟
        </p>
      </div>
      <div class="take-right">
        <el-tag v-if="exam?.deadline" :type="leftSeconds < 300 ? 'danger' : 'warning'" size="large">
          剩余 {{ countdown }}
        </el-tag>
        <el-tag v-else type="info" size="large">不限时</el-tag>
        <el-tag type="info" size="large">已答 {{ answeredCount }}/{{ exam?.questions?.length || 0 }}</el-tag>
        <el-button type="primary" :loading="submitting" @click="onSubmit()">交卷</el-button>
      </div>
    </div>

    <div v-for="(q, i) in exam?.questions || []" :key="`${q.type}-${q.id}`" class="qcard">
      <div class="qhead">
        <el-tag size="small">{{ q.typeName }}</el-tag>
        <span class="idx">{{ i + 1 }}.</span>
        <span class="stem" v-html="q.subjectName"></span>
        <span class="score">{{ q.score }} 分</span>
      </div>

      <!-- 单选 -->
      <el-radio-group
        v-if="q.type === 0"
        v-model="answers[keyOf(q)]"
        class="optgroup"
        @change="(v: any) => persist(q, v)"
      >
        <el-radio v-for="o in q.options" :key="o.id" :value="o.optionName">
          <b>{{ o.optionName }}.</b> <span v-html="o.optionContent"></span>
        </el-radio>
      </el-radio-group>

      <!-- 多选 -->
      <el-checkbox-group
        v-else-if="q.type === 3"
        v-model="multi[keyOf(q)]"
        class="optgroup"
        @change="(v: any) => persistMulti(q, v)"
      >
        <el-checkbox v-for="o in q.options" :key="o.id" :value="o.optionName">
          <b>{{ o.optionName }}.</b> <span v-html="o.optionContent"></span>
        </el-checkbox>
      </el-checkbox-group>

      <!-- 判断 -->
      <el-radio-group
        v-else-if="q.type === 2"
        v-model="answers[keyOf(q)]"
        class="optgroup"
        @change="(v: any) => persist(q, v)"
      >
        <el-radio value="1">正确</el-radio>
        <el-radio value="0">错误</el-radio>
      </el-radio-group>

      <!-- 填空 -->
      <el-input
        v-else-if="q.type === 4"
        v-model="answers[keyOf(q)]"
        class="optgroup"
        placeholder="填写答案，多个空用 | 分隔"
        @blur="persist(q, answers[keyOf(q)])"
      />

      <!-- 简答 -->
      <el-input
        v-else
        v-model="answers[keyOf(q)]"
        type="textarea"
        :rows="4"
        class="optgroup"
        placeholder="请输入作答内容（简答题由教师或 AI 复核给分）"
        @blur="persist(q, answers[keyOf(q)])"
      />
    </div>

    <div class="footer-bar">
      <el-button :loading="submitting" type="primary" size="large" @click="onSubmit()">交卷并查看成绩</el-button>
    </div>

    <el-dialog v-model="resultVisible" title="交卷结果" width="680px" :close-on-click-modal="false">
      <div class="result-head">
        <div class="big">{{ result?.score }}<span class="unit">/ {{ result?.totalScore }}</span></div>
        <div class="meta">
          答对 {{ result?.correctNumber }} 题 · 答错 {{ result?.inCorrectNumber }} 题
          <span v-if="result?.pendingManual"> · {{ result.pendingManual }} 道主观题待复核</span>
        </div>
      </div>
      <el-table :data="result?.details || []" size="small" max-height="360">
        <el-table-column label="题目" min-width="240">
          <template #default="{ row }">{{ plain(row.subjectName) }}</template>
        </el-table-column>
        <el-table-column prop="typeName" label="题型" width="90" />
        <el-table-column label="我的答案" width="130">
          <template #default="{ row }">{{ plain(row.answer) || '—' }}</template>
        </el-table-column>
        <el-table-column label="正确答案" width="130">
          <template #default="{ row }">{{ plain(row.rightAnswer) || '—' }}</template>
        </el-table-column>
        <el-table-column label="得分" width="90">
          <template #default="{ row }">
            <span :class="row.markStatus === 1 ? (row.correct ? 'ok' : 'bad') : 'pending'">
              {{ row.score }}/{{ row.fullScore }}
            </span>
          </template>
        </el-table-column>
      </el-table>
      <template #footer>
        <el-button @click="backToList">返回试卷列表</el-button>
        <el-button type="primary" @click="goRecords">查看我的成绩</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, onUnmounted, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import { saveAnswer, startExam, submitExam } from '@/api'

const route = useRoute()
const router = useRouter()
const loading = ref(false)
const submitting = ref(false)
const exam = ref<any>(null)
const result = ref<any>(null)
const resultVisible = ref(false)
const answers = reactive<Record<string, string>>({})
const multi = reactive<Record<string, string[]>>({})
const leftSeconds = ref(0)
let timer: any = null
let autoSubmitted = false

const keyOf = (q: any) => `${q.type}-${q.id}`

const answeredCount = computed(() => {
  const list = exam.value?.questions || []
  return list.filter((q: any) => {
    const k = keyOf(q)
    const v = q.type === 3 ? (multi[k] || []).join('') : answers[k]
    return v && String(v).length > 0
  }).length
})

const countdown = computed(() => {
  const s = leftSeconds.value
  const m = Math.floor(s / 60)
  const sec = s % 60
  return `${String(m).padStart(2, '0')}:${String(sec).padStart(2, '0')}`
})

function plain(s?: string) {
  return (s || '').replace(/<[^>]+>/g, '').replace(/&ldquo;|&rdquo;/g, '"').trim()
}

function hydrate(data: any) {
  exam.value = data
  answers_store(data)
}

function answers_store(data: any) {
  const saved = data.savedAnswers || {}
  for (const q of data.questions || []) {
    const k = keyOf(q)
    const v = saved[q.id] ?? saved[String(q.id)]
    if (v == null) continue
    if (q.type === 3) {
      multi[k] = String(v).split('')
    } else {
      answers[k] = String(v)
    }
  }
}

async function persist(q: any, value: any) {
  if (!exam.value?.recordId) return
  try {
    await saveAnswer({
      recordId: exam.value.recordId,
      subjectId: q.id,
      type: q.type,
      answer: value == null ? '' : String(value)
    })
  } catch {
    // 自动保存失败不打断作答
  }
}

function persistMulti(q: any, value: string[]) {
  const sorted = [...(value || [])].sort().join('')
  answers[keyOf(q)] = sorted
  persist(q, sorted)
}

/** R3：倒计时到 0（到达考试时长或试卷截止时间）→ 自动提交；后端也会按截止时间自动收卷兜底 */
async function onSubmit(auto = false) {
  if (!exam.value?.recordId || submitting.value) return
  submitting.value = true
  try {
    const res = await submitExam(exam.value.recordId)
    result.value = res.data.data
    resultVisible.value = true
    if (timer) { clearInterval(timer); timer = null }
    if (auto) ElMessage.success('时间到，已自动交卷')
  } catch (e: any) {
    if (auto) {
      // 后端可能已按截止时间自动收卷（此时 submit 会提示"该答卷已交卷"）→ 引导去成绩页查看
      if (timer) { clearInterval(timer); timer = null }
      ElMessage.warning('时间到，系统已自动收卷，可到「我的成绩」查看')
      router.push('/records')
    }
  } finally {
    submitting.value = false
  }
}

function backToList() {
  resultVisible.value = false
  router.push('/papers')
}

function goRecords() {
  resultVisible.value = false
  router.push('/records')
}

onMounted(async () => {
  loading.value = true
  try {
    const res = await startExam(route.params.id as string)
    hydrate(res.data.data)
    if (exam.value?.deadline) {
      const end = new Date(exam.value.deadline).getTime()
      const tick = () => {
        leftSeconds.value = Math.max(0, Math.floor((end - Date.now()) / 1000))
        if (leftSeconds.value === 0) {
          if (timer) { clearInterval(timer); timer = null }
          if (!autoSubmitted) {
            autoSubmitted = true
            ElMessage.warning('时间到，正在自动交卷…')
            onSubmit(true)
          }
        }
      }
      tick()
      timer = setInterval(tick, 1000)
    }
  } catch {
    // 未到开考时间 / 已截止 / 未发布到本班：拦截器已提示具体原因，回到试卷列表
    verifyAndBack()
  } finally {
    loading.value = false
  }
})

function verifyAndBack() {
  setTimeout(() => router.push('/papers'), 600)
}

onUnmounted(() => {
  if (timer) clearInterval(timer)
})
</script>

<style scoped>
.take-head {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 16px;
  border-bottom: 1px solid #e5e7eb;
  padding-bottom: 14px;
  margin-bottom: 8px;
}

.take-right {
  display: flex;
  gap: 10px;
  align-items: center;
  flex-wrap: wrap;
}

.qcard {
  padding: 16px 0;
  border-bottom: 1px dashed #e5e7eb;
}

.qhead {
  display: flex;
  gap: 8px;
  align-items: baseline;
  line-height: 1.7;
}

.idx {
  font-weight: 600;
}

.stem {
  flex: 1;
  color: #1f2937;
}

.score {
  color: #6366f1;
  font-size: 12px;
}

.optgroup {
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin: 10px 0 0 26px;
  align-items: flex-start;
}

/* 底座题库的选项/题干带 <p> 块级标签，这里是行内文字排版：去掉块级换行与外边距，避免 A. 和内容错位 */
.optgroup :deep(.el-radio),
.optgroup :deep(.el-checkbox) {
  height: auto;
  max-width: 100%;
  margin-right: 0;
  align-items: flex-start;
  white-space: normal;
}

.optgroup :deep(.el-radio__input),
.optgroup :deep(.el-checkbox__input) {
  margin-top: 5px;
}

.optgroup :deep(.el-radio__label),
.optgroup :deep(.el-checkbox__label) {
  display: inline;
  line-height: 1.7;
  color: #1f2937;
  font-size: 14px;
}

.optgroup :deep(.el-radio__label p),
.optgroup :deep(.el-checkbox__label p),
.stem :deep(p) {
  display: inline;
  margin: 0;
}

.footer-bar {
  display: flex;
  justify-content: center;
  padding: 22px 0 6px;
}

.result-head {
  text-align: center;
  margin-bottom: 14px;
}

.big {
  font-size: 42px;
  font-weight: 700;
  color: #4f46e5;
}

.unit {
  font-size: 16px;
  color: #94a3b8;
  font-weight: 400;
}

.meta {
  color: #64748b;
  font-size: 13px;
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