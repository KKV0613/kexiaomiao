<template>
  <div class="page-card">
    <h2 class="page-title">消息</h2>
    <p class="page-desc">按班发布的测验、成绩发布、学生入班等通知会送到这里；只显示发给你的消息。</p>

    <!-- R5-3 教师：班级加入进度卡（每个班还差几人没加入） -->
    <section v-if="isTeacher && progressClasses.length" class="progress-card">
      <div class="progress-head">
        <CatArt variant="wave" :size="78" class="progress-cat" />
        <div>
          <h3 class="progress-title">班级加入进度</h3>
          <p class="progress-desc">你教的每个教学班还有多少人没加入；点班级可去「班级」页复制未加入名单。</p>
        </div>
      </div>
      <div class="progress-grid">
        <div
          v-for="c in progressClasses"
          :key="c.id"
          class="progress-item"
          :class="{ done: c.cohortTotal != null && c.memberCount >= c.cohortTotal }"
          @click="router.push('/classes')"
        >
          <div class="pi-top">
            <span class="pi-name">{{ c.className }}</span>
            <span v-if="c.cohortTotal == null" class="pi-unbound">未绑定行政班</span>
            <span v-else-if="c.memberCount >= c.cohortTotal" class="pi-done">全员已到</span>
            <span v-else class="pi-left">还差 <b>{{ c.cohortTotal - c.memberCount }}</b> 人</span>
          </div>
          <div v-if="c.cohortTotal != null" class="pi-bar">
            <div class="pi-bar-in" :style="{ width: progressPct(c) + '%' }" />
          </div>
          <div class="pi-meta">
            <template v-if="c.cohortTotal != null">已加入 {{ c.memberCount }} / 应到 {{ c.cohortTotal }} 人</template>
            <template v-else>已加入 {{ c.memberCount }} 人</template>
          </div>
        </div>
      </div>
    </section>

    <div class="toolbar">
      <el-switch v-model="unreadOnly" active-text="只看未读" @change="reload(1)" />
      <el-button :disabled="!unreadCount" @click="onReadAll">全部标为已读</el-button>
      <el-tag type="warning" v-if="unreadCount > 0">未读 {{ unreadCount }}</el-tag>
    </div>

    <div v-loading="loading">
      <el-empty v-if="!rows.length" description="暂无消息" />
      <div v-for="m in rows" :key="m.id" class="msg" :class="{ unread: !m.read }">
        <div class="msg-head">
          <span class="dot" v-if="!m.read" />
          <span class="title">{{ m.title }}</span>
          <span class="meta">{{ m.sender || '系统' }} · {{ m.createTime }}</span>
        </div>
        <div class="content">{{ m.content }}</div>
        <div class="ops">
          <el-button v-if="!m.read" link type="primary" @click="onRead(m)">标为已读</el-button>
          <el-tag v-else size="small" type="info">已读</el-tag>
        </div>
      </div>
    </div>

    <el-pagination
      style="margin-top: 16px"
      layout="total, prev, pager, next"
      :total="total"
      :page-size="pageSize"
      :current-page="pageNum"
      @current-change="reload"
    />
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import {
  fetchClasses, fetchCourses, fetchMessages, fetchUnreadCount, markAllMessagesRead, markMessageRead,
  type ClassVO, type MessageVO
} from '@/api'
import { useUserStore } from '@/stores/user'
import CatArt from '@/components/CatArt.vue'

const userStore = useUserStore()
const router = useRouter()
const isTeacher = computed(() => userStore.isTeacher && !userStore.isAdmin)

// 班级加入进度（教师）
const progressClasses = ref<ClassVO[]>([])

function progressPct(c: ClassVO) {
  if (!c.cohortTotal) return 0
  return Math.min(100, Math.round((c.memberCount / c.cohortTotal) * 100))
}

async function loadProgress() {
  if (!isTeacher.value) {
    progressClasses.value = []
    return
  }
  try {
    const cr = await fetchCourses({ pageNum: 1, pageSize: 100, mine: true })
    const courses = cr.data.data?.list || []
    const results = await Promise.all(
      courses.map((c: any) => fetchClasses(c.id).then((r) => r.data.data || []).catch(() => [] as ClassVO[]))
    )
    progressClasses.value = results.flat()
  } catch {
    progressClasses.value = []
  }
}

const rows = ref<MessageVO[]>([])
const total = ref(0)
const pageNum = ref(1)
const pageSize = ref(10)
const loading = ref(false)
const unreadOnly = ref(false)
const unreadCount = ref(0)

async function loadUnread() {
  try {
    const res = await fetchUnreadCount()
    unreadCount.value = res.data.data?.count || 0
  } catch {
    unreadCount.value = 0
  }
}

