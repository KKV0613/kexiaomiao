<template>
  <div class="page-card">
    <h2 class="page-title">班级</h2>

    <!-- 学生：凭邀请码入班 + 我的班级 -->
    <template v-if="userStore.isStudent">
      <p class="page-desc">输入教师提供的 8 位邀请码加入班级；加入班级后，教师按班发布的试卷你才能看到并作答。</p>
      <div class="toolbar">
        <el-input
          v-model="joinCode"
          placeholder="请输入 8 位邀请码"
          maxlength="16"
          clearable
          style="width: 260px"
          @keyup.enter="onJoin"
        />
        <el-button type="primary" :loading="joining" @click="onJoin">加入班级</el-button>
      </div>
      <el-table :data="myClasses" v-loading="loading" empty-text="还没有加入任何班级">
        <el-table-column prop="className" label="班级" min-width="180" />
        <el-table-column prop="courseName" label="课程" min-width="180" />
        <el-table-column label="邀请码" width="130">
          <template #default="{ row }"><span class="code">{{ row.inviteCode }}</span></template>
        </el-table-column>
        <el-table-column prop="joinedAt" label="加入时间" width="190" />
        <el-table-column label="操作" width="190">
          <template #default="{ row }">
            <el-button link type="primary" @click="router.push(`/courses/${row.courseId}`)">查看课程</el-button>
            <el-button link type="danger" @click="onQuit(row)">退出班级</el-button>
          </template>
        </el-table-column>
      </el-table>
    </template>

    <!-- 教师/管理员：选课程 → 建班出码 → 成员管理 -->
    <template v-else>
      <p class="page-desc">先选择课程，再新建班级（自动生成 8 位邀请码）；学生凭码入班后，可在「试卷与考试」里按班发布并通知学生。</p>
      <div class="toolbar">
        <el-select v-model="courseId" placeholder="选择课程" style="width: 320px" @change="loadClasses">
          <el-option
            v-for="c in courses"
            :key="c.id"
            :label="`${c.courseName}${c.courseStatus === 0 ? '' : '（未上架）'}`"
            :value="c.id"
          />
        </el-select>
        <el-button type="primary" :disabled="!courseId" @click="openCreate">新建班级</el-button>
      </div>
      <el-table :data="classes" v-loading="loading" :empty-text="courseId ? '该课程还没有班级' : '请先选择课程'">
        <el-table-column prop="className" label="班级" min-width="180" />
        <el-table-column label="邀请码" width="140">
          <template #default="{ row }"><span class="code">{{ row.inviteCode }}</span></template>
        </el-table-column>
        <el-table-column prop="memberCount" label="人数" width="80" />
        <el-table-column prop="createTime" label="创建时间" width="190" />
        <el-table-column label="操作" width="270">
          <template #default="{ row }">
            <el-button link type="primary" @click="openMembers(row)">成员</el-button>
            <el-button link type="warning" @click="onReset(row)">重置邀请码</el-button>
            <el-button link type="danger" @click="onDelete(row)">删除</el-button>
          </template>
        </el-table-column>
      </el-table>
    </template>

    <!-- 新建班级 -->
    <el-dialog v-model="createDlg" title="新建班级" width="460px">
      <el-form label-width="84px">
        <el-form-item label="班级名称">
          <el-input v-model="className" placeholder="例如：软件工程 2024 级 1 班" maxlength="64" show-word-limit />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="createDlg = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="onCreate">创建并生成邀请码</el-button>
      </template>
    </el-dialog>

    <!-- 成员列表 -->
    <el-drawer v-model="memberDrawer" :title="`${memberTitle} · 成员`" size="520px">
      <el-table :data="members" v-loading="memberLoading" empty-text="还没有学生加入">
        <el-table-column label="学生" min-width="140">
          <template #default="{ row }">{{ row.name || `用户 #${row.userId}` }}</template>
        </el-table-column>
        <el-table-column prop="userId" label="用户 ID" width="90" />
        <el-table-column prop="joinedAt" label="加入时间" width="180" />
        <el-table-column label="操作" width="90">
          <template #default="{ row }">
            <el-button link type="danger" @click="onRemoveMember(row)">移除</el-button>
          </template>
        </el-table-column>
      </el-table>
    </el-drawer>
  </div>
</template>

<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage, ElMessageBox } from 'element-plus'
import {
  createClass,
  deleteClass,
  fetchClassMembers,
  fetchClasses,
  fetchCourses,
  fetchMyClasses,
  fetchUserBrief,
  joinClass,
  quitClass,
  removeClassMember,
  resetClassCode,
  type ClassVO,
  type MyClassVO
} from '@/api'
import { useUserStore } from '@/stores/user'

const userStore = useUserStore()
const router = useRouter()

const loading = ref(false)
const joining = ref(false)
const saving = ref(false)

// 学生
const joinCode = ref('')
const myClasses = ref<MyClassVO[]>([])

