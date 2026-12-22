import request from './request'

export interface UserInfo {
  id: number
  username?: string
  name: string
  email?: string
  phone?: string
  status?: number
  tenantCode?: string
  deptId?: number
  roles?: string[]
  // R1.5 学籍（/system/user/me 返回；学生未分班为空）
  cohortId?: number | null
  cohortName?: string | null
  grade?: string | null
  major?: string | null
  college?: string | null
}

export interface LoginResponse {
  token: string
  tokenType: string
  expiresIn: number
  user: UserInfo
  roles: string[]
}

export interface MenuNode {
  id: number
  name: string
  path?: string
  component?: string
  permission?: string
  icon?: string
  parentId?: number
  type?: string
  children: MenuNode[]
}

export function login(data: { username: string; password: string }) {
  return request.post<never, { data: { code: number; data: LoginResponse } }>('/auth/login', data)
}

export function fetchMe() {
  return request.get<never, { data: { code: number; data: UserInfo } }>('/system/user/me')
}

export function fetchMenus() {
  return request.get<never, { data: { code: number; data: MenuNode[] } }>('/system/menu/routes')
}

/** 按 id 查用户简要信息（成绩管理里把 userId 显示成姓名，仅管理员/教师） */
export function fetchUserBrief(id: number) {
  return request.get<never, { data: { code: number; data: { id: number; name: string } | null } }>(
    `/system/user/${id}`
  )
}

export interface CoursePayload {
  courseName: string
  college?: string
  major?: string
  teacher?: string
  cateName?: string
  tags?: string
  level?: number
  courseDescription?: string
  simpleDesc?: string
  courseStatus?: number
}

export interface ChapterPayload {
  title: string
  chapterDesc?: string
  level?: number
}

export function fetchCourses(params: {
  pageNum: number
  pageSize: number
  courseName?: string
  courseStatus?: number
  mine?: boolean
  /** true 时只返回当前用户已加入（exam_course_member）的课程；学生端问小喵用 */
  joined?: boolean
}) {
  return request.get<never, { data: { code: number; data: { total: number; list: any[] } } }>(
    '/course/page',
    { params }
  )
}

export function fetchCourseDetail(id: number | string) {
  return request.get<never, { data: { code: number; data: any } }>(`/course/${id}`)
}

export function fetchChapters(id: number | string) {
  return request.get<never, { data: { code: number; data: any[] } }>(`/course/${id}/chapters`)
}

export function fetchCourseCategories() {
  return request.get<never, { data: { code: number; data: string[] } }>('/course/categories')
}

export function createCourse(data: CoursePayload) {
  return request.post<never, { data: { code: number; data: number } }>('/course', data)
}

export function updateCourse(id: number | string, data: CoursePayload) {
  return request.put<never, { data: { code: number } }>(`/course/${id}`, data)
}

export function deleteCourse(id: number | string) {
  return request.delete<never, { data: { code: number } }>(`/course/${id}`)
}

export function publishCourse(id: number | string) {
  return request.post<never, { data: { code: number } }>(`/course/${id}/publish`)
}

export function unpublishCourse(id: number | string) {
  return request.post<never, { data: { code: number } }>(`/course/${id}/unpublish`)
}

export function createChapter(courseId: number | string, data: ChapterPayload) {
  return request.post<never, { data: { code: number; data: number } }>(`/course/${courseId}/chapters`, data)
}

export function updateChapter(courseId: number | string, chapterId: number | string, data: ChapterPayload) {
  return request.put<never, { data: { code: number } }>(`/course/${courseId}/chapters/${chapterId}`, data)
}

export function deleteChapter(courseId: number | string, chapterId: number | string) {
  return request.delete<never, { data: { code: number } }>(`/course/${courseId}/chapters/${chapterId}`)
}

// ---------------------------------------------------------------- 题库 / 试卷 / 作答

function q(params: Record<string, unknown>) {
  return { params }
}

export interface QuestionVO {
  id: number
  type: number
  typeName: string
  categoryId?: number
  subjectName: string
  score: number
  level?: number
  options?: { id: number; optionName: string; optionContent: string }[]
  answer?: string
  analysis?: string
}

export function fetchSubjectStats() {
  return request.get<never, { data: { code: number; data: Record<string, number> } }>('/exam/subject/stats')
}

