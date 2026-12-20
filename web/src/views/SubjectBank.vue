<template>
  <div class="page-card">
    <h2 class="page-title">题库管理</h2>
    <p class="page-desc">
      数据由独立的题库服务 kxm-question 提供（五张题型表 + exam_subjects 索引表统一题型），
      测验服务组卷时通过 OpenFeign 向它取题，不跨库读表。
    </p>

    <el-row :gutter="12" class="stats">
      <el-col :span="4"><div class="stat"><div class="num">{{ stats.single ?? 0 }}</div><div class="lbl">单选题</div></div></el-col>
      <el-col :span="4"><div class="stat"><div class="num">{{ stats.multiple ?? 0 }}</div><div class="lbl">多选题</div></div></el-col>
      <el-col :span="4"><div class="stat"><div class="num">{{ stats.judgement ?? 0 }}</div><div class="lbl">判断题</div></div></el-col>
      <el-col :span="4"><div class="stat"><div class="num">{{ stats.fillBlank ?? 0 }}</div><div class="lbl">填空题</div></div></el-col>
      <el-col :span="4"><div class="stat"><div class="num">{{ stats.shortAnswer ?? 0 }}</div><div class="lbl">简答题</div></div></el-col>
      <el-col :span="4"><div class="stat total"><div class="num">{{ stats.total ?? 0 }}</div><div class="lbl">题目总数</div></div></el-col>
    </el-row>

    <div class="toolbar">
      <el-radio-group v-model="type" @change="onTypeChange">
        <el-radio-button :value="0">单选</el-radio-button>
        <el-radio-button :value="3">多选</el-radio-button>
        <el-radio-button :value="2">判断</el-radio-button>
        <el-radio-button :value="4">填空</el-radio-button>
        <el-radio-button :value="1">简答</el-radio-button>
      </el-radio-group>
      <el-input v-model="keyword" placeholder="按题干搜索" clearable style="width: 240px" @keyup.enter="reload" />
      <el-button type="primary" @click="reload">查询</el-button>
      <el-button @click="openCreate">新增题目</el-button>
    </div>

    <el-table :data="rows" v-loading="loading" style="width: 100%">
      <el-table-column prop="id" label="ID" width="70" />
      <el-table-column label="题干" min-width="320">
        <template #default="{ row }">
          <div class="stem">{{ plain(row.subjectName) }}</div>
        </template>
      </el-table-column>
      <el-table-column prop="score" label="分值" width="70" />
      <el-table-column label="答案" width="120">
        <template #default="{ row }">
          <el-tag size="small" type="success">{{ plain(row.answer) }}</el-tag>
        </template>
      </el-table-column>
      <el-table-column label="选项" width="90">
        <template #default="{ row }">
          <span class="muted">{{ row.options?.length || 0 }} 个</span>
        </template>
      </el-table-column>
      <el-table-column label="操作" width="150">
        <template #default="{ row }">
          <el-button link type="primary" @click="openEdit(row)">编辑</el-button>
          <el-button link type="danger" @click="onDelete(row)">删除</el-button>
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

    <el-dialog v-model="dialog" :title="editingId === null ? '新增题目' : `编辑题目 #${editingId}`" width="620px">
      <el-form :model="form" label-width="90px">
        <el-form-item label="题型">
          <el-select v-model="form.type" style="width: 160px" :disabled="editingId !== null">
            <el-option :value="0" label="单选题" />
            <el-option :value="3" label="多选题" />
            <el-option :value="2" label="判断题" />
            <el-option :value="4" label="填空题" />
            <el-option :value="1" label="简答题" />
          </el-select>
          <span v-if="editingId !== null" class="muted" style="margin-left: 8px">题型不可修改</span>
        </el-form-item>
        <el-form-item label="题干">
          <el-input v-model="form.subjectName" type="textarea" :rows="2" placeholder="支持纯文本，也兼容底座带 <p> 的 HTML" />
        </el-form-item>
        <el-form-item label="参考答案">
          <el-input v-model="form.answer" :placeholder="answerHint" />
        </el-form-item>
        <el-form-item label="分值">
          <el-input-number v-model="form.score" :min="1" :max="100" />
        </el-form-item>
        <el-form-item label="难度等级">
          <el-input-number v-model="form.level" :min="1" :max="5" />
          <span class="muted" style="margin-left: 8px">1 最易 ~ 5 最难</span>
        </el-form-item>
        <el-form-item label="知识点">
          <el-select v-model="form.categoryId" clearable placeholder="可不选" style="width: 220px">
            <el-option v-for="c in categories" :key="c.id" :value="c.id" :label="c.categoryName" />
          </el-select>
        </el-form-item>
        <el-form-item label="解析">
          <el-input v-model="form.analysis" type="textarea" :rows="2" />
        </el-form-item>

        <template v-if="form.type === 0 || form.type === 3">
          <el-form-item v-for="(opt, i) in form.options" :key="i" :label="'选项 ' + opt.optionName">
            <el-input v-model="opt.optionContent" placeholder="选项内容" />
          </el-form-item>
          <el-form-item label=" ">
            <el-button link type="primary" @click="addOption">+ 增加一个选项</el-button>
          </el-form-item>
        </template>
      </el-form>
      <template #footer>
        <el-button @click="dialog = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="onSave">保存</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import {
  createSubject,
  deleteSubject,
  fetchSubjectCategories,
  fetchSubjectDetail,
  fetchSubjectStats,
  fetchSubjects,
  updateSubject,
  type QuestionVO
} from '@/api'

