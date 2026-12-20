<template>
  <div class="page-card">
    <h3 class="page-title">知识库任务监控</h3>
    <p class="page-desc">
      课件上传后由 AI 服务异步解析切分入库。这里能看到每个课件的最新任务状态、失败原因与切片数，
      失败的可以一键重试（教师只能看到自己课程的课件）。
    </p>

    <div class="filters">
      <el-input
        v-model="courseFilter"
        placeholder="按课程 ID 过滤（留空=全部）"
        clearable
        style="width: 220px"
        @keyup.enter="reload"
      />
      <el-select v-model="statusFilter" placeholder="全部状态" clearable style="width: 150px" @change="reload">
        <el-option label="排队中" value="QUEUED" />
        <el-option label="解析中" value="PARSING" />
        <el-option label="向量化中" value="INDEXING" />
        <el-option label="已完成" value="SUCCESS" />
        <el-option label="失败" value="FAILED" />
      </el-select>
      <el-button @click="reload">查询</el-button>
      <el-switch v-model="autoRefresh" active-text="自动刷新" @change="toggleAuto" />
    </div>

    <el-table :data="rows" v-loading="loading" size="small">
      <el-table-column prop="courseId" label="课程" width="80" />
      <el-table-column prop="fileName" label="课件" min-width="180" show-overflow-tooltip />
      <el-table-column label="状态" width="110">
        <template #default="{ row }">
          <el-tag :type="tagType(row.status)" size="small">{{ statusText(row.status) }}</el-tag>
        </template>
      </el-table-column>
      <el-table-column label="失败原因 / 详情" min-width="260">
        <template #default="{ row }">
          <span v-if="row.status === 'FAILED'" class="err">{{ row.errorMsg || '未知原因' }}</span>
          <span v-else-if="row.status === 'SUCCESS'" class="ok">{{ row.chunkCount }} 个切片 · v{{ row.version }}</span>
          <span v-else class="muted">{{ detailText(row.status) }}</span>
        </template>
      </el-table-column>
      <el-table-column prop="retryCount" label="重试" width="70" />
      <el-table-column prop="finishedAt" label="完成时间" width="160" />
      <el-table-column label="操作" width="110" fixed="right">
        <template #default="{ row }">
          <el-button link type="primary" size="small" @click="retry(row)">重试</el-button>
        </template>
      </el-table-column>
    </el-table>

    <div class="pager">
      <el-pagination
        layout="prev, pager, next, total"
        :total="total"
        :page-size="pageSize"
        :current-page="pageNum"
        @current-change="onPage"
      />
    </div>
  </div>
</template>

<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref } from 'vue'
import { ElMessage } from 'element-plus'
import { fetchKbTasks, reindexMaterial } from '@/api'
import type { MaterialVO } from '@/api'

const rows = ref<MaterialVO[]>([])
const loading = ref(false)
const total = ref(0)
const pageNum = ref(1)
const pageSize = 10
const courseFilter = ref('')
const statusFilter = ref('')
const autoRefresh = ref(true)
let timer: number | undefined

function statusText(s: string) {
  return (
    { QUEUED: '排队中', PARSING: '解析中', INDEXING: '向量化中', SUCCESS: '已完成', FAILED: '失败' } as any
  )[s] || s
}

function detailText(s: string) {
  return (
    {
      QUEUED: '排队中，等待处理…',
      PARSING: '解析中…',
      INDEXING: '向量化中…'
    } as any
  )[s] || '处理中…'
}

function tagType(s: string) {
  if (s === 'SUCCESS') return 'success'
  if (s === 'FAILED') return 'danger'
  return 'warning'
}

async function load() {
  loading.value = true
  try {
    const r = await fetchKbTasks({
      pageNum: pageNum.value,
      pageSize,
      courseId: courseFilter.value || undefined,
      status: statusFilter.value || undefined
    })
    rows.value = r.data.data.list || []
    total.value = r.data.data.total || 0
  } catch {
    rows.value = []
    total.value = 0
  } finally {
    loading.value = false
  }
}

function reload() {
  pageNum.value = 1
  load()
}

function onPage(p: number) {
  pageNum.value = p
  load()
}

async function retry(row: MaterialVO) {
  try {
    await reindexMaterial(row.id)
    ElMessage.success('已提交重试')
    await load()
  } catch {
    /* 拦截器提示 */
  }
}

function schedule() {
  if (timer) window.clearTimeout(timer)
  if (!autoRefresh.value) return
  timer = window.setTimeout(async () => {
    await load()
    schedule()
  }, 5000)
}

function toggleAuto(v: any) {
  if (v) schedule()
  else if (timer) window.clearTimeout(timer)
}

onMounted(async () => {
  await load()
  schedule()
})

onBeforeUnmount(() => {
  if (timer) window.clearTimeout(timer)
})
</script>

<style scoped>
.filters {
  display: flex;
  align-items: center;
  gap: 10px;
  margin: 12px 0 14px;
  flex-wrap: wrap;
}

.err {
  color: #8f3b3b;
  font-size: 12px;
}

.ok {
  color: #4f7a5a;
  font-size: 12px;
}

.muted {
  color: #64685e;
  font-size: 12px;
}

.pager {
  margin-top: 12px;
  display: flex;
  justify-content: flex-end;
}
</style>