export function fetchSubjects(params: { type: number; pageNum: number; pageSize: number; keyword?: string }) {
  return request.get<never, { data: { code: number; data: { total: number; list: QuestionVO[] } } }>(
    '/exam/subject/page',
    q(params)
  )
}

export function fetchSubjectDetail(type: number, id: number) {
  return request.get<never, { data: { code: number; data: QuestionVO } }>(`/exam/subject/${type}/${id}`)
}

export function fetchSubjectCategories(type = -1) {
  return request.get<never, { data: { code: number; data: { id: number; categoryName: string }[] } }>(
    '/exam/subject/categories',
    q({ type })
  )
}

export function createSubject(data: any) {
  return request.post<never, { data: { code: number; data: number } }>('/exam/subject', data)
}

export function updateSubject(type: number, id: number, data: any) {
  return request.put<never, { data: { code: number; data: QuestionVO } }>(`/exam/subject/${type}/${id}`, data)
}

export function deleteSubject(type: number, id: number) {
  return request.delete<never, { data: { code: number } }>(`/exam/subject/${type}/${id}`)
}

export function fetchPapers(params: { pageNum: number; pageSize: number; keyword?: string; status?: number }) {
  return request.get<never, { data: { code: number; data: { total: number; list: any[] } } }>(
    '/exam/paper/page',
    q(params)
  )
}

export function fetchPaper(id: number | string) {
  return request.get<never, { data: { code: number; data: any } }>(`/exam/paper/${id}`)
}

export function createPaper(data: any) {
  return request.post<never, { data: { code: number; data: number } }>('/exam/paper', data)
}

/** R5 补：编辑草稿（仅 status=0 可改） */
export function updatePaper(id: number | string, data: any) {
  return request.put<never, { data: { code: number } }>(`/exam/paper/${id}`, data)
}

/** R3 发布：草稿首次发布传 classIds + 开考/截止时间；已发布卷追加班级/延长截止（classIds 可空，endTime 只能延长） */
export function publishPaper(
  id: number | string,
  data: { classIds?: (number | string)[]; startTime?: string; endTime?: string }
) {
  return request.post<never, { data: { code: number; data: any } }>(`/exam/paper/${id}/publish`, data)
}

/** 老师提前收卷：把整张试卷（所有班级）的截止时间设为当前时间 */
export function closePaperEarly(id: number | string) {
  return request.post<never, { data: { code: number; data: { examId: number; endTime: string; alreadyClosed?: boolean } } }>(
    `/exam/paper/${id}/close`
  )
}

/** R3 撤回某班：仅当该班还没有人开考 */
export function recallPaper(id: number | string, classId: number | string) {
  return request.post<never, { data: { code: number; data: any } }>(`/exam/paper/${id}/recall`, { classId })
}

/** R3 该试卷当前绑定的班级 */
export function fetchPaperBindings(id: number | string) {
  return request.get<never, { data: { code: number; data: any[] } }>(`/exam/paper/${id}/classes`)
}

export function deletePaper(id: number) {
  return request.delete<never, { data: { code: number } }>(`/exam/paper/${id}`)
}

export function startExam(examId: number | string) {
  return request.post<never, { data: { code: number; data: any } }>(`/exam/answer/start/${examId}`)
}

export function saveAnswer(data: { recordId: number; subjectId: number; type: number; answer: string }) {
  return request.post<never, { data: { code: number } }>('/exam/answer/save', data)
}

export function submitExam(recordId: number) {
  return request.post<never, { data: { code: number; data: any } }>(`/exam/answer/submit/${recordId}`)
}

export function fetchMyRecords() {
  return request.get<never, { data: { code: number; data: any[] } }>('/exam/answer/my-records')
}

export function fetchRecord(recordId: number | string) {
  return request.get<never, { data: { code: number; data: any } }>(`/exam/answer/record/${recordId}`)
}

/** 成绩管理（教师/管理员）：全部交卷记录 */
export function fetchAllRecords(params: { pageNum: number; pageSize: number; examId?: number; classId?: number }) {
  return request.get<never, { data: { code: number; data: { total: number; list: any[] } } }>(
    '/exam/answer/records',
    { params }
  )
}

