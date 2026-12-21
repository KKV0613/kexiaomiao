<template>
  <div>
    <div class="page-card" v-loading="loading">
      <el-page-header content="课程详情" @back="$router.back()" />
      <div class="detail" v-if="course">
        <div class="detail-head">
          <h2>
            {{ course.courseName }}
            <el-tag :type="course.courseStatus === 0 ? 'success' : 'info'" size="small" class="st">
              {{ course.courseStatus === 0 ? '已上架' : '未上架' }}
            </el-tag>
          </h2>
          <div v-if="canManage || canAskQa" class="ops">
            <el-button v-if="canAskQa" type="primary" @click="goQa">问本课小喵</el-button>
            <el-button v-if="canManage" @click="openEdit">编辑课程</el-button>
            <el-button v-if="canManage && course.courseStatus !== 0" type="success" @click="onPublish">上架</el-button>
            <el-button v-else-if="canManage" type="warning" @click="onUnpublish">下架</el-button>
            <el-button v-if="canManage" type="danger" plain @click="onDeleteCourse">删除课程</el-button>
          </div>
        </div>
        <p class="desc">{{ course.courseDescription || '暂无描述' }}</p>
        <el-descriptions :column="3" border size="small">
          <el-descriptions-item label="教师">{{ course.teacher || '-' }}</el-descriptions-item>
          <el-descriptions-item label="学院">{{ course.college || '-' }}</el-descriptions-item>
          <el-descriptions-item label="专业">{{ course.major || '-' }}</el-descriptions-item>
          <el-descriptions-item label="分类">{{ course.cateName || '-' }}</el-descriptions-item>
          <el-descriptions-item label="标签">
            <template v-if="course.tags">
              <el-tag v-for="t in splitTags(course.tags)" :key="t" size="small" type="info" class="tag">{{ t }}</el-tag>
            </template>
            <span v-else>-</span>
          </el-descriptions-item>
          <el-descriptions-item label="难度">{{ course.level }}</el-descriptions-item>
          <el-descriptions-item label="创建人">{{ course.creator || '-' }}</el-descriptions-item>
          <el-descriptions-item label="大纲要点" :span="2">{{ course.simpleDesc || '-' }}</el-descriptions-item>
        </el-descriptions>

        <el-alert
          v-if="canManage && course.courseStatus !== 0"
          class="tip"
          type="info"
          :closable="false"
          show-icon
          title="当前课程未上架：只有你和管理员能看到。编排好章节、上传课件后点右上角「上架」，学生与未登录访客才看得到。"
        />
      </div>
      <el-result
        v-else-if="courseError"
        icon="warning"
        title="无法查看该课程"
        :sub-title="courseError"
      />
    </div>

    <div class="page-card" style="margin-top: 16px" v-if="course">
      <div class="sec-head">
        <div>
          <h3 class="page-title">章节结构</h3>
          <p class="page-desc">按顺序编排章节，写明学习目标并标注难度标签；上架后学生可见。</p>
        </div>
        <el-button v-if="canManage" type="primary" @click="openChapterCreate">新增章节</el-button>
      </div>
      <el-empty v-if="!chapters.length" description="该课程还没有章节" />
      <div v-else class="chapters">
        <div v-for="(c, i) in chapters" :key="c.id" class="chapter">
          <div class="ch-idx">{{ i + 1 }}</div>
          <div class="ch-body">
            <div class="ch-title">
              {{ c.title }}
              <el-tag size="small" :type="chTagType(c.level)" class="ch-level">{{ chLevelText(c.level) }}</el-tag>
            </div>
            <div class="ch-desc">{{ c.chapterDesc || '暂无学习目标说明' }}</div>
          </div>
          <div v-if="canManage" class="ch-ops">
            <el-button link type="primary" @click="openChapterEdit(c)">编辑</el-button>
            <el-button link type="danger" @click="onDeleteChapter(c)">删除</el-button>
          </div>
        </div>
      </div>
    </div>

    <div class="page-card" style="margin-top: 16px" v-if="course">
      <div class="kb-head">
        <div>
          <h3 class="page-title">课件与知识库</h3>
          <p class="page-desc">
            支持 PDF / DOCX / PPTX / TXT / MD。上传后由 AI 服务异步解析、切分并写入向量库，
            下方状态会自动刷新；失败的可以重试。
          </p>
        </div>
        <el-upload
          v-if="canWrite"
          :show-file-list="false"
          :auto-upload="false"
          :disabled="uploading"
          :on-change="onPickUpload"
        >
          <el-button type="primary" :loading="uploading">上传课件</el-button>
        </el-upload>
      </div>

      <div
        v-if="uploadTrack.active"
        class="upload-track"
        :class="{ 'is-error': uploadTrack.status === 'FAILED', 'is-done': uploadTrack.status === 'SUCCESS' }"
      >
        <div class="upload-track-head">
          <div class="upload-track-title">
            <span class="upload-track-name">{{ uploadTrack.fileName }}</span>
            <span class="upload-track-state">{{ uploadTrackText }}</span>
          </div>
          <el-button v-if="!uploadTrackRunning" link size="small" @click="dismissUploadTrack">关闭</el-button>
        </div>
        <div v-if="uploadTrackIndeterminate" class="upload-bar" aria-label="后台解析中">
          <span></span>
        </div>
        <el-progress
          v-else
          :percentage="uploadTrackPercent"
          :stroke-width="8"
          :color="uploadTrackColor"
          :show-text="false"
        />
      </div>

      <el-alert
        v-if="!canWrite && !materials.length && !matLoading"
        :type="matError === 'forbidden' ? 'warning' : 'info'"
        :closable="false"
        show-icon
        :title="materialAlert.title"
        :description="materialAlert.description"
      />

      <el-table v-else :data="materials" v-loading="matLoading" size="small">
        <el-table-column label="文件名" min-width="200">
          <template #default="{ row }">
            <el-button
              link
              type="primary"
              class="file-link"
              :title="`点击预览：${row.fileName}`"
              @click="openPreview(row)"
            >
              {{ row.fileName }}
            </el-button>
          </template>
        </el-table-column>
        <el-table-column prop="ext" label="格式" width="80" />
        <el-table-column label="大小" width="100">
          <template #default="{ row }">{{ sizeText(row.sizeBytes) }}</template>
        </el-table-column>
        <el-table-column label="版本" width="70">
          <template #default="{ row }">v{{ row.version }}</template>
        </el-table-column>
        <el-table-column label="解析状态" width="150">
          <template #default="{ row }">
            <el-tooltip
              v-if="row.status === 'FAILED' && row.errorMsg"
              :content="row.errorMsg"
              placement="top"
            >
              <el-tag type="danger" size="small">失败</el-tag>
            </el-tooltip>
            <el-tag v-else :type="statusTag(row.status)" size="small">
              {{ statusText(row.status) }}
            </el-tag>
            <span v-if="row.status === 'SUCCESS' && row.chunkCount" class="chunk">
              {{ row.chunkCount }} 片
            </span>
          </template>
        </el-table-column>
        <el-table-column prop="uploaderName" label="上传人" width="90" />
        <el-table-column prop="createTime" label="上传时间" width="160" />
        <el-table-column label="操作" width="230" fixed="right">
          <template #default="{ row }">
            <div class="row-ops">
              <el-button link type="primary" size="small" @click="download(row)">下载</el-button>
              <el-upload
                v-if="canWrite"
                :show-file-list="false"
                :auto-upload="false"
                :disabled="uploading"
                :on-change="(f: any) => onPickReplace(row, f)"
              >
                <el-button link type="primary" size="small">替换</el-button>
              </el-upload>
              <el-button v-if="canWrite" link type="primary" size="small" @click="reindex(row)">重建</el-button>
              <el-button v-if="canWrite" link type="danger" size="small" @click="remove(row)">删除</el-button>
            </div>
          </template>
        </el-table-column>
      </el-table>

      <div class="pager" v-if="total > pageSize">
        <el-pagination
          layout="prev, pager, next, total"
          :total="total"
          :page-size="pageSize"
          :current-page="pageNum"
          @current-change="onPage"
        />
      </div>
    </div>

    <!-- 编辑课程 -->
    <el-dialog v-model="editDialog" title="编辑课程" width="620px">
      <el-form :model="editForm" label-width="90px">
        <el-form-item label="课程名称" required>
          <el-input v-model="editForm.courseName" maxlength="128" show-word-limit />
        </el-form-item>
        <el-form-item label="分类">
          <el-select v-model="editForm.cateName" filterable allow-create default-first-option clearable style="width: 220px">
            <el-option v-for="c in categories" :key="c" :value="c" :label="c" />
          </el-select>
        </el-form-item>
        <el-form-item label="标签">
          <el-input v-model="editForm.tags" placeholder="多个标签用逗号分隔" />
        </el-form-item>
        <el-form-item label="难度">
          <el-select v-model="editForm.level" style="width: 160px">
            <el-option :value="1" label="1 入门" />
            <el-option :value="2" label="2 较易" />
            <el-option :value="3" label="3 中等" />
            <el-option :value="4" label="4 较难" />
            <el-option :value="5" label="5 挑战" />
          </el-select>
        </el-form-item>
        <el-form-item label="学院">
          <el-input v-model="editForm.college" />
        </el-form-item>
        <el-form-item label="专业">
          <el-input v-model="editForm.major" />
        </el-form-item>
        <el-form-item label="授课教师">
          <el-input v-model="editForm.teacher" />
        </el-form-item>
        <el-form-item label="课程简介">
          <el-input v-model="editForm.courseDescription" type="textarea" :rows="3" />
        </el-form-item>
        <el-form-item label="大纲要点">
          <el-input v-model="editForm.simpleDesc" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="editDialog = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="onSaveEdit">保存</el-button>
      </template>
    </el-dialog>

    <!-- 新增 / 编辑章节 -->
    <el-dialog v-model="chapterDialog" :title="chapterEditingId === null ? '新增章节' : '编辑章节'" width="520px">
      <el-form :model="chapterForm" label-width="90px">
        <el-form-item label="章节标题" required>
          <el-input v-model="chapterForm.title" maxlength="128" placeholder="如：第一章 绪论" />
        </el-form-item>
        <el-form-item label="学习目标">
          <el-input v-model="chapterForm.chapterDesc" type="textarea" :rows="2" maxlength="255" placeholder="学完本章应掌握什么" />
        </el-form-item>
        <el-form-item label="难度标签">
          <el-select v-model="chapterForm.level" style="width: 160px">
            <el-option :value="1" label="基础" />
            <el-option :value="2" label="进阶" />
            <el-option :value="3" label="挑战" />
          </el-select>
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="chapterDialog = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="onSaveChapter">保存</el-button>
      </template>
    </el-dialog>

    <!-- 课件预览：PDF 页内嵌浏览，TXT / MD 直接显示文本 -->
    <el-dialog
      v-model="previewDialog"
      :title="previewTitle"
      width="min(1040px, 94vw)"
      top="5vh"
      destroy-on-close
      class="preview-dialog"
      @closed="onPreviewClosed"
    >
      <div class="preview-toolbar">
        <span class="preview-meta">
          {{ previewRow?.ext?.toUpperCase() || '文件' }} · 点击文件名即可在这里预览
        </span>
        <div class="preview-ops">
          <el-button size="small" :loading="previewLoading" @click="reloadPreview">刷新</el-button>
          <el-button size="small" type="primary" @click="download(previewRow)">下载原文件</el-button>
        </div>
      </div>
      <div v-loading="previewLoading" class="preview-body">
        <iframe
          v-if="previewKind === 'pdf' && previewUrl"
          :src="previewUrl"
          class="preview-frame"
          :title="previewTitle"
        />
        <pre v-else-if="previewKind === 'text'" class="preview-text">{{ previewText }}</pre>
        <el-empty v-else-if="!previewLoading" :description="previewHint || '暂时无法预览'">
          <el-button type="primary" @click="download(previewRow)">下载查看</el-button>
        </el-empty>
      </div>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage, ElMessageBox } from 'element-plus'
