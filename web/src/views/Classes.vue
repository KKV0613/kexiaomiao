<template>
  <div class="page-card classes-page">
    <CatArt variant="peek" :size="72" class="title-cat" />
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
      <div class="my-shelf">
        <el-table :data="myClasses" v-loading="loading" empty-text="还没有加入任何班级">
          <el-table-column label="班级 · 所教课程" min-width="240">
            <template #default="{ row }">
              <span class="cls-name">{{ row.className }}</span>
              <span v-if="row.courseName && !String(row.className).includes(row.courseName)" class="cls-course">
                {{ row.courseName }}
              </span>
            </template>
          </el-table-column>
          <el-table-column prop="courseName" label="课程" min-width="160" />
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
      </div>
    </template>

    <!-- 教师/管理员 -->
    <template v-else>
      <p class="page-desc">
        班级按「所教课程」分组管理，每个班独立生成 8 位邀请码；<b>教学班由教务课表里的授课任务生成</b>，老师在「课表建议开班」里确认后才创建对应学科的班级，不能自由建班。
      </p>

      <!-- R5-3 课表建议开班（仅教师）：有待确认建议时展开，否则收成一条细提示 -->
      <section
        v-if="isTeacher"
        ref="suggestAnchor"
        class="suggest-box"
        :class="{ 'is-compact': !teachingLoading && !visibleSuggestions.length }"
      >
        <template v-if="visibleSuggestions.length">
          <div class="suggest-head">
            <CatArt variant="teacher" :size="72" class="suggest-cat" />
            <div class="suggest-copy">
              <h3 class="suggest-title">课表建议开班</h3>
              <p class="suggest-desc">
                根据教务课表里你的授课任务自动列出「行政班 × 课程」；确认后生成教学班并出邀请码，不想现在开可以点「暂不创建」。
              </p>
            </div>
            <el-button
              v-if="visibleSuggestions.length > 1"
              type="primary"
              plain
              size="small"
              :loading="openingAll"
              @click="onOpenAll"
            >一键全部创建（{{ visibleSuggestions.length }}）</el-button>
          </div>

          <div class="suggest-grid">
            <div v-for="t in visibleSuggestions" :key="t.id" class="suggest-card">
              <div class="sc-title">{{ t.courseName }}</div>
              <div class="sc-meta">
                <span>{{ t.cohortName || '未指定行政班' }}</span>
                <span v-if="t.term">· {{ t.term }}</span>
              </div>
              <div class="sc-line">上课时间：{{ t.scheduleDesc || '未排具体时间' }}</div>
              <div class="sc-line">
                应到 <b>{{ t.cohortStudentCount ?? '—' }}</b> 人 · 将创建「{{ t.cohortName }}·{{ t.courseName }}」
              </div>
              <div class="sc-actions">
                <el-button
                  type="primary"
                  size="small"
                  :loading="openingId === t.id"
                  @click="onOpenSuggestion(t)"
                >确认开班</el-button>
                <el-button size="small" @click="dismissSuggestion(t)">暂不创建</el-button>
              </div>
            </div>
          </div>
        </template>

        <div v-else-if="!teachingLoading" class="suggest-compact">
          <CatArt variant="teacher" :size="34" class="suggest-compact-cat" />
          <p class="suggest-compact-text">
            <b>课表里的授课都已开班</b>
            <span class="suggest-sep" aria-hidden="true">·</span>
            <span>暂无待确认的课表授课任务，教务新增排课后会在这里出现</span>
          </p>
        </div>
        <div v-else class="suggest-compact muted">正在读取课表…</div>
      </section>

      <div class="toolbar">
        <el-select v-model="filterCourseId" placeholder="筛选课程" style="width: 300px" class="filter-select">
          <el-option label="全部课程" :value="0" />
          <el-option
            v-for="c in courses"
            :key="c.id"
            :label="`${c.courseName}${c.courseStatus === 0 ? '' : '（未上架）'}`"
            :value="c.id"
          />
        </el-select>
        <!-- 管理员保留自由建班；教师只能从课表建议开班 -->
        <el-button v-if="userStore.isAdmin" type="primary" :disabled="!courses.length" @click="openCreate()">新建班级</el-button>
        <el-button
          v-else-if="isTeacher && visibleSuggestions.length"
          type="primary"
          @click="scrollToSuggestions"
        >课表建议开班（{{ visibleSuggestions.length }}）</el-button>
        <span v-if="!loading && !filterCourseId" class="filter-hint">
          共 {{ courses.length }} 门所教课程 · {{ totalClassCount }} 个教学班
        </span>
      </div>

      <div v-loading="loading" class="shelves">
        <section v-for="g in visibleGroups" :key="g.courseId" class="shelf">
          <header class="shelf-head">
            <div class="shelf-heading">
              <span class="shelf-mark" aria-hidden="true"></span>
              <h3 class="shelf-title">{{ g.courseName }}</h3>
              <el-tag v-if="g.courseStatus !== 0" size="small" type="info" effect="plain">未上架</el-tag>
              <span class="shelf-meta">所教课程 · {{ g.classes.length }} 个教学班</span>
            </div>
            <span class="shelf-tip">班级 · 所教课程</span>
          </header>
          <div class="shelf-table">
            <el-table :data="g.classes" :empty-text="emptyGroupText(g.courseName)">
              <el-table-column label="班级" min-width="220">
                <template #default="{ row }">
                  <span class="cls-name">{{ row.className }}</span>
                  <span v-if="!String(row.className).includes(g.courseName)" class="cls-course">{{ g.courseName }}</span>
                </template>
              </el-table-column>
              <el-table-column label="邀请码" width="135">
                <template #default="{ row }"><span class="code">{{ row.inviteCode }}</span></template>
              </el-table-column>
              <!-- R5-3 到课册：已加入 X / 应到 Y / 还差 Z -->
              <el-table-column label="加入进度" min-width="240">
                <template #default="{ row }">
                  <template v-if="row.cohortTotal != null">
                    <div class="prog-line">
                      <span>已加入 <b>{{ row.memberCount }}</b> / 应到 <b>{{ row.cohortTotal }}</b></span>
                      <span v-if="row.notJoinedCount > 0" class="prog-left">还差 {{ row.notJoinedCount }} 人</span>
                      <span v-else class="prog-done">已齐</span>
                    </div>
                    <div class="prog-bar">
                      <div class="prog-bar-in" :style="{ width: progressPct(row) + '%' }" />
                    </div>
                    <div v-if="isNewJoiner(row)" class="new-join-badge" @click.stop="openMembers(row)">
                      <span class="nj-dot" />新加入：{{ row.lastJoinerName || '有同学加入' }}
                    </div>
                  </template>
                  <template v-else>
                    <div class="prog-line">已加入 <b>{{ row.memberCount }}</b> 人</div>
                    <div class="muted">未绑定行政班，无法统计应到</div>
                  </template>
                </template>
              </el-table-column>
              <el-table-column prop="createTime" label="创建时间" width="180" />
              <el-table-column label="操作" width="250">
                <template #default="{ row }">
                  <el-button link type="primary" @click="openMembers(row)">成员</el-button>
                  <el-button link type="warning" @click="onReset(row)">重置邀请码</el-button>
                  <el-button link type="danger" @click="onDelete(row)">删除</el-button>
                </template>
              </el-table-column>
            </el-table>
          </div>
        </section>

        <div v-if="!visibleGroups.length && !loading" class="empty-shelf">
          <CatArt variant="teacher" :size="96" />
          <p class="empty-title">{{ courses.length ? '书架上还空着' : '还没有所教课程' }}</p>
          <p class="empty-desc">
            {{ courses.length
              ? (isTeacher ? '在上方「课表建议开班」里确认你的授课任务，就会生成对应学科的教学班。' : '点击上方「新建班级」，为你的第一门所教课程开一个教学班吧。')
              : '课程由管理员分配或先在「我的授课 / 课程」中创建课程后再来开班。' }}
          </p>
        </div>
      </div>
    </template>

    <!-- 新建班级（仅管理员自由建班） -->
    <el-dialog v-model="createDlg" title="新建班级（管理员）" width="480px">
      <el-form label-width="84px">
        <el-form-item label="所属课程">
          <el-select v-model="createCourseId" placeholder="选择所教课程" style="width: 100%">
            <el-option
              v-for="c in courses"
              :key="c.id"
              :label="`${c.courseName}${c.courseStatus === 0 ? '' : '（未上架）'}`"
              :value="c.id"
            />
          </el-select>
        </el-form-item>
        <el-form-item label="班级名称">
          <el-input v-model="className" placeholder="例如：软件工程 2024 级 1 班" maxlength="64" show-word-limit />
        </el-form-item>
      </el-form>
      <p class="form-tip">
        将创建在课程「{{ createCourseName }}」下；建议按「行政班·课程」命名，例如：23级软件工程1班·{{ createCourseName || '数据结构' }}。
      </p>
      <template #footer>
        <el-button @click="createDlg = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="onCreate">创建并生成邀请码</el-button>
      </template>
    </el-dialog>

    <!-- R5-3 名单抽屉：已加入 / 未加入 两页签 -->
    <el-drawer v-model="memberDrawer" :title="`${memberTitle} · 名单`" size="640px">
      <div class="roster-summary">
        <CatArt variant="peek" :size="58" class="roster-cat" />
        <div class="roster-copy">
          <template v-if="roster.boundCohort">
            <div class="roster-line">
              已加入 <b>{{ roster.joined.length }}</b> / 应到 <b>{{ roster.cohortTotal ?? '—' }}</b> 人
              <span v-if="remaining > 0" class="prog-left">还差 {{ remaining }} 人</span>
              <span v-else class="prog-done">全员已到</span>
            </div>
            <div class="roster-sub">行政班：{{ roster.cohortName || '—' }}；未加入名单可直接复制发给班委或同学。</div>
          </template>
          <template v-else>
            <div class="roster-line">已加入 <b>{{ roster.joined.length }}</b> 人</div>
            <div class="roster-sub">这个班未绑定行政班，无法统计应到人数与未加入名单。</div>
          </template>
        </div>
      </div>

      <el-tabs v-model="rosterTab" class="roster-tabs">
        <el-tab-pane :label="`已加入（${roster.joined.length}）`" name="joined">
          <el-table :data="roster.joined" v-loading="memberLoading" empty-text="还没有学生加入">
            <el-table-column label="学生" min-width="150">
              <template #default="{ row }">{{ row.name || `用户 #${row.userId}` }}</template>
            </el-table-column>
            <el-table-column label="学号 / 工号" width="130">
              <template #default="{ row }">{{ row.identifier || '—' }}</template>
            </el-table-column>
            <el-table-column prop="joinedAt" label="加入时间" width="175" />
            <el-table-column label="操作" width="80">
              <template #default="{ row }">
                <el-button link type="danger" @click="onRemoveMember(row)">移除</el-button>
              </template>
            </el-table-column>
          </el-table>
        </el-tab-pane>
        <el-tab-pane :label="`未加入（${roster.notJoined.length}）`" name="notJoined">
          <div class="not-joined-bar">
            <span class="muted">
              {{ roster.boundCohort ? '以下同学还在行政班名单里，尚未加入本班' : '未绑定行政班，没有可对比的名单' }}
            </span>
            <el-button
              v-if="roster.notJoined.length"
              size="small"
              type="primary"
              plain
              @click="copyNotJoined"
            >复制未加入名单</el-button>
          </div>
          <el-table :data="roster.notJoined" v-loading="memberLoading" :empty-text="notJoinedEmpty">
            <el-table-column label="学号 / 工号" width="140">
              <template #default="{ row }">{{ row.identifier || '—' }}</template>
            </el-table-column>
            <el-table-column label="姓名" min-width="140">
              <template #default="{ row }">{{ row.name || `用户 #${row.userId}` }}</template>
            </el-table-column>
          </el-table>
        </el-tab-pane>
      </el-tabs>
    </el-drawer>
  </div>