export function fetchAnswerStats() {
  return request.get<never, { data: { code: number; data: Record<string, number> } }>('/exam/answer/stats')
}

// ---------------------------------------------------------------- R5-3 阅卷与发布成绩

export interface ScoreConsoleVO {
  bindingId: number
  examId: number
  examName: string
  courseId?: number
  classId: number
  className?: string
  memberCount: number
  submittedCount: number
  pendingReviewCount: number
  /** 0 待发布 / 1 已发布 */
  scoreReleased: number
  scoreReleaseTime?: string | null
  startTime?: string | null
  endTime?: string | null
  /** 是否已截止（有截止时间且当前时间已过） */
  ended?: boolean
  /** 已截止仍未交卷的缺考人数（未截止为 0） */
  absentCount?: number
  /** 缺考成员 userId 列表 */
  absentUserIds?: number[]
}

/** 教师/管理员：成绩发布台（试卷 × 班级） */
export function fetchScoreConsole() {
  return request.get<never, { data: { code: number; data: ScoreConsoleVO[] } }>('/exam/answer/score-console')
}

/** 教师：终评一道主观题（评分 + 评语），返回刷新后的答卷详情 */
export function gradeAnswer(data: { answerId: number; score: number; comment?: string }) {
  return request.post<never, { data: { code: number; data: any } }>('/exam/answer/grade', data)
}

/** 发布成绩（试卷 × 班级；还有主观题没批完会被后端阻止） */
export function releaseScore(data: { examId: number; classId: number }) {
  return request.post<never, { data: { code: number } }>('/exam/answer/score-release', data)
}

/** 撤回成绩发布（回到待发布） */
export function withdrawScore(data: { examId: number; classId: number }) {
  return request.post<never, { data: { code: number } }>('/exam/answer/score-withdraw', data)
}

// ---------------------------------------------------------------- R5-4 班级成绩分析（按得分率口径）

export interface ClassAnalysisVO {
  examId: number
  examName: string
  classId: number
  className?: string
  scoreReleased: number
  totalScore: number
  memberCount: number
  submittedCount: number
  /** 缺考人数（已截止仍未交卷，不计入平均分/及格率/优秀率/分数段） */
  absentCount?: number
  submitRate: number
  avgScore: number
  avgRate: number
  maxScore: number
  maxRate: number
  minScore: number
  minRate: number
  passRate: number
  excellentRate: number
  buckets: { label: string; range: string; count: number; rate: number }[]
  questions: {
    no: number
    subjectId: number
    type: number
    typeName: string
    title: string
    fullScore: number
    avgScore: number
    avgRate: number
    correctRate?: number | null
  }[]
}

export function fetchClassAnalysis(examId: number, classId: number) {
  return request.get<never, { data: { code: number; data: ClassAnalysisVO } }>('/exam/answer/class-analysis', {
    params: { examId, classId }
  })
}
// ---------------------------------------------------------------- F4 课件与知识库
// 口径：课件解析/切分/向量化由 Python AI 服务完成（Java 只发预签名 URL + 投递 RocketMQ），
// 前端只负责上传/替换/删除/重建/轮询任务状态，不参与解析。

export interface MaterialVO {
  id: number
  courseId: number
  chapterId?: number | null
  docId: string
  fileName: string
  objectKey?: string
  ext: string
  sizeBytes: number
  version: number
  /** QUEUED / PARSING / INDEXING / SUCCESS / FAILED */
  status: string
  uploaderName?: string
  createTime?: string
  taskId?: number
  chunkCount?: number
  retryCount?: number
  errorMsg?: string | null
  finishedAt?: string | null
}

export function fetchMaterials(params: {
  courseId: number | string
  pageNum: number
  pageSize: number
  status?: string
}) {
  return request.get<never, { data: { code: number; data: { total: number; list: MaterialVO[] } } }>(
    '/course/material/page',
    q(params)
  )
}

export function uploadMaterial(
  courseId: number | string,
  file: File,
  chapterId?: number,
  onProgress?: (percent: number) => void
) {
  const fd = new FormData()
  fd.append('courseId', String(courseId))
  if (chapterId) fd.append('chapterId', String(chapterId))
  fd.append('file', file)
  return request.post<never, { data: { code: number; data: MaterialVO } }>(
    '/course/material/upload',
    fd,
    {
      headers: { 'Content-Type': 'multipart/form-data' },
      timeout: 120000,
      onUploadProgress: (e) => {
        if (!onProgress) return
        if (e.total) onProgress(Math.min(99, Math.round((e.loaded / e.total) * 100)))
      }
    }
  )
}