const rows = ref<QuestionVO[]>([])
const total = ref(0)
const pageNum = ref(1)
const pageSize = ref(10)
const type = ref(0)
const keyword = ref('')
const loading = ref(false)
const stats = ref<Record<string, number>>({})
const dialog = ref(false)
const saving = ref(false)
const editingId = ref<number | null>(null)
const originalOptionCount = ref(0)
const categories = ref<{ id: number; categoryName: string }[]>([])

const form = reactive<any>({
  type: 0,
  subjectName: '',
  answer: '',
  score: 5,
  level: 1,
  categoryId: null,
  analysis: '',
  options: [
    { optionName: 'A', optionContent: '' },
    { optionName: 'B', optionContent: '' },
    { optionName: 'C', optionContent: '' },
    { optionName: 'D', optionContent: '' }
  ]
})

const answerHint = computed(() => {
  switch (form.type) {
    case 0: return '填选项字母，如 C'
    case 3: return '多个字母，如 ABD'
    case 2: return '1 = 正确，0 = 错误'
    case 4: return '多个空用 | 分隔'
    default: return '参考答案/评分要点'
  }
})

function plain(s?: string) {
  return (s || '').replace(/<[^>]+>/g, '').replace(/&ldquo;|&rdquo;/g, '"').trim()
}

async function loadStats() {
  const res = await fetchSubjectStats()
  stats.value = res.data.data || {}
}

async function reload() {
  loading.value = true
  try {
    const res = await fetchSubjects({
      type: type.value,
      pageNum: pageNum.value,
      pageSize: pageSize.value,
      keyword: keyword.value || undefined
    })
    rows.value = res.data.data.list || []
    total.value = res.data.data.total || 0
  } finally {
    loading.value = false
  }
}

function onTypeChange() {
  pageNum.value = 1
  reload()
}

function onPage(p: number) {
  pageNum.value = p
  reload()
}

function addOption() {
  const idx = form.options.length
  form.options.push({ optionName: String.fromCharCode(65 + idx), optionContent: '' })
}

function openCreate() {
  editingId.value = null
  originalOptionCount.value = 0
  form.type = type.value
  form.subjectName = ''
  form.answer = ''
  form.score = 5
  form.level = 1
  form.categoryId = null
  form.analysis = ''
  form.options = ['A', 'B', 'C', 'D'].map((n) => ({ optionName: n, optionContent: '' }))
  dialog.value = true
}

