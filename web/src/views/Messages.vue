<template>
  <div class="page-card">
    <h2 class="page-title">消息</h2>
    <p class="page-desc">按班发布的测验等通知会送到这里；只显示发给你的消息。</p>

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
import { onMounted, ref } from 'vue'
import { ElMessage } from 'element-plus'
import { fetchMessages, fetchUnreadCount, markAllMessagesRead, markMessageRead, type MessageVO } from '@/api'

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
})
</script>

<style scoped>
.toolbar {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-bottom: 14px;
}

.msg {
  border: 1px solid #e5e7eb;
  border-radius: 10px;
  padding: 12px 14px;
  margin-bottom: 10px;
  background: #fff;
}

.msg.unread {
  border-color: #c7d2fe;
  background: #f5f7ff;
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
  background: #6366f1;
  display: inline-block;
}

.title {
  font-weight: 600;
  color: #1e293b;
}

.meta {
  margin-left: auto;
  font-size: 12px;
  color: #94a3b8;
}

.content {
  margin: 8px 0 4px;
  color: #334155;
  line-height: 1.7;
}

.ops {
  display: flex;
  justify-content: flex-end;
}
</style>