export function replaceMaterial(
  id: number,
  file: File,
  onProgress?: (percent: number) => void
) {
  const fd = new FormData()
  fd.append('file', file)
  return request.put<never, { data: { code: number; data: MaterialVO } }>(
    `/course/material/${id}/file`,
    fd,
    {
      headers: { 'Content-Type': 'multipart/form-data' },
      timeout: 120000,
      onUploadProgress: (e) => {
        if (!onProgress) return
        if (e.total) onProgress(Math.min(99, Math.round((e.loaded / e.total) * 100)))
      }
    }
  )
}

export function deleteMaterial(id: number) {
  return request.delete<never, { data: { code: number } }>(`/course/material/${id}`)
}

export function reindexMaterial(id: number) {
  return request.post<never, { data: { code: number; data: MaterialVO } }>(
    `/course/material/${id}/reindex`
  )
}

/** 预签名下载地址（15 分钟有效，直接给浏览器/新窗口用） */
export function fetchMaterialUrl(id: number) {
  return request.get<never, { data: { code: number; data: { url: string; fileName?: string } } }>(
    `/course/material/${id}/url`
  )
}

/** 知识库任务监控（教师/管理员）：按课程/状态筛 */
export function fetchKbTasks(params: {
  pageNum: number
  pageSize: number
  courseId?: number | string
  status?: string
}) {
  return request.get<never, { data: { code: number; data: { total: number; list: MaterialVO[] } } }>(
    '/course/material/task/page',
    q(params)
  )
}

// ---------------------------------------------------------------- A2 班级 / 邀请码 / 按班发布 / 站内消息

export interface ClassVO {
  id: number
  courseId: number
  className: string
  inviteCode: string
  status?: number
  memberCount: number
  teachingId?: number
  cohortId?: number
  cohortName?: string
  teacherId?: number
  teacherName?: string
  /** R5-3 到课册：应到（行政班人数）、还差几人、最近加入的学生 */
  cohortTotal?: number | null
  notJoinedCount?: number | null
  lastJoinerName?: string | null
  lastJoinedAt?: string | null
  createTime?: string
}

export interface MyClassVO {
  classId: number
  courseId: number
  className: string
  courseName: string
  inviteCode: string
  teacherName?: string
  cohortName?: string
  joinedAt?: string
}

export interface ClassMemberVO {
  userId: number
  name?: string
  identifier?: string
  joinedAt?: string
}

export interface ClassRosterVO {
  classId: number
  className: string
  cohortName?: string
  boundCohort: boolean
  cohortTotal?: number | null
  joined: ClassMemberVO[]
  notJoined: ClassMemberVO[]
}

/** R5-3 班级名单（到课册）：已加入 + 未加入（行政班名单对比） */
export function fetchClassRoster(classId: number | string) {
  return request.get<never, { data: { code: number; data: ClassRosterVO } }>(`/course/class/${classId}/roster`)
}

export interface MessageVO {
  id: number
  title: string
  content: string
  type?: number
  sender?: string
  createTime?: string
  read: boolean
}

/** 某门课的班级列表（教师/管理员，仅课程归属教师或管理员） */
export function fetchClasses(courseId: number | string) {
  return request.get<never, { data: { code: number; data: ClassVO[] } }>(`/course/${courseId}/classes`)
}

export function createClass(courseId: number | string, className: string) {
  return request.post<never, { data: { code: number; data: ClassVO } }>(`/course/${courseId}/classes`, { className })
}

export function resetClassCode(courseId: number | string, classId: number | string) {
  return request.post<never, { data: { code: number; data: ClassVO } }>(
    `/course/${courseId}/classes/${classId}/reset-code`
  )
}

export function deleteClass(courseId: number | string, classId: number | string) {
  return request.delete<never, { data: { code: number } }>(`/course/${courseId}/classes/${classId}`)
}

export function fetchClassMembers(classId: number | string) {
  return request.get<never, { data: { code: number; data: ClassMemberVO[] } }>(`/course/class/${classId}/members`)
}