</template>

<script setup lang="ts">
import { computed, nextTick, onMounted, reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage, ElMessageBox } from 'element-plus'
import {
  createClass,
  deleteClass,
  fetchClassRoster,
  fetchClasses,
  fetchCourses,
  fetchMyClasses,
  fetchMyTeachings,
  joinClass,
  openTeachingClass,
  quitClass,
  removeClassMember,
  resetClassCode,
  type ClassRosterVO,
  type ClassVO,
  type MyClassVO,
  type TeachingVO
} from '@/api'
import { useUserStore } from '@/stores/user'
import CatArt from '@/components/CatArt.vue'

const userStore = useUserStore()
const router = useRouter()
const isTeacher = computed(() => userStore.isTeacher && !userStore.isAdmin)

const loading = ref(false)
const joining = ref(false)
const saving = ref(false)

// 学生
const joinCode = ref('')
const myClasses = ref<MyClassVO[]>([])

// 教师/管理员：按课程分组
const courses = ref<any[]>([])
const filterCourseId = ref<number>(0)
const classMap = reactive<Record<number, ClassVO[]>>({})
const createDlg = ref(false)
const createCourseId = ref<number | undefined>(undefined)
const className = ref('')

// 课表建议开班
const suggestAnchor = ref<HTMLElement | null>(null)
const teachings = ref<TeachingVO[]>([])
const teachingLoading = ref(false)
const openingId = ref<number | null>(null)
const openingAll = ref(false)
const seenTick = ref(0)