async function openEdit(row: QuestionVO) {
  let detail = row
  try {
    const res = await fetchSubjectDetail(row.type, row.id)
    if (res.data.data) detail = res.data.data
  } catch {
    return
  }
  editingId.value = detail.id
  originalOptionCount.value = detail.options?.length || 0
  form.type = detail.type
  form.subjectName = detail.subjectName || ''
  form.answer = detail.answer || ''
  form.score = detail.score || 5
  form.level = detail.level || 1
  form.categoryId = detail.categoryId ?? null
  form.analysis = detail.analysis || ''
  const opts = (detail.options || []).map((o) => ({ optionName: o.optionName, optionContent: o.optionContent }))
  form.options = opts.length
    ? opts
    : ['A', 'B', 'C', 'D'].map((n) => ({ optionName: n, optionContent: '' }))
  dialog.value = true
}

async function onSave() {
  if (!form.subjectName || !form.subjectName.trim()) {
    ElMessage.warning('题干不能为空')
    return
  }
  if (!form.answer || !form.answer.trim()) {
    ElMessage.warning('参考答案不能为空')
    return
  }
  const isChoice = form.type === 0 || form.type === 3
  const opts = isChoice
    ? form.options.filter((o: any) => o.optionContent && o.optionContent.trim())
    : []
  if (isChoice) {
    if (editingId.value !== null) {
      if (originalOptionCount.value > 0 && opts.length === 0) {
        ElMessage.warning('选项内容不能为空')
        return
      }
    } else if (opts.length === 0) {
      ElMessage.warning('请至少填写一个选项')
      return
    }
  }
  saving.value = true
  try {
    const payload: any = {
      type: form.type,
      subjectName: form.subjectName,
      answer: form.answer,
      score: form.score,
      level: form.level,
      categoryId: form.categoryId,
      analysis: form.analysis
    }
    if (isChoice) {
      // 编辑时若原题本来就没有选项且本次也没填，传 null（不传）表示保持原选项集合不变
      if (opts.length > 0) payload.options = opts
    }
    if (editingId.value !== null) {
      await updateSubject(form.type, editingId.value, payload)
      ElMessage.success('已更新')
    } else {
      await createSubject(payload)
      ElMessage.success('已保存')
    }
    dialog.value = false
    await loadStats()
    await reload()
  } catch {
    // 错误提示由 request 拦截器统一弹出
  } finally {
    saving.value = false
  }
}

async function onDelete(row: QuestionVO) {
  try {
    await ElMessageBox.confirm(`确定删除题目 #${row.id}？`, '提示', { type: 'warning' })
  } catch {
    return
  }
  try {
    await deleteSubject(row.type, row.id)
    ElMessage.success('已删除')
    await loadStats()
    await reload()
  } catch {
    // 被试卷引用时会提示「题目已被试卷引用，不能删除」，由拦截器统一弹出
  }
}

onMounted(async () => {
  try {
    const c = await fetchSubjectCategories(-1)
    categories.value = c.data.data || []
  } catch {
    categories.value = []
  }
  await loadStats()
  await reload()
})
</script>

<style scoped>
.stats {
  margin-bottom: 16px;
}

.stat {
  background: #f8fafc;
  border: 1px solid #e2e8f0;
  border-radius: 10px;
  padding: 12px 14px;
}

.stat.total {
  background: linear-gradient(135deg, #eef2ff, #ecfeff);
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

.toolbar {
  display: flex;
  gap: 10px;
  align-items: center;
  margin-bottom: 14px;
  flex-wrap: wrap;
}

.stem {
  line-height: 1.5;
  color: #1f2937;
}

.muted {
  color: #94a3b8;
  font-size: 12px;
}
</style>