export function removeClassMember(classId: number | string, userId: number | string) {
  return request.delete<never, { data: { code: number } }>(`/course/class/${classId}/members/${userId}`)
}

/** 学生凭邀请码入班 */
export function joinClass(inviteCode: string) {
  return request.post<never, { data: { code: number; data: MyClassVO } }>('/course/class/join', { inviteCode })
}

export function quitClass(classId: number | string) {
  return request.post<never, { data: { code: number } }>(`/course/class/${classId}/quit`)
}

export function fetchMyClasses() {
  return request.get<never, { data: { code: number; data: MyClassVO[] } }>('/course/class/my')
}

/** @deprecated R3 已下线（合并进 publishPaper）；保留占位避免旧引用报错 */
export function publishPaperToClasses(id: number | string, classIds: (number | string)[]) {
  return publishPaper(id, { classIds })
}

export function fetchMessages(params: { pageNum: number; pageSize: number; unreadOnly?: boolean }) {
  return request.get<never, { data: { code: number; data: { total: number; list: MessageVO[] } } }>(
    '/system/message/page',
    q(params)
  )
}

export function fetchUnreadCount() {
  return request.get<never, { data: { code: number; data: { count: number } } }>('/system/message/unread-count')
}

export function markMessageRead(id: number | string) {
  return request.put<never, { data: { code: number } }>(`/system/message/${id}/read`)
}

export function markAllMessagesRead() {
  return request.put<never, { data: { code: number; data: { updated: number } } }>('/system/message/read-all')
}
// ==================== R1 教务基础：行政班 / 学生分班 / 排课 ====================

export interface CohortVO {
  id: number
  cohortName: string
  grade?: string | null
  major?: string | null
  college?: string | null
  remark?: string | null
  status: number
  studentCount: number
  createTime?: string
}

export interface StudentVO {
  userId: number
  identifier?: string
  name?: string
  phone?: string
  email?: string
  cohortId?: number | null
  cohortName?: string | null
  status?: number
  grade?: string | null
  major?: string | null
  college?: string | null
}

export interface UserBriefVO {
  userId: number
  name?: string
  identifier?: string
  college?: string
}

export interface TeachingVO {
  id: number
  courseId: number
  courseName: string
  teacherId: number
  teacherName?: string
  cohortId: number
  cohortName?: string
  term: string
  scheduleDesc?: string | null
  slots?: TeachingSlot[]
  status: number
  classId?: number | null
  /** R5-3 课表建议开班：本行政班应到学生数 */
  cohortStudentCount?: number | null
  createTime?: string
}

export interface TimetableVO {
  id: number
  courseId: number
  courseName: string
  teacherId: number
  teacherName?: string
  term: string
  scheduleDesc?: string | null
  slots?: TeachingSlot[]
  status: number
  classId?: number | null
  className?: string | null
  joined: boolean
}

export function fetchCohortPage(params: { pageNum: number; pageSize: number; keyword?: string }) {
  return request.get<never, { data: { code: number; data: { total: number; list: CohortVO[] } } }>(
    '/system/cohort/page',
    q(params)
  )
}

export function fetchCohortList() {
  return request.get<never, { data: { code: number; data: CohortVO[] } }>('/system/cohort/list')
}

export function createCohort(data: { cohortName: string; grade?: string; major?: string; college?: string; remark?: string }) {
  return request.post<never, { data: { code: number; data: CohortVO } }>('/system/cohort', data)
}

export function updateCohort(
  id: number | string,
  data: { cohortName: string; grade?: string; major?: string; college?: string; remark?: string }
) {
  return request.put<never, { data: { code: number; data: CohortVO } }>(`/system/cohort/${id}`, data)
}

export function deleteCohort(id: number | string) {
  return request.delete<never, { data: { code: number } }>(`/system/cohort/${id}`)
}

export function fetchCohortStudents(id: number | string) {
  return request.get<never, { data: { code: number; data: StudentVO[] } }>(`/system/cohort/${id}/students`)
}

export function fetchStudentPage(params: { pageNum: number; pageSize: number; keyword?: string; cohortId?: number | null }) {
  return request.get<never, { data: { code: number; data: { total: number; list: StudentVO[] } } }>(
    '/system/cohort/student/page',
    q(params)
  )
}