async function reload(p = pageNum.value) {
  pageNum.value = p
  loading.value = true
  try {
    const res = await fetchMessages({
      pageNum: pageNum.value,
      pageSize: pageSize.value,
      unreadOnly: unreadOnly.value ? true : undefined
    })
    rows.value = res.data.data.list || []
    total.value = res.data.data.total || 0
  } finally {
    loading.value = false
  }
  await loadUnread()
  // 通知 Layout 刷新侧边栏未读角标
  window.dispatchEvent(new Event('kxm-unread-changed'))
}

async function onRead(m: MessageVO) {
  try {
    await markMessageRead(m.id)
    ElMessage.success('已标为已读')
    await reload()
  } catch {
    /* 拦截器已提示 */
  }
}

async function onReadAll() {
  try {
    const res = await markAllMessagesRead()
    ElMessage.success(`已全部标为已读（${res.data.data?.updated ?? 0} 条）`)
    await reload(1)
  } catch {
    /* 拦截器已提示 */
  }
}

onMounted(async () => {
  await loadUnread()
  await reload(1)
  loadProgress()
})
</script>

<style scoped>
.progress-card {
  border: 1px solid #d8cfbc;
  border-radius: 12px;
  background:
    radial-gradient(80% 120% at 100% 0%, rgba(233, 223, 202, 0.55) 0%, rgba(233, 223, 202, 0) 60%),
    #fbf8f0;
  padding: 12px 16px 14px;
  margin-bottom: 16px;
  box-shadow: 0 10px 24px -20px rgba(38, 43, 39, 0.45);
}

.progress-head {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-bottom: 10px;
}

.progress-cat {
  flex: none;
}

.progress-title {
  margin: 0 0 2px;
  font-family: var(--kx-serif);
  font-size: 15.5px;
  font-weight: 700;
  letter-spacing: 0.06em;
  color: #2f4a3f;
}

.progress-desc {
  margin: 0;
  font-size: 12.5px;
  color: #64685e;
  line-height: 1.6;
}

.progress-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(240px, 1fr));
  gap: 10px;
}

.progress-item {
  border: 1px solid #e0d7c4;
  border-radius: 10px;
  background: #fffdf7;
  padding: 10px 12px;
  cursor: pointer;
  transition: border-color 0.18s ease, box-shadow 0.18s ease, transform 0.18s ease;
}

.progress-item:hover {
  border-color: #c9b48c;
  box-shadow: 0 8px 16px -14px rgba(38, 43, 39, 0.5);
  transform: translateY(-1px);
}

.progress-item.done {
  border-color: #bfd3c2;
  background: #f7fbf5;
}

.pi-top {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 8px;
  margin-bottom: 6px;
}

.pi-name {
  font-family: var(--kx-serif);
  font-size: 13.5px;
  font-weight: 600;
  color: #2c3830;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.pi-left {
  flex: none;
  font-size: 12px;
  color: #7a3038;
}

.pi-left b {
  font-size: 14px;
}

.pi-done {
  flex: none;
  font-size: 12px;
  color: #2f6a4a;
  font-weight: 600;
}

.pi-unbound {
  flex: none;
  font-size: 11.5px;
  color: #8b8a7e;
}

.pi-bar {
  height: 6px;
  border-radius: 999px;
  background: #eee6d6;
  overflow: hidden;
  margin-bottom: 6px;
}

.pi-bar-in {
  height: 100%;
  border-radius: inherit;
  background: linear-gradient(90deg, #a98854 0%, #2f4a3f 100%);
  transition: width 0.3s ease;
}

.progress-item.done .pi-bar-in {
  background: linear-gradient(90deg, #6f9a7d 0%, #2f6a4a 100%);
}

.pi-meta {
  font-size: 12px;
  color: #64685e;
}

.toolbar {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-bottom: 14px;
}

.msg {
  border: 1px solid #e0d7c4;
  border-radius: 10px;
  padding: 12px 14px;
  margin-bottom: 10px;
  background: #fdfbf5;
}

.msg.unread {
  border-color: #c9b48c;
  background: #f3ecdb;
}

.msg-head {
  display: flex;
  align-items: center;
  gap: 8px;
}

.dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: #2f4a3f;
  display: inline-block;
}

.title {
  font-weight: 600;
  color: #262b27;
}

.meta {
  margin-left: auto;
  font-size: 12px;
  color: #8b8a7e;
}

.content {
  margin: 8px 0 4px;
  color: #43483f;
  line-height: 1.7;
}

.ops {
  display: flex;
  justify-content: flex-end;
}
</style>