import {
  createChapter,
  deleteChapter,
  deleteCourse,
  deleteMaterial,
  fetchChapters,
  fetchCourseCategories,
  fetchCourseDetail,
  fetchMaterialUrl,
  fetchMaterials,
  publishCourse,
  reindexMaterial,
  replaceMaterial,
  unpublishCourse,
  updateChapter,
  updateCourse,
  uploadMaterial
} from '@/api'
import type { MaterialVO } from '@/api'
import { useUserStore } from '@/stores/user'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const course = ref<any>(null)
const courseError = ref('')
const chapters = ref<any[]>([])
const loading = ref(false)
const categories = ref<string[]>([])

const materials = ref<MaterialVO[]>([])
const matLoading = ref(false)
const matError = ref<'' | 'forbidden' | 'failed'>('')
const uploading = ref(false)
const pageNum = ref(1)
const pageSize = 10
const total = ref(0)
const courseId = computed(() => route.params.id as string)

// 上传/解析进度：上传阶段用真实百分比，后台解析阶段用流动进度条并随轮询更新
const uploadTrack = reactive<{
  active: boolean
  fileName: string
  status: '' | 'uploading' | 'QUEUED' | 'PARSING' | 'INDEXING' | 'SUCCESS' | 'FAILED'
  percent: number
  chunks: number
  errorMsg: string
  materialId: number | null
}>({
  active: false,
  fileName: '',
  status: '',
  percent: 0,
  chunks: 0,
  errorMsg: '',
  materialId: null
})
let uploadHideTimer: number | undefined