export function assignStudent(userId: number | string, cohortId: number | null) {
  return request.put<never, { data: { code: number } }>('/system/cohort/assign', { userId, cohortId })
}

export function fetchTeachers() {
  return request.get<never, { data: { code: number; data: UserBriefVO[] } }>('/system/cohort/teachers')
}

export function fetchTeachingPage(params: { pageNum: number; pageSize: number; keyword?: string; term?: string }) {
  return request.get<never, { data: { code: number; data: { total: number; list: TeachingVO[] } } }>(
    '/course/teaching/page',
    q(params)
  )
}

export function createTeaching(data: {
  courseId: number
  teacherId: number
  cohortId: number
  term: string
  scheduleDesc?: string
  slots?: TeachingSlot[]
}) {
  return request.post<never, { data: { code: number; data: TeachingVO } }>('/course/teaching', data)
}

export function updateTeaching(id: number | string, data: { term?: string; scheduleDesc?: string; slots?: TeachingSlot[] }) {
  return request.put<never, { data: { code: number; data: TeachingVO } }>(`/course/teaching/${id}`, data)
}

export function deleteTeaching(id: number | string) {
  return request.delete<never, { data: { code: number } }>(`/course/teaching/${id}`)
}

export function fetchMyTeachings() {
  return request.get<never, { data: { code: number; data: TeachingVO[] } }>('/course/teaching/mine')
}

export function fetchTimetable() {
  return request.get<never, { data: { code: number; data: TimetableVO[] } }>('/course/teaching/timetable')
}
// ======================= R2：教务 / 教学班 / 课表 =======================

export interface TeachingSlot {
  weekday: number
  sections: string
  weeks: string
  room?: string
}

export interface ReminderItemVO {
  teachingId: number
  courseName: string
  cohortName?: string
  weekdayName?: string
  sections?: string
  room?: string
  startTime?: string
  teacherCount?: number
  studentCount?: number
  note?: string | null
}

export interface ReminderResultVO {
  checkedAt?: string
  slots: number
  sent: number
  items: ReminderItemVO[]
}
export interface ImportResultVO {
  total: number
  successCount: number
  failCount: number
  defaultPassword?: string
  errors?: string[]
}

export function registerTeacher(data: { identifier: string; name: string; password: string; college: string; phone?: string }) {
  return request.post<never, { data: { code: number; data: UserInfo } }>('/auth/register', data)
}

export function changePassword(oldPassword: string, newPassword: string) {
  return request.post<never, { data: { code: number } }>('/auth/password', { oldPassword, newPassword })
}

export function importStudentsExcel(file: File) {
  const fd = new FormData()
  fd.append('file', file)
  return request.post<never, { data: { code: number; data: ImportResultVO } }>('/system/cohort/student/import', fd, {
    headers: { 'Content-Type': 'multipart/form-data' }
  })
}

export function importTeachersExcel(file: File) {
  const fd = new FormData()
  fd.append('file', file)
  return request.post<never, { data: { code: number; data: ImportResultVO } }>('/system/cohort/teacher/import', fd, {
    headers: { 'Content-Type': 'multipart/form-data' }
  })
}

export function resetStudentPassword(userId: number | string) {
  return request.post<never, { data: { code: number; data: string } }>(`/system/cohort/student/${userId}/reset-password`)
}

export function setStudentStatus(userId: number | string, status: number) {
  return request.put<never, { data: { code: number } }>(`/system/cohort/student/${userId}/status`, { status })
}

export function downloadTemplate(type: 'student' | 'teacher' | 'teaching') {
  return request.get('/system/cohort/template', { params: { type }, responseType: 'blob' })
}

export function importTeachingExcel(file: File) {
  const fd = new FormData()
  fd.append('file', file)
  return request.post<never, { data: { code: number; data: ImportResultVO } }>('/course/teaching/import', fd, {
    headers: { 'Content-Type': 'multipart/form-data' }
  })
}