function dismissedKey() {
  return `kxm_suggest_dismissed_${userStore.userId || 'me'}`
}
function dismissedIds(): number[] {
  try {
    return JSON.parse(localStorage.getItem(dismissedKey()) || '[]') || []
  } catch {
    return []
  }
}
const visibleSuggestions = computed(() => {
  const dis = new Set(dismissedIds())
  return teachings.value.filter((t) => !t.classId && !dis.has(t.id))
})

interface CourseGroup {
  courseId: number
  courseName: string
  courseStatus: number
  classes: ClassVO[]
}

const visibleGroups = computed<CourseGroup[]>(() => {
  const list: CourseGroup[] = courses.value.map((c) => ({
    courseId: c.id,
    courseName: c.courseName,
    courseStatus: c.courseStatus ?? 0,
    classes: classMap[c.id] || []
  }))
  if (filterCourseId.value) return list.filter((g) => g.courseId === filterCourseId.value)
  return list.filter((g) => g.classes.length > 0)
})

const totalClassCount = computed(() =>
  courses.value.reduce((sum, c) => sum + (classMap[c.id]?.length || 0), 0)
)

const createCourseName = computed(() => {
  const c = courses.value.find((x) => x.id === createCourseId.value)
  return c?.courseName || ''
})

// 名单
const memberDrawer = ref(false)
const memberLoading = ref(false)
const memberTitle = ref('')
const memberClassId = ref<number | undefined>(undefined)
const rosterTab = ref('joined')
const notJoinedEmpty = ref('全员已加入本班')
const roster = reactive<ClassRosterVO>({
  classId: 0,
  className: '',
  boundCohort: false,
  cohortTotal: null,
  joined: [],
  notJoined: []
})