// 教师/管理员
const courses = ref<any[]>([])
const courseId = ref<number | undefined>(undefined)
const classes = ref<ClassVO[]>([])
const createDlg = ref(false)
const className = ref('')

// 成员
const memberDrawer = ref(false)
const memberLoading = ref(false)
const memberTitle = ref('')
const memberClassId = ref<number | undefined>(undefined)
const members = ref<{ userId: number; name?: string; joinedAt?: string }[]>([])

async function loadStudent() {
  loading.value = true
  try {
    const res = await fetchMyClasses()
    myClasses.value = res.data.data || []
  } finally {
    loading.value = false
  }
}

async function loadCourses() {
  const res = await fetchCourses({ pageNum: 1, pageSize: 100, mine: !userStore.isAdmin })
  courses.value = res.data.data.list || []
  if (courses.value.length && !courseId.value) {
    courseId.value = courses.value[0].id
  }
  if (courseId.value) await loadClasses()
}

async function loadClasses() {
  if (!courseId.value) return
  loading.value = true
  try {
    const res = await fetchClasses(courseId.value)
    classes.value = res.data.data || []
  } finally {
    loading.value = false
  }
}

function openCreate() {
  className.value = ''
  createDlg.value = true
}

async function onCreate() {
  if (!className.value.trim()) {
    ElMessage.warning('请填写班级名称')
    return
  }
  saving.value = true
  try {
    const res = await createClass(courseId.value!, className.value.trim())
    const c = res.data.data
    ElMessage.success(`已创建，邀请码：${c.inviteCode}`)
    createDlg.value = false
    await loadClasses()
  } catch {
    /* 拦截器已提示 */
  } finally {
    saving.value = false
  }
}

async function onReset(row: ClassVO) {
  try {
    await ElMessageBox.confirm(`重置「${row.className}」的邀请码？旧邀请码将立即失效。`, '提示', { type: 'warning' })
    const res = await resetClassCode(row.courseId, row.id)
    ElMessage.success(`新邀请码：${res.data.data.inviteCode}`)
    await loadClasses()
  } catch {
    /* 取消或接口失败（拦截器已提示） */
  }
}

async function onDelete(row: ClassVO) {
  try {
    await ElMessageBox.confirm(`删除班级「${row.className}」？班级成员关系一并清除，原邀请码失效。`, '提示', { type: 'warning' })
    await deleteClass(row.courseId, row.id)
    ElMessage.success('已删除')
    await loadClasses()
  } catch {
    /* 取消或接口失败 */
  }
}

async function openMembers(row: ClassVO) {
  memberTitle.value = row.className
  memberClassId.value = row.id
  memberDrawer.value = true
  memberLoading.value = true
  members.value = []
  try {
    const res = await fetchClassMembers(row.id)
    const list = res.data.data || []
    const withNames = await Promise.all(
      list.map(async (m) => {
        try {
          const u = await fetchUserBrief(m.userId)
          return { userId: m.userId, joinedAt: m.joinedAt, name: u.data.data?.name }
        } catch {
          return { userId: m.userId, joinedAt: m.joinedAt }
        }
      })
    )
    members.value = withNames
  } finally {
    memberLoading.value = false
  }
}

async function onRemoveMember(row: { userId: number; name?: string }) {
  try {
    await ElMessageBox.confirm(`把「${row.name || '用户 #' + row.userId}」移出班级？`, '提示', { type: 'warning' })
    await removeClassMember(memberClassId.value!, row.userId)
    ElMessage.success('已移除')
    members.value = members.value.filter((m) => m.userId !== row.userId)
    await loadClasses()
  } catch {
    /* 取消或接口失败 */
  }
}

async function onJoin() {
  const code = joinCode.value.trim()
  if (!code) {
    ElMessage.warning('请输入邀请码')
    return
  }
  joining.value = true
  try {
    const res = await joinClass(code)
    ElMessage.success(`已加入「${res.data.data.className}」`)
    joinCode.value = ''
    await loadStudent()
  } catch {
    /* 业务错误（邀请码无效/已加入）已由请求拦截器统一提示，这里吞掉避免未捕获拒绝 */
  } finally {
    joining.value = false
  }
}

async function onQuit(row: MyClassVO) {
  try {
    await ElMessageBox.confirm(`退出班级「${row.className}」？退出后将看不到该班专属试卷。`, '提示', { type: 'warning' })
    await quitClass(row.classId)
    ElMessage.success('已退出')
    await loadStudent()
  } catch {
    /* 取消或接口失败 */
  }
}

onMounted(async () => {
  if (userStore.isStudent) {
    await loadStudent()
  } else if (userStore.isLoggedIn) {
    await loadCourses()
  }
})
</script>

<style scoped>
.toolbar {
  display: flex;
  gap: 10px;
  margin-bottom: 14px;
}

.code {
  font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  letter-spacing: 1px;
  font-weight: 600;
}
</style>