const uploadTrackRunning = computed(
  () => uploadTrack.active && ['uploading', 'QUEUED', 'PARSING', 'INDEXING'].includes(uploadTrack.status)
)
const uploadTrackIndeterminate = computed(() =>
  ['QUEUED', 'PARSING', 'INDEXING'].includes(uploadTrack.status)
)
const uploadTrackPercent = computed(() => {
  if (uploadTrack.status === 'uploading') return Math.min(99, Math.max(0, uploadTrack.percent))
  if (uploadTrack.status === 'SUCCESS' || uploadTrack.status === 'FAILED') return 100
  return 50
})
const uploadTrackColor = computed(() => {
  if (uploadTrack.status === 'SUCCESS') return '#2f6b4f'
  if (uploadTrack.status === 'FAILED') return '#b44b3c'
  return '#2f4a3f'
})
const uploadTrackText = computed(() => {
  switch (uploadTrack.status) {
    case 'uploading':
      return `上传中 ${Math.min(99, Math.max(0, uploadTrack.percent))}%`
    case 'QUEUED':
      return '排队等待解析…'
    case 'PARSING':
      return '正在解析文档…'
    case 'INDEXING':
      return '正在切分并写入向量库…'
    case 'SUCCESS':
      return uploadTrack.chunks ? `解析完成，共 ${uploadTrack.chunks} 片` : '解析完成'
    case 'FAILED': {
      const msg = uploadTrack.errorMsg || ''
      if (!msg) return '解析失败，可点下方「重建」重试'
      return msg.startsWith('上传失败') ? msg : `解析失败：${msg}`
    }
    default:
      return ''
  }
})