const remaining = computed(() => {
  if (!roster.boundCohort || roster.cohortTotal == null) return 0
  return Math.max(0, roster.cohortTotal - roster.joined.length)
})

function progressPct(row: ClassVO) {
  if (!row.cohortTotal) return 0
  return Math.min(100, Math.round((row.memberCount / row.cohortTotal) * 100))
}

/** 新加入提示：最近加入学生的时间晚于本机上次打开该班名单的时间（红点+名字） */
function seenKey(classId: number) {
  return `kxm_class_seen_${userStore.userId || 'me'}_${classId}`
}
function isNewJoiner(row: ClassVO) {
  if (!row.lastJoinedAt) return false
  void seenTick.value
  const seen = localStorage.getItem(seenKey(row.id))
  if (!seen) return true
  return new Date(row.lastJoinedAt).getTime() > new Date(seen).getTime() + 999
}
function markSeen(row: ClassVO) {
  if (row.lastJoinedAt) {
    localStorage.setItem(seenKey(row.id), row.lastJoinedAt)
    seenTick.value++
  }
}

function emptyGroupText(courseName: string) {
  return isTeacher.value
    ? `「${courseName}」还没有教学班，可在上方「课表建议开班」里确认开班`
    : `「${courseName}」还没有班级，点击上方「新建班级」创建`
}

