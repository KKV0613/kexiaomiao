<template>
  <div class="page-card">
    <div class="head">
      <div>
        <h2 class="page-title">课程广场</h2>
        <p class="page-desc">
          学生与未登录访客在这里浏览已上架课程；教师可以新建自己的课程、编排章节后上架。管理员只做浏览与监督。
        </p>
      </div>
      <el-button v-if="userStore.isTeacher" type="primary" @click="openCreate">新建课程</el-button>
    </div>

    <div class="toolbar">
      <el-input v-model="keyword" placeholder="按课程名搜索" clearable style="width: 240px" @keyup.enter="onSearch" />
      <el-select v-if="userStore.isLoggedIn" v-model="statusFilter" placeholder="全部状态" clearable style="width: 130px" @change="onSearch">
        <el-option :value="0" label="已上架" />
        <el-option :value="1" label="未上架" />
      </el-select>
      <el-checkbox v-if="userStore.isLoggedIn && !userStore.isStudent" v-model="mine" @change="onSearch">只看我创建的</el-checkbox>
      <el-button type="primary" @click="onSearch">查询</el-button>
      <el-button @click="reset">重置</el-button>
    </div>

    <el-table :data="rows" v-loading="loading" style="width: 100%" @row-click="openRow">
      <el-table-column prop="id" label="ID" width="70" />
      <el-table-column label="课程名称" min-width="200">
        <template #default="{ row }">
          <span class="cname">{{ row.courseName }}</span>
        </template>
      </el-table-column>
      <el-table-column prop="cateName" label="分类" width="110">
        <template #default="{ row }">{{ row.cateName || '-' }}</template>
      </el-table-column>
      <el-table-column label="标签" min-width="150">
        <template #default="{ row }">
          <template v-if="row.tags">
            <el-tag v-for="t in splitTags(row.tags)" :key="t" size="small" type="info" class="tag">{{ t }}</el-tag>
          </template>
          <span v-else class="muted">-</span>
        </template>
      </el-table-column>
      <el-table-column prop="teacher" label="教师" width="100">
        <template #default="{ row }">{{ row.teacher || '-' }}</template>
      </el-table-column>
      <el-table-column prop="college" label="学院" width="130">
        <template #default="{ row }">{{ row.college || '-' }}</template>
      </el-table-column>
      <el-table-column prop="level" label="难度" width="70" />
      <el-table-column label="状态" width="90">
        <template #default="{ row }">
          <el-tag :type="row.courseStatus === 0 ? 'success' : 'info'" size="small">
            {{ row.courseStatus === 0 ? '已上架' : '未上架' }}
          </el-tag>
        </template>
      </el-table-column>
      <el-table-column prop="createTime" label="创建时间" width="170" />
      <el-table-column label="操作" width="90">
        <template #default="{ row }">
          <el-button link type="primary" @click.stop="openRow(row)">查看</el-button>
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

    <el-dialog v-model="dialog" title="新建课程" width="620px">
      <el-form :model="form" label-width="90px">
        <el-form-item label="课程名称" required>
          <el-input v-model="form.courseName" maxlength="128" show-word-limit placeholder="如：数据结构与算法" />
        </el-form-item>
        <el-form-item label="分类">
          <el-select
            v-model="form.cateName"
            filterable
            allow-create
            default-first-option
            clearable
            placeholder="选择或输入分类"
            style="width: 220px"
          >
            <el-option v-for="c in categories" :key="c" :value="c" :label="c" />
          </el-select>
        </el-form-item>
        <el-form-item label="标签">
          <el-input v-model="form.tags" placeholder="多个标签用逗号分隔，如：Java,Spring" />
        </el-form-item>
        <el-form-item label="难度">
          <el-select v-model="form.level" style="width: 160px">
            <el-option :value="1" label="1 入门" />
            <el-option :value="2" label="2 较易" />
            <el-option :value="3" label="3 中等" />
            <el-option :value="4" label="4 较难" />
            <el-option :value="5" label="5 挑战" />
          </el-select>
        </el-form-item>
        <el-form-item label="学院">
          <el-input v-model="form.college" placeholder="如：计算机学院" />
        </el-form-item>
        <el-form-item label="专业">
          <el-input v-model="form.major" placeholder="如：软件工程" />
        </el-form-item>
        <el-form-item label="授课教师">
          <el-input v-model="form.teacher" placeholder="显示在课程广场的教师姓名" />
        </el-form-item>
        <el-form-item label="课程简介">
          <el-input v-model="form.courseDescription" type="textarea" :rows="3" placeholder="这门课讲什么、适合谁学" />
        </el-form-item>
        <el-form-item label="大纲要点">
          <el-input v-model="form.simpleDesc" placeholder="一句话概括课程大纲（可不填）" />
        </el-form-item>
      </el-form>
      <p class="hint">新建后为「未上架」：先到课程详情编排章节、上传课件，确认无误再点「上架」学生才看得到。</p>
      <template #footer>
        <el-button @click="dialog = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="onCreate">保存并去编排章节</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { onMounted, reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import { createCourse, fetchCourseCategories, fetchCourses } from '@/api'