// 课件预览
const previewDialog = ref(false)
const previewRow = ref<MaterialVO | null>(null)
const previewUrl = ref('')
const previewText = ref('')
const previewKind = ref<'' | 'pdf' | 'text' | 'unsupported'>('')
const previewLoading = ref(false)
const previewHint = ref('')
let previewReqSeq = 0
const PREVIEW_TEXT_EXT = ['txt', 'md']
const previewTitle = computed(() =>
  previewRow.value ? `课件预览 · ${previewRow.value.fileName}` : '课件预览'
)

// 归属判定与后端一致：管理员全量；教师仅自己课程（ownerId，空则回退 creator）；学生与访客只读
const isOwner = computed(() => {
  const c = course.value
  if (!c) return false
  if (c.ownerId !== null && c.ownerId !== undefined) return Number(c.ownerId) === userStore.userId
  return !!c.creator && c.creator === userStore.user?.username
})
// 课程建设只给授课教师本人：管理员在课程广场/详情只做浏览（用户口径：管理员不能编辑课程）
const canManage = computed(() => userStore.isTeacher && isOwner.value)
const canWrite = computed(() => canManage.value)
// 问小喵：登录的学生与教师都可用；管理员不在此页提问
const canAskQa = computed(
  () => userStore.isLoggedIn && userStore.hasRole(['role_student', 'role_teacher'])
)
function goQa() {
  router.push({ path: '/qa', query: { courseId: String(courseId.value) } })
}

const editDialog = ref(false)
const saving = ref(false)
const editForm = reactive<any>({
  courseName: '',
  cateName: '',
  tags: '',
  level: 3,
  college: '',
  major: '',
  teacher: '',
  courseDescription: '',
  simpleDesc: ''
})

const chapterDialog = ref(false)
const chapterEditingId = ref<number | null>(null)
const chapterForm = reactive<any>({ title: '', chapterDesc: '', level: 2 })

let timer: number | undefined

const PENDING = ['QUEUED', 'PARSING', 'INDEXING']

function statusText(s: string) {
  return (
    { QUEUED: '排队中', PARSING: '解析中', INDEXING: '向量化中', SUCCESS: '已完成', FAILED: '失败' } as any
  )[s] || s
}

function statusTag(s: string) {
  if (s === 'SUCCESS') return 'success'
  if (s === 'FAILED') return 'danger'
  return 'warning'
}

function chLevelText(l: number) {
  return l === 1 ? '基础' : l === 2 ? '进阶' : l === 3 ? '挑战' : '进阶'
}

function chTagType(l: number) {
  return l === 1 ? 'success' : l === 2 ? 'primary' : 'danger'
}

function splitTags(tags: string) {
  return (tags || '')
    .split(/[,，]/)
    .map((s) => s.trim())
    .filter(Boolean)
}

function sizeText(n: number) {
  if (!n && n !== 0) return '-'
  if (n < 1024) return `${n} B`
  if (n < 1024 * 1024) return `${(n / 1024).toFixed(1)} KB`
  return `${(n / 1024 / 1024).toFixed(1)} MB`
}

async function loadCourse() {
  loading.value = true
  courseError.value = ''
  try {
    const detail = await fetchCourseDetail(courseId.value)
    course.value = detail.data.data
  } catch (e: any) {
    // 未上架 / 不存在：拦截器已弹出后端提示，这里显示占位，避免白屏
    course.value = null
    courseError.value = e?.response?.data?.msg || '课程不存在或尚未上架'
    chapters.value = []
    loading.value = false
    return
  }
  try {
    const chs = await fetchChapters(courseId.value)
    chapters.value = chs.data.data || []
  } catch {
    chapters.value = []
  }
  loading.value = false
}