async function loadStudent() {
  loading.value = true
  try {
    const res = await fetchMyClasses()
    myClasses.value = res.data.data || []
  } finally {
    loading.value = false
  }
}

async function loadAllClasses() {
  if (!courses.value.length) return
  loading.value = true
  try {
    const results = await Promise.all(
      courses.value.map(async (c) => {
        try {
          const res = await fetchClasses(c.id)
          return [c.id, res.data.data || []] as const
        } catch {
          return [c.id, [] as ClassVO[]] as const
        }
      })
    )
    for (const [id, rows] of results) classMap[id] = rows
  } finally {
    loading.value = false
  }
}

async function loadCourses() {
  const res = await fetchCourses({ pageNum: 1, pageSize: 100, mine: !userStore.isAdmin })
  courses.value = res.data.data.list || []
  filterCourseId.value = 0
  await loadAllClasses()
}

async function loadTeachings() {
  if (!isTeacher.value) {
    teachings.value = []
    return
  }
  teachingLoading.value = true
  try {
    const res = await fetchMyTeachings()
    teachings.value = res.data.data || []
  } catch {
    teachings.value = []
  } finally {
    teachingLoading.value = false
  }
}

function scrollToSuggestions() {
  nextTick(() => suggestAnchor.value?.scrollIntoView({ behavior: 'smooth', block: 'start' }))
}

function dismissSuggestion(t: TeachingVO) {
  const list = dismissedIds()
  if (!list.includes(t.id)) list.push(t.id)
  localStorage.setItem(dismissedKey(), JSON.stringify(list))
  seenTick.value++
  ElMessage.info('已暂缓创建，可随时让教务调整；需要时刷新页面会重新出现')
}

async function onOpenSuggestion(t: TeachingVO) {
  openingId.value = t.id
  try {
    const res = await openTeachingClass(t.id)
    ElMessage.success(`已创建「${t.cohortName}·${t.courseName}」教学班，邀请码已生成`)
    // 从暂缓列表移除
    const list = dismissedIds().filter((id) => id !== t.id)
    localStorage.setItem(dismissedKey(), JSON.stringify(list))
    await Promise.all([loadTeachings(), loadAllClasses()])
  } catch {
    /* 拦截器已提示 */
  } finally {
    openingId.value = null
  }
}

async function onOpenAll() {
  const list = visibleSuggestions.value.slice()
  if (!list.length) return
  try {
    await ElMessageBox.confirm(
      `确认按课表一次性创建这 ${list.length} 个教学班？\n${list.map((t) => `· ${t.cohortName}·${t.courseName}`).join('\n')}`,
      '一键全部创建',
      { type: 'info', confirmButtonText: '全部创建' }
    )
  } catch {
    return
  }
  openingAll.value = true
  let ok = 0
  let fail = 0
  try {
    for (const t of list) {
      try {
        await openTeachingClass(t.id)
        ok++
      } catch {
        fail++
      }
    }
    if (ok > 0) ElMessage.success(`已创建 ${ok} 个教学班${fail ? `，${fail} 个失败请重试` : ''}`)
    await Promise.all([loadTeachings(), loadAllClasses()])
  } finally {
    openingAll.value = false
  }
}

function openCreate(courseId?: number) {
  className.value = ''
  createCourseId.value = courseId || (filterCourseId.value || courses.value[0]?.id)
  createDlg.value = true
}