import { useUserStore } from '@/stores/user'

const rows = ref<any[]>([])
const total = ref(0)
const pageNum = ref(1)
const pageSize = ref(10)
const keyword = ref('')
const statusFilter = ref<number | undefined>(undefined)
const mine = ref(false)
const loading = ref(false)
const router = useRouter()
const userStore = useUserStore()

const dialog = ref(false)
const saving = ref(false)
const categories = ref<string[]>([])
const form = reactive<any>({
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

function splitTags(tags: string) {
  return (tags || '')
    .split(/[,，]/)
    .map((s) => s.trim())
    .filter(Boolean)
}

async function reload() {
  loading.value = true
  try {
    const res = await fetchCourses({
      pageNum: pageNum.value,
      pageSize: pageSize.value,
      courseName: keyword.value || undefined,
      courseStatus: typeof statusFilter.value === 'number' ? statusFilter.value : undefined,
      mine: mine.value ? true : undefined
    })
    const data = res.data.data
    rows.value = data.list || []
    total.value = data.total || 0
  } catch {
    // 错误提示由 request 拦截器统一弹出，这里保证页面状态可恢复且不产生未捕获 Promise 拒绝
    rows.value = []
    total.value = 0
  } finally {
    loading.value = false
  }
}

function onSearch() {
  pageNum.value = 1
  reload()
}

function reset() {
  keyword.value = ''
  statusFilter.value = undefined
  mine.value = false
  pageNum.value = 1
  reload()
}

function onPage(p: number) {
  pageNum.value = p
  reload()
}

function openRow(row: any) {
  router.push(`/courses/${row.id}`)
}

function openCreate() {
  form.courseName = ''
  form.cateName = ''
  form.tags = ''
  form.level = 3
  form.college = ''
  form.major = ''
  form.teacher = ''
  form.courseDescription = ''
  form.simpleDesc = ''
  dialog.value = true
}

async function onCreate() {
  if (!form.courseName || !form.courseName.trim()) {
    ElMessage.warning('课程名称不能为空')
    return
  }
  saving.value = true
  try {
    const res = await createCourse({
      courseName: form.courseName.trim(),
      cateName: form.cateName || undefined,
      tags: form.tags || undefined,
      level: form.level,
      college: form.college || undefined,
      major: form.major || undefined,
      teacher: form.teacher || undefined,
      courseDescription: form.courseDescription || undefined,
      simpleDesc: form.simpleDesc || undefined
    })
    const id = res.data.data
    dialog.value = false
    ElMessage.success('已创建（未上架），请编排章节后上架')
    router.push(`/courses/${id}`)
  } catch {
    // 拦截器统一提示
  } finally {
    saving.value = false
  }
}

onMounted(async () => {
  try {
    const c = await fetchCourseCategories()
    categories.value = c.data.data || []
  } catch {
    categories.value = []
  }
  await reload()
})
</script>

<style scoped>
.head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
}

.toolbar {
  display: flex;
  gap: 10px;
  align-items: center;
  margin-bottom: 14px;
  flex-wrap: wrap;
}

.cname {
  font-weight: 600;
  color: #0f172a;
}

.tag {
  margin-right: 4px;
}

.muted {
  color: #94a3b8;
}

.hint {
  margin: 0;
  font-size: 12px;
  color: #64748b;
}
</style>