async function loadMaterials() {
  matLoading.value = true
  matError.value = ''
  try {
    const r = await fetchMaterials({ courseId: courseId.value, pageNum: pageNum.value, pageSize })
    materials.value = r.data.data.list || []
    total.value = r.data.data.total || 0
    syncUploadTrackFromRows()
    schedulePoll()
  } catch (e: any) {
    matError.value = e?.response?.status === 403 ? 'forbidden' : 'failed'
    materials.value = []
    total.value = 0
  } finally {
    matLoading.value = false
  }
}

const materialAlert = computed(() => {
  if (matError.value === 'forbidden') {
    return {
      title: '请先加入课程再查看课件',
      description: '课件只对本课程已加入的学生开放，请先在课程广场加入课程后再回来查看。'
    }
  }
  if (matError.value === 'failed') {
    return {
      title: '课件列表暂时没加载出来',
      description: '请稍后刷新重试；如果一直失败，请联系老师确认服务是否正常。'
    }
  }
  return {
    title: '这门课还没有上传课件',
    description: '等老师上传课件并解析完成后，这里会显示文件列表，也可以下载查看。'
  }
})

/** 有未完成的解析任务才轮询，全部结束就停（避免空转） */
function schedulePoll() {
  if (timer) window.clearTimeout(timer)
  if (!materials.value.some((m) => PENDING.includes(m.status))) return
  timer = window.setTimeout(loadMaterials, 3000)
}

function onPage(p: number) {
  pageNum.value = p
  loadMaterials()
}

// ---------------- 课程管理 ----------------

function openEdit() {
  const c = course.value || {}
  editForm.courseName = c.courseName || ''
  editForm.cateName = c.cateName || ''
  editForm.tags = c.tags || ''
  editForm.level = c.level || 3
  editForm.college = c.college || ''
  editForm.major = c.major || ''
  editForm.teacher = c.teacher || ''
  editForm.courseDescription = c.courseDescription || ''
  editForm.simpleDesc = c.simpleDesc || ''
  editDialog.value = true
}

async function onSaveEdit() {
  if (!editForm.courseName || !editForm.courseName.trim()) {
    ElMessage.warning('课程名称不能为空')
    return
  }
  saving.value = true
  try {
    await updateCourse(courseId.value, {
      courseName: editForm.courseName.trim(),
      cateName: editForm.cateName || '',
      tags: editForm.tags || '',
      level: editForm.level,
      college: editForm.college || '',
      major: editForm.major || '',
      teacher: editForm.teacher || '',
      courseDescription: editForm.courseDescription || '',
      simpleDesc: editForm.simpleDesc || ''
    })
    ElMessage.success('已保存')
    editDialog.value = false
    await loadCourse()
  } catch {
    // 拦截器提示
  } finally {
    saving.value = false
  }
}

async function onPublish() {
  try {
    await publishCourse(courseId.value)
    ElMessage.success('已上架，学生与访客现在可以看到这门课')
    await loadCourse()
  } catch {
    /* 拦截器提示 */
  }
}

async function onUnpublish() {
  try {
    await ElMessageBox.confirm('下架后学生与访客将看不到这门课，已上传的课件与章节保留。', '下架课程', {
      type: 'warning'
    })
  } catch {
    return
  }
  try {
    await unpublishCourse(courseId.value)
    ElMessage.success('已下架')
    await loadCourse()
  } catch {
    /* 拦截器提示 */
  }
}

async function onDeleteCourse() {
  try {
    await ElMessageBox.confirm(`确定删除课程「${course.value?.courseName}」？删除后学生不可见，且不可恢复。`, '删除课程', {
      type: 'warning'
    })
  } catch {
    return
  }
  try {
    await deleteCourse(courseId.value)
    ElMessage.success('已删除')
    router.replace('/courses')
  } catch {
    /* 拦截器提示 */
  }
}

// ---------------- 章节编排 ----------------

function openChapterCreate() {
  chapterEditingId.value = null
  chapterForm.title = ''
  chapterForm.chapterDesc = ''
  chapterForm.level = 2
  chapterDialog.value = true
}

function openChapterEdit(c: any) {
  chapterEditingId.value = c.id
  chapterForm.title = c.title || ''
  chapterForm.chapterDesc = c.chapterDesc || ''
  chapterForm.level = c.level || 2
  chapterDialog.value = true
}

async function onSaveChapter() {
  if (!chapterForm.title || !chapterForm.title.trim()) {
    ElMessage.warning('章节标题不能为空')
    return
  }
  saving.value = true
  try {
    const payload = {
      title: chapterForm.title.trim(),
      chapterDesc: chapterForm.chapterDesc || '',
      level: chapterForm.level
    }
    if (chapterEditingId.value === null) {
      await createChapter(courseId.value, payload)
      ElMessage.success('已新增章节')
    } else {
      await updateChapter(courseId.value, chapterEditingId.value, payload)
      ElMessage.success('章节已更新')
    }
    chapterDialog.value = false
    const chs = await fetchChapters(courseId.value)
    chapters.value = chs.data.data || []
  } catch {
    /* 拦截器提示 */
  } finally {
    saving.value = false
  }
}