async function onCreate() {
  if (!createCourseId.value) {
    ElMessage.warning('请选择所属课程')
    return
  }
  if (!className.value.trim()) {
    ElMessage.warning('请填写班级名称')
    return
  }
  saving.value = true
  try {
    const targetCourseId = createCourseId.value
    const res = await createClass(targetCourseId, className.value.trim())
    const c = res.data.data
    ElMessage.success(`已创建，邀请码：${c.inviteCode}`)
    createDlg.value = false
    if (filterCourseId.value && filterCourseId.value !== targetCourseId) {
      filterCourseId.value = targetCourseId
    }
    await loadAllClasses()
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
    await loadAllClasses()
  } catch {
    /* 取消或接口失败（拦截器已提示） */
  }
}

async function onDelete(row: ClassVO) {
  try {
    await ElMessageBox.confirm(`删除班级「${row.className}」？班级成员关系一并清除，原邀请码失效。`, '提示', { type: 'warning' })
    await deleteClass(row.courseId, row.id)
    ElMessage.success('已删除')
    await loadAllClasses()
  } catch {
    /* 取消或接口失败 */
  }
}

async function loadRoster() {
  if (!memberClassId.value) return
  memberLoading.value = true
  try {
    const res = await fetchClassRoster(memberClassId.value)
    const d = res.data.data
    roster.classId = d.classId
    roster.className = d.className
    roster.cohortName = d.cohortName
    roster.boundCohort = d.boundCohort
    roster.cohortTotal = d.cohortTotal ?? null
    roster.joined = d.joined || []
    roster.notJoined = d.notJoined || []
    notJoinedEmpty.value = !roster.boundCohort ? '未绑定行政班，无法统计未加入名单' : '全员已加入本班'
  } finally {
    memberLoading.value = false
  }
}

async function openMembers(row: ClassVO) {
  memberTitle.value = row.className
  memberClassId.value = row.id
  markSeen(row)
  memberDrawer.value = true
  rosterTab.value = row.cohortTotal != null && row.memberCount >= row.cohortTotal ? 'joined' : (row.notJoinedCount ? 'notJoined' : 'joined')
  roster.joined = []
  roster.notJoined = []
  roster.boundCohort = row.cohortTotal != null
  roster.cohortTotal = row.cohortTotal ?? null
  roster.cohortName = row.cohortName
  notJoinedEmpty.value = '全员已加入本班'
  await loadRoster()
}

async function onRemoveMember(row: { userId: number; name?: string }) {
  try {
    await ElMessageBox.confirm(`把「${row.name || '用户 #' + row.userId}」移出班级？`, '提示', { type: 'warning' })
    await removeClassMember(memberClassId.value!, row.userId)
    ElMessage.success('已移除')
    await loadRoster()
    await loadAllClasses()
  } catch {
    /* 取消或接口失败 */
  }
}

async function copyNotJoined() {
  if (!roster.notJoined.length) return
  const text = roster.notJoined
    .map((m) => `${m.identifier || ''}\t${m.name || '用户 #' + m.userId}`.trim())
    .join('\n')
  try {
    if (navigator.clipboard?.writeText) {
      await navigator.clipboard.writeText(text)
    } else {
      const ta = document.createElement('textarea')
      ta.value = text
      document.body.appendChild(ta)
      ta.select()
      document.execCommand('copy')
      document.body.removeChild(ta)
    }
    ElMessage.success(`已复制 ${roster.notJoined.length} 位未加入学生的名单`)
  } catch {
    ElMessage.warning('复制失败，请手动选择表格内容复制')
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
    loadTeachings()
  }
})
</script>

<style scoped>
.classes-page {
  position: relative;
}

.title-cat {
  position: absolute;
  top: 14px;
  right: 22px;
  opacity: 0.9;
  pointer-events: none;
}

.toolbar {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 12px;
  margin-bottom: 18px;
}

.filter-hint {
  font-family: var(--kx-serif);
  font-size: 12.5px;
  letter-spacing: 0.06em;
  color: #7c7c6f;
}

.code {
  font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  letter-spacing: 1px;
  font-weight: 600;
  color: #2f4a3f;
}

/* 课表建议开班 */
.suggest-box {
  border: 1px solid #d8cfbc;
  border-radius: 12px;
  background:
    radial-gradient(80% 120% at 100% 0%, rgba(233, 223, 202, 0.5) 0%, rgba(233, 223, 202, 0) 60%),
    #fbf8f0;
  padding: 12px 16px 14px;
  margin-bottom: 18px;
  scroll-margin-top: 14px;
  box-shadow: 0 10px 24px -20px rgba(38, 43, 39, 0.45);
}