/** 课前 10 分钟提醒（R2.5）：管理员手动触发一次扫描；force=true 忽略时间窗，当天该时间段的课都发一次 */
export function runReminder(params?: { at?: string; force?: boolean }) {
  return request.post<never, { data: { code: number; data: ReminderResultVO } }>('/course/reminder/run', null, {
    params: { force: params?.force ?? true, at: params?.at || undefined }
  })
}
export function openTeachingClass(id: number | string) {
  return request.post<never, { data: { code: number; data: TeachingVO } }>(`/course/teaching/${id}/open-class`)
}

export function joinTeaching(id: number | string) {
  return request.post<never, { data: { code: number; data: MyClassVO } }>(`/course/teaching/${id}/join`)
}

// ==================== R2.6 学期起始日配置 ====================

export interface TermConfigVO {
  id: number
  term: string
  startDate: string
  week1Monday?: string | null
  remark?: string | null
  updateTime?: string
  currentWeek?: number | null
}

export function fetchTermConfigs() {
  return request.get<never, { data: { code: number; data: TermConfigVO[] } }>('/course/term-config/list')
}

export function saveTermConfig(data: { term: string; startDate: string; remark?: string }) {
  return request.put<never, { data: { code: number; data: TermConfigVO } }>('/course/term-config', data)
}

export function deleteTermConfig(id: number | string) {
  return request.delete<never, { data: { code: number } }>(`/course/term-config/${id}`)
}

// ==================== A4：问小喵 RAG 问答 ====================

export interface QaCitation {
  index: number
  chunk_id?: string
  doc_id?: string
  title?: string
  chunk_index?: number
  score?: number
  text: string
}

export interface QaRetrieval {
  hits?: number
  top_score?: number
  threshold?: number
  course_id?: number
  query?: string
  rewritten_query?: string | null
  refused?: boolean
}

export interface QaAnswer {
  answer: string
  citations: QaCitation[]
  retrieval?: QaRetrieval
  retrieval_ready?: boolean
  provider?: string | null
  model?: string | null
  degraded?: boolean
  /** 发生降级时实际兜底的模型：local=云端失败→本机，cloud=本机失败→云端 */
  fallback_to?: string | null
}

export interface QaHistoryMessage {
  role: 'user' | 'assistant'
  content: string
}

/** 课程内 RAG 问答：云端模型冷启动/限流时可能耗时 30s+，单独放宽超时；docIds 为空表示整门课程 */
export function askCourseQa(
  courseId: number,
  question: string,
  history: QaHistoryMessage[],
  docIds: string[] = []
) {
  return request.post<never, { data: { code: number; data: QaAnswer } }>(
    '/ai/v1/qa',
    { question, course_id: courseId, history, ...(docIds.length ? { doc_ids: docIds } : {}) },
    { timeout: 120000 }
  )
}

export interface QaSuggestionResult {
  questions: string[]
  cached?: boolean
  sources?: string[]
  chunks?: number
  provider?: string | null
  model?: string | null
  degraded?: boolean
  fallback_to?: string | null
}

/** 欢迎页推荐问题：按所选参考课件内容生成；失败/超时由页面回退到内置推荐，不阻塞提问 */
export function fetchQaSuggestion(courseId: number, docIds: string[] = []) {
  return request.post<never, { data: { code: number; data: QaSuggestionResult } }>(
    '/ai/v1/suggestions',
    { course_id: courseId, ...(docIds.length ? { doc_ids: docIds } : {}), count: 3 },
    { timeout: 90000 }
  )
}

export interface QaStreamHandlers {
  onMeta?: (data: { retrieval?: QaRetrieval; retrieval_ready?: boolean }) => void
  onDelta?: (text: string) => void
  onDone?: (data: QaAnswer) => void
}