async function onDeleteChapter(c: any) {
  try {
    await ElMessageBox.confirm(`确定删除章节「${c.title}」？`, '删除章节', { type: 'warning' })
  } catch {
    return
  }
  try {
    await deleteChapter(courseId.value, c.id)
    ElMessage.success('已删除')
    const chs = await fetchChapters(courseId.value)
    chapters.value = chs.data.data || []
  } catch {
    /* 拦截器提示 */
  }
}

// ---------------- 课件 ----------------

type UploadTrackStatus = '' | 'uploading' | 'QUEUED' | 'PARSING' | 'INDEXING' | 'SUCCESS' | 'FAILED'

function extOf(row: MaterialVO | null) {
  if (!row) return ''
  return (row.ext || row.fileName?.split('.').pop() || '').toLowerCase()
}

function clearUploadHideTimer() {
  if (uploadHideTimer) {
    window.clearTimeout(uploadHideTimer)
    uploadHideTimer = undefined
  }
}

function dismissUploadTrack() {
  clearUploadHideTimer()
  Object.assign(uploadTrack, {
    active: false,
    fileName: '',
    status: '',
    percent: 0,
    chunks: 0,
    errorMsg: '',
    materialId: null
  })
}

function scheduleUploadHide() {
  clearUploadHideTimer()
  uploadHideTimer = window.setTimeout(() => dismissUploadTrack(), 5000)
}

function startUploadTrack(fileName: string, materialId: number | null, status: UploadTrackStatus = 'uploading') {
  clearUploadHideTimer()
  Object.assign(uploadTrack, {
    active: true,
    fileName,
    status,
    percent: status === 'uploading' ? 0 : 100,
    chunks: 0,
    errorMsg: '',
    materialId
  })
}

function syncUploadTrackFromRow(row: MaterialVO) {
  if (!uploadTrack.active || uploadTrack.materialId !== row.id || uploadTrack.status === 'uploading') return
  const next = (row.status || 'QUEUED') as UploadTrackStatus
  uploadTrack.status = next
  uploadTrack.chunks = row.chunkCount || 0
  if (next === 'FAILED') {
    uploadTrack.errorMsg = row.errorMsg || ''
    uploadTrack.percent = 100
    clearUploadHideTimer()
  } else if (next === 'SUCCESS') {
    uploadTrack.errorMsg = ''
    uploadTrack.percent = 100
    scheduleUploadHide()
  }
}

function syncUploadTrackFromRows() {
  if (!uploadTrack.active || uploadTrack.materialId === null || uploadTrack.status === 'uploading') return
  const row = materials.value.find((m) => m.id === uploadTrack.materialId)
  if (row) syncUploadTrackFromRow(row)
}

async function onPickUpload(f: any) {
  const file: File = f.raw
  if (!file || uploading.value) return
  uploading.value = true
  startUploadTrack(file.name, null)
  try {
    const r = await uploadMaterial(courseId.value, file, undefined, (p) => {
      if (uploadTrack.status === 'uploading') uploadTrack.percent = p
    })
    uploadTrack.percent = 100
    const m = r.data.data
    uploadTrack.materialId = m?.id ?? null
    uploadTrack.status = (m?.status as UploadTrackStatus) || 'QUEUED'
    uploadTrack.chunks = m?.chunkCount || 0
    if (uploadTrack.status === 'SUCCESS') scheduleUploadHide()
    ElMessage.success('已上传，正在后台解析')
    pageNum.value = 1
    await loadMaterials()
  } catch {
    // 错误提示由 request 拦截器统一给出（400/403/404 都会展示后端 msg）
    uploadTrack.status = 'FAILED'
    uploadTrack.percent = 100
    uploadTrack.errorMsg = '上传失败，请检查网络或文件格式'
  } finally {
    uploading.value = false
  }
}

async function onPickReplace(row: MaterialVO, f: any) {
  const file: File = f.raw
  if (!file || uploading.value) return
  try {
    await ElMessageBox.confirm(
      `用「${file.name}」替换「${row.fileName}」？版本会升到 v${row.version + 1}，旧向量会被清掉重建。`,
      '替换课件',
      { type: 'warning' }
    )
  } catch {
    return
  }
  uploading.value = true
  startUploadTrack(file.name, row.id)
  try {
    const r = await replaceMaterial(row.id, file, (p) => {
      if (uploadTrack.status === 'uploading') uploadTrack.percent = p
    })
    uploadTrack.percent = 100
    const m = r.data.data
    uploadTrack.materialId = m?.id ?? row.id
    uploadTrack.status = (m?.status as UploadTrackStatus) || 'QUEUED'
    uploadTrack.chunks = m?.chunkCount || 0
    ElMessage.success('已替换，正在重新解析')
    await loadMaterials()
  } catch {
    uploadTrack.status = 'FAILED'
    uploadTrack.percent = 100
    uploadTrack.errorMsg = '上传失败，请检查网络或文件格式'
  } finally {
    uploading.value = false
  }
}