/* 暂无待确认建议：收成一条细提示，把首屏留给班级列表 */
.suggest-box.is-compact {
  padding: 7px 14px;
  margin-bottom: 12px;
  background: #f8f4ea;
  border-color: #ddd3c0;
  box-shadow: none;
}

.suggest-compact {
  display: flex;
  align-items: center;
  gap: 10px;
  min-height: 30px;
}

.suggest-compact-cat {
  flex: none;
  margin: -2px 0;
}

.suggest-compact-text {
  margin: 0;
  display: flex;
  align-items: baseline;
  flex-wrap: wrap;
  gap: 2px 7px;
  min-width: 0;
  font-size: 12.5px;
  line-height: 1.55;
  color: #64685e;
}

.suggest-compact-text b {
  font-family: var(--kx-serif);
  font-size: 13.5px;
  font-weight: 700;
  letter-spacing: 0.04em;
  color: #2f4a3f;
}

.suggest-sep {
  color: #b3a487;
}

.suggest-head {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-bottom: 10px;
}

.suggest-cat {
  flex: none;
}

.suggest-copy {
  flex: 1;
  min-width: 0;
}

.suggest-title {
  margin: 0 0 2px;
  font-family: var(--kx-serif);
  font-size: 15.5px;
  font-weight: 700;
  letter-spacing: 0.06em;
  color: #2f4a3f;
}

.suggest-desc {
  margin: 0;
  font-size: 12.5px;
  color: #64685e;
  line-height: 1.65;
}

.suggest-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(280px, 1fr));
  gap: 12px;
}

.suggest-card {
  border: 1px solid #e0d7c4;
  border-radius: 10px;
  background: #fffdf7;
  padding: 12px 14px;
  box-shadow: 0 8px 18px -18px rgba(38, 43, 39, 0.5);
}

.sc-title {
  font-family: var(--kx-serif);
  font-size: 15px;
  font-weight: 700;
  letter-spacing: 0.03em;
  color: #2f4a3f;
}

.sc-meta {
  margin: 2px 0 6px;
  font-size: 12.5px;
  color: #7a5a2e;
  font-weight: 600;
}

.sc-line {
  font-size: 12.5px;
  color: #64685e;
  line-height: 1.75;
}

.sc-line b {
  color: #2f4a3f;
}

.sc-actions {
  display: flex;
  gap: 8px;
  margin-top: 10px;
}

.shelves {
  min-height: 120px;
}

.shelf + .shelf {
  margin-top: 22px;
}

.shelf-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 11px 18px;
  background: linear-gradient(90deg, #f0eadc 0%, #f6f1e5 70%, rgba(246, 241, 229, 0.4) 100%);
  border: 1px solid #e0d7c4;
  border-bottom: 1px solid #d4c9b5;
  border-radius: 9px 9px 0 0;
}

.shelf-heading {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 9px;
  min-width: 0;
}

.shelf-mark {
  width: 8px;
  height: 8px;
  background: #a98854;
  transform: rotate(45deg);
  box-shadow: 0 0 0 3px rgba(169, 136, 84, 0.16);
  flex-shrink: 0;
}

.shelf-title {
  margin: 0;
  font-family: var(--kx-serif);
  font-size: 18px;
  font-weight: 700;
  letter-spacing: 0.05em;
  color: #2f4a3f;
  line-height: 1.4;
}

.shelf-meta {
  font-family: var(--kx-serif);
  font-size: 12px;
  letter-spacing: 0.06em;
  color: #7c7c6f;
}

.shelf-tip {
  font-family: var(--kx-serif);
  font-size: 11px;
  letter-spacing: 0.2em;
  color: #a3937a;
  white-space: nowrap;
}

.shelf-table {
  border: 1px solid #e0d7c4;
  border-top: none;
  border-radius: 0 0 9px 9px;
  overflow: hidden;
  background: #fdfbf5;
}

