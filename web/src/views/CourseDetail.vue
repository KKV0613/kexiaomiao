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
          <div v-if="canManage" class="ops">
            <el-button @click="openEdit">编辑课程</el-button>
            <el-button v-if="course.courseStatus !== 0" type="success" @click="onPublish">上架</el-button>
            <el-button v-else type="warning" @click="onUnpublish">下架</el-button>
            <el-button type="danger" plain @click="onDeleteCourse">删除课程</el-button>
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
          :on-change="onPickUpload"
        >
          <el-button type="primary" :loading="uploading">上传课件</el-button>
        </el-upload>
      </div>

      <el-alert
        v-if="!canWrite && !materials.length"
        type="info"
        :closable="false"
        show-icon
        title="登录后可查看课件"
        description="课件由课程归属教师或管理员上传；登录并加入课程后可在线查看与下载。"
      />

      <el-table v-else :data="materials" v-loading="matLoading" size="small">
        <el-table-column prop="fileName" label="文件名" min-width="180" show-overflow-tooltip />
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
            <el-button link type="primary" size="small" @click="download(row)">下载</el-button>
            <template v-if="canWrite">
              <el-upload
                :show-file-list="false"
                :auto-upload="false"
                :on-change="(f: any) => onPickReplace(row, f)"
              >
                <el-button link type="primary" size="small">替换</el-button>
              </el-upload>
              <el-button link type="primary" size="small" @click="reindex(row)">重建</el-button>
              <el-button link type="danger" size="small" @click="remove(row)">删除</el-button>
            </template>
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
const uploading = ref(false)
const pageNum = ref(1)
const pageSize = 10
const total = ref(0)
const courseId = computed(() => route.params.id as string)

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
  try {
    const r = await fetchMaterials({ courseId: courseId.value, pageNum: pageNum.value, pageSize })
    materials.value = r.data.data.list || []
    total.value = r.data.data.total || 0
    schedulePoll()
  } catch {
    materials.value = []
    total.value = 0
  } finally {
    matLoading.value = false
  }
}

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

async function onPickUpload(f: any) {
  const file: File = f.raw
  if (!file) return
  uploading.value = true
  try {
    await uploadMaterial(courseId.value, file)
    ElMessage.success('已上传，正在后台解析')
    pageNum.value = 1
    await loadMaterials()
  } catch {
    // 错误提示由 request 拦截器统一给出（400/403/404 都会展示后端 msg）
  } finally {
    uploading.value = false
  }
}

async function onPickReplace(row: MaterialVO, f: any) {
  const file: File = f.raw
  if (!file) return
  try {
    await ElMessageBox.confirm(
      `用「${file.name}」替换「${row.fileName}」？版本会升到 v${row.version + 1}，旧向量会被清掉重建。`,
      '替换课件',
      { type: 'warning' }
    )
  } catch {
    return
  }
  try {
    await replaceMaterial(row.id, file)
    ElMessage.success('已替换，正在重新解析')
    await loadMaterials()
  } catch {
    /* 拦截器提示 */
  }
}

async function reindex(row: MaterialVO) {
  try {
    await reindexMaterial(row.id)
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
    ElMessage.success('已删除')
    await loadMaterials()
  } catch {
    /* 拦截器提示 */
  }
}

async function download(row: MaterialVO) {
  try {
    const r = await fetchMaterialUrl(row.id)
    // 预签名地址 15 分钟有效：直接新窗口打开，交给浏览器/MinIO 处理下载
    window.open(r.data.data.url, '_blank')
  } catch {
    /* 拦截器提示 */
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
</style>