async function reindex(row: MaterialVO) {
  try {
    await reindexMaterial(row.id)
    startUploadTrack(row.fileName, row.id, 'QUEUED')
    ElMessage.success('已提交重建任务')
    await loadMaterials()
  } catch {
    /* 拦截器提示 */
  }
}

async function remove(row: MaterialVO) {
  try {
    await ElMessageBox.confirm(
      `删除「${row.fileName}」？文件、切片和向量都会删掉，且不可恢复。`,
      '删除课件',
      { type: 'warning' }
    )
  } catch {
    return
  }
  try {
    await deleteMaterial(row.id)
    if (uploadTrack.materialId === row.id) dismissUploadTrack()
    ElMessage.success('已删除')
    await loadMaterials()
  } catch {
    /* 拦截器提示 */
  }
}

async function openPreview(row: MaterialVO | null) {
  if (!row) return
  previewDialog.value = true
  previewRow.value = row
  previewUrl.value = ''
  previewText.value = ''
  previewHint.value = ''
  previewKind.value = ''
  previewLoading.value = true
  const seq = ++previewReqSeq
  const ext = extOf(row)
  try {
    const r = await fetchMaterialUrl(row.id)
    if (seq !== previewReqSeq) return
    const url = r.data.data.url
    if (ext === 'pdf') {
      previewKind.value = 'pdf'
      previewUrl.value = url
    } else if (PREVIEW_TEXT_EXT.includes(ext)) {
      previewKind.value = 'text'
      try {
        const resp = await fetch(url)
        if (!resp.ok) throw new Error('fetch failed')
        const text = await resp.text()
        if (seq !== previewReqSeq) return
        previewText.value = text || '（文件内容为空）'
      } catch {
        if (seq !== previewReqSeq) return
        previewKind.value = 'unsupported'
        previewHint.value = '文本内容读取失败，请下载查看'
      }
    } else {
      previewKind.value = 'unsupported'
      previewHint.value = `${ext.toUpperCase() || '该'} 格式暂不支持在浏览器内预览，请下载后查看`
    }
  } catch {
    if (seq !== previewReqSeq) return
    previewKind.value = 'unsupported'
    previewHint.value = '课件预览地址获取失败，请稍后重试'
  } finally {
    if (seq === previewReqSeq) previewLoading.value = false
  }
}

function reloadPreview() {
  if (previewRow.value) openPreview(previewRow.value)
}

function onPreviewClosed() {
  previewReqSeq++
  previewUrl.value = ''
  previewText.value = ''
  previewKind.value = ''
  previewHint.value = ''
  previewLoading.value = false
}

async function download(row: MaterialVO | null) {
  if (!row) return
  // PDF 先同步开空白页，避免 await 后被浏览器当成弹窗拦截
  let win: Window | null = null
  if (extOf(row) === 'pdf') {
    try {
      win = window.open('', '_blank')
    } catch {
      win = null
    }
  }
  try {
    const r = await fetchMaterialUrl(row.id)
    const url = r.data.data.url
    if (win && !win.closed) {
      win.location.href = url
      return
    }
    const a = document.createElement('a')
    a.href = url
    a.download = row.fileName || '课件'
    a.rel = 'noopener'
    document.body.appendChild(a)
    a.click()
    a.remove()
  } catch {
    if (win && !win.closed) win.close()
  }
}

onMounted(async () => {
  if (userStore.isLoggedIn) {
    try {
      await userStore.loadProfile()
    } catch {
      /* 未登录/过期由拦截器处理 */
    }
  }
  try {
    const c = await fetchCourseCategories()
    categories.value = c.data.data || []
  } catch {
    categories.value = []
  }
  await loadCourse()
  // 未登录访客不拉课件列表（该接口需登录，匿名调用会 401 被拦截器踢回登录页）
  if (course.value && userStore.isLoggedIn) await loadMaterials()
})

onBeforeUnmount(() => {
  if (timer) window.clearTimeout(timer)
  clearUploadHideTimer()
  previewReqSeq++
})
</script>

<style scoped>
.detail {
  margin-top: 18px;
}

.detail-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
}

.ops {
  display: flex;
  gap: 8px;
  flex-shrink: 0;
}