.shelf-table :deep(.el-table th.el-table__cell:first-child),
.shelf-table :deep(.el-table td.el-table__cell:first-child) {
  padding-left: 16px;
}

.cls-name {
  font-family: var(--kx-serif);
  font-weight: 600;
  font-size: 14px;
  letter-spacing: 0.02em;
  color: #26302a;
}

.cls-course {
  display: inline-block;
  margin-left: 8px;
  padding: 0 7px;
  font-family: var(--kx-serif);
  font-size: 11.5px;
  line-height: 1.7;
  letter-spacing: 0.04em;
  color: #7a5a2e;
  background: #f5efe1;
  border: 1px solid #e0d0b2;
  border-radius: 4px;
  vertical-align: 1px;
}

/* 加入进度 */
.prog-line {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 8px;
  font-size: 12.5px;
  color: #43483f;
  line-height: 1.6;
}

.prog-line b {
  color: #2f4a3f;
  font-size: 13.5px;
}

.prog-left {
  color: #7a3038;
  font-weight: 600;
  flex: none;
}

.prog-done {
  color: #2f6a4a;
  font-weight: 600;
  flex: none;
}

.prog-bar {
  height: 6px;
  border-radius: 999px;
  background: #eee6d6;
  overflow: hidden;
  margin: 4px 0 2px;
}

.prog-bar-in {
  height: 100%;
  border-radius: inherit;
  background: linear-gradient(90deg, #a98854 0%, #2f4a3f 100%);
  transition: width 0.3s ease;
}

.new-join-badge {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  margin-top: 5px;
  padding: 1px 8px;
  font-size: 11.5px;
  font-weight: 600;
  color: #7a3038;
  background: #f9eee8;
  border: 1px solid rgba(178, 59, 59, 0.35);
  border-radius: 999px;
  cursor: pointer;
}

.nj-dot {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: #b23b3b;
  box-shadow: 0 0 0 2px rgba(178, 59, 59, 0.2);
}

.muted {
  color: #8b8a7e;
  font-size: 12px;
}

.my-shelf {
  border: 1px solid #e0d7c4;
  border-radius: 9px;
  overflow: hidden;
  background: #fdfbf5;
}

.my-shelf :deep(.el-table th.el-table__cell:first-child),
.my-shelf :deep(.el-table td.el-table__cell:first-child) {
  padding-left: 16px;
}

.empty-shelf {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 6px;
  padding: 34px 16px 30px;
  text-align: center;
  border: 1px dashed #d4c9b5;
  border-radius: 10px;
  background: rgba(253, 251, 245, 0.7);
}

.empty-title {
  margin: 6px 0 0;
  font-family: var(--kx-serif);
  font-size: 17px;
  font-weight: 700;
  letter-spacing: 0.06em;
  color: #2f4a3f;
}

.empty-desc {
  margin: 0;
  font-size: 13px;
  color: #6f7065;
  line-height: 1.7;
  max-width: 46ch;
}

.form-tip {
  margin: -2px 0 0;
  padding: 9px 12px;
  font-family: var(--kx-serif);
  font-size: 12.5px;
  line-height: 1.7;
  color: #6b6250;
  background: #f3ecdb;
  border: 1px dashed #d8c8a8;
  border-radius: 7px;
}

/* 名单抽屉 */
.roster-summary {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 12px;
  margin-bottom: 10px;
  background: #f7f2e6;
  border: 1px solid #e0d7c4;
  border-radius: 10px;
}

.roster-cat {
  flex: none;
}

.roster-copy {
  flex: 1;
  min-width: 0;
}

.roster-line {
  display: flex;
  align-items: baseline;
  gap: 8px;
  font-size: 13.5px;
  color: #2c3830;
  line-height: 1.6;
}

.roster-line b {
  color: #2f4a3f;
  font-size: 15px;
}

.roster-sub {
  margin-top: 2px;
  font-size: 12px;
  color: #64685e;
}

.roster-tabs :deep(.el-tabs__header) {
  margin-bottom: 10px;
}

.not-joined-bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  margin-bottom: 8px;
}
</style>