/** 问小喵流式问答：走 fetch 读取 SSE（meta → delta → done/error），支持 AbortSignal 停止生成。 */
export async function askCourseQaStream(
  courseId: number,
  question: string,
  history: QaHistoryMessage[],
  handlers: QaStreamHandlers,
  signal?: AbortSignal,
  docIds: string[] = []
): Promise<void> {
  const token = localStorage.getItem('kxm_token')
  const res = await fetch('/api/ai/v1/qa', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {})
    },
    body: JSON.stringify({
      question,
      course_id: courseId,
      history,
      stream: true,
      ...(docIds.length ? { doc_ids: docIds } : {})
    }),
    signal
  })

  if (!res.ok) {
    let msg = ''
    try {
      const body = await res.json()
      msg = body?.msg || body?.message || ''
    } catch {
      /* 非 JSON 错误体 */
    }
    throw new Error(msg || `请求失败（${res.status}）`)
  }
  const reader = res.body?.getReader()
  if (!reader) throw new Error('当前浏览器不支持流式回答')
  const decoder = new TextDecoder()
  let buffer = ''
  let finished = false

  const dispatch = (block: string) => {
    for (const line of block.split('\n')) {
      if (!line.startsWith('data:')) continue
      const raw = line.slice(5).trim()
      if (!raw) continue
      let ev: any
      try {
        ev = JSON.parse(raw)
      } catch {
        continue
      }
      if (ev.type === 'meta') {
        handlers.onMeta?.(ev)
      } else if (ev.type === 'delta') {
        if (ev.content) handlers.onDelta?.(String(ev.content))
      } else if (ev.type === 'done') {
        finished = true
        handlers.onDone?.(ev as QaAnswer)
      } else if (ev.type === 'error') {
        throw new Error(ev.message || '生成回答失败')
      }
    }
  }

  while (true) {
    const { value, done } = await reader.read()
    if (done) break
    buffer += decoder.decode(value, { stream: true })
    let idx: number
    while ((idx = buffer.indexOf('\n\n')) >= 0) {
      const block = buffer.slice(0, idx)
      buffer = buffer.slice(idx + 2)
      dispatch(block)
    }
  }
  buffer += decoder.decode()
  if (buffer.trim()) dispatch(buffer)
  if (!finished) throw new Error('回答没有完整返回，请重试')
}

// ==================== A4：学习诊断（问小喵 · 我的学情） ====================

export interface DiagnosisWeakQuestion {
  questionNo: number
  subjectId?: number
  type?: number
  typeName?: string
  subjectName?: string
  studentAnswer?: string
  rightAnswer?: string
  score?: number
  fullScore?: number
  scoreRate?: number
  lostScore?: number
  teacherComment?: string | null
}

export interface DiagnosisCourseCitation {
  index: number
  title?: string
  chunkIndex?: number
  score?: number
  text: string
}

export interface DiagnosisExam {
  recordId: number
  examId?: number
  examName?: string
  score?: number
  totalScore?: number
  submittedAt?: string
}

export interface LearningDiagnosis {
  hasData: boolean
  message?: string
  courseId?: number
  recordId?: number
  examId?: number
  examName?: string
  score?: number
  totalScore?: number
  scoreRate?: number
  correctNumber?: number
  inCorrectNumber?: number
  submittedAt?: string
  availableExams?: DiagnosisExam[]
  weakTop3?: DiagnosisWeakQuestion[]
  aiAvailable?: boolean
  aiMessage?: string
  aiSummary?: string
  courseCitations?: DiagnosisCourseCitation[]
  provider?: string | null
  model?: string | null
  degraded?: boolean
  fallbackTo?: string | null
}

/** 学习诊断事实：只读当前登录学生本人在该课程已发布考试，后端算事实、模型做解释。
 *  withAi=false 时只返回成绩事实与薄弱题，不调用模型（学情页首屏用）；recordId 为空默认最近一次。 */
export function fetchLearningDiagnosis(courseId: number, withAi = true, recordId?: number | null) {
  return request.get<never, { data: { code: number; data: LearningDiagnosis } }>(
    '/exam/answer/diagnosis',
    {
      params: { courseId, withAi, ...(recordId != null ? { recordId } : {}) },
      timeout: 120000
    }
  )
}

export interface DiagnosisAskPayload {
  courseId: number
  recordId?: number | null
  questionNo?: number
  question: string
  history: QaHistoryMessage[]
  docIds?: string[]
}

export interface DiagnosisAskAnswer {
  answer: string
  courseCitations: DiagnosisCourseCitation[]
  provider?: string | null
  model?: string | null
  degraded?: boolean
  fallbackTo?: string | null
}

/** 学情追问 / 整体分析：由后端带成绩事实与课件依据生成回答 */
export function askLearningDiagnosis(payload: DiagnosisAskPayload) {
  return request.post<never, { data: { code: number; data: DiagnosisAskAnswer } }>(
    '/exam/answer/diagnosis/ask',
    payload,
    { timeout: 120000 }
  )
}