h2 {
  margin: 0 0 8px;
  display: flex;
  align-items: center;
  gap: 8px;
}

.st {
  font-weight: 400;
}

.desc {
  color: #64685e;
  font-size: 13px;
  margin: 0 0 16px;
}

.tip {
  margin-top: 14px;
}

.tag {
  margin-right: 4px;
}

.sec-head,
.kb-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
}

.chapters {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.chapter {
  display: flex;
  align-items: flex-start;
  gap: 12px;
  padding: 12px 14px;
  border: 1px solid #e0d7c4;
  border-radius: 10px;
  background: #f6f1e5;
}

.ch-idx {
  width: 26px;
  height: 26px;
  border-radius: 50%;
  background: linear-gradient(135deg, #2f4a3f, #a98854);
  color: #fdfbf5;
  font-size: 13px;
  font-weight: 600;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}

.ch-body {
  flex: 1;
  min-width: 0;
}

.ch-title {
  font-weight: 600;
  color: #262b27;
  display: flex;
  align-items: center;
  gap: 8px;
}

.ch-level {
  font-weight: 400;
}

.ch-desc {
  margin-top: 4px;
  font-size: 12px;
  color: #64685e;
}

.ch-ops {
  flex-shrink: 0;
}

.chunk {
  margin-left: 6px;
  color: #64685e;
  font-size: 12px;
}

.pager {
  margin-top: 12px;
  display: flex;
  justify-content: flex-end;
}

.file-link {
  max-width: 100%;
  height: auto;
  padding: 0;
  justify-content: flex-start;
  font-weight: 600;
}

.file-link :deep(span) {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.row-ops {
  display: flex;
  align-items: center;
  gap: 10px;
  white-space: nowrap;
}

.row-ops :deep(.el-button) {
  margin-left: 0;
}

.row-ops :deep(.el-upload) {
  display: inline-flex;
}

/* 固定操作列需要实底，避免横向滚动时下方状态/版本文字透出来 */
:deep(.el-table__body td.el-table-fixed-column--right),
:deep(.el-table__header th.el-table-fixed-column--right) {
  background: #fbf8f0;
}

.upload-bar {
  position: relative;
  height: 8px;
  overflow: hidden;
  border-radius: 999px;
  background: #e6dfcf;
}

.upload-bar span {
  position: absolute;
  top: 0;
  bottom: 0;
  width: 36%;
  border-radius: 999px;
  background: linear-gradient(90deg, rgba(47, 74, 63, 0.18), #2f4a3f 45%, rgba(47, 74, 63, 0.18));
  animation: kxm-upload-flow 1.6s ease-in-out infinite;
}

@keyframes kxm-upload-flow {
  0% {
    left: -36%;
  }
  100% {
    left: 100%;
  }
}

@media (prefers-reduced-motion: reduce) {
  .upload-bar span {
    left: 32%;
    width: 36%;
    animation: none;
  }
}

.upload-track {
  margin: 12px 0 4px;
  padding: 10px 14px;
  border: 1px solid #d9e0d6;
  border-radius: 8px;
  background: #f7f4eb;
}

.upload-track.is-error {
  border-color: #e8c4bb;
  background: #fcf4f1;
}

.upload-track.is-done {
  border-color: #c7d7c9;
  background: #f2f7f1;
}

.upload-track-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  margin-bottom: 8px;
}

.upload-track-title {
  display: flex;
  align-items: baseline;
  gap: 10px;
  min-width: 0;
  flex-wrap: wrap;
}

.upload-track-name {
  max-width: 380px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  color: #262b27;
  font-size: 13px;
  font-weight: 600;
}

.upload-track-state {
  color: #64685e;
  font-size: 12px;
}

.upload-track.is-error .upload-track-state {
  color: #b44b3c;
}

.upload-track.is-done .upload-track-state {
  color: #2f6b4f;
}

.preview-toolbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  margin-bottom: 10px;
}

.preview-meta {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  color: #64685e;
  font-size: 12px;
}

.preview-ops {
  display: flex;
  gap: 8px;
  flex-shrink: 0;
}

.preview-body {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  height: min(72vh, 760px);
  min-height: 360px;
  overflow: hidden;
  border: 1px solid #e0d7c4;
  border-radius: 8px;
  background: #f6f1e5;
}

.preview-frame {
  width: 100%;
  height: 100%;
  border: 0;
  background: #fff;
}

.preview-text {
  align-self: stretch;
  width: 100%;
  height: 100%;
  margin: 0;
  padding: 18px 20px;
  overflow: auto;
  white-space: pre-wrap;
  word-break: break-word;
  color: #262b27;
  font-family: 'Noto Serif SC', Georgia, serif;
  font-size: 14px;
  line-height: 1.8;
  text-align: left;
  background: #fffdf7;
}
</style>