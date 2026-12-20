<template>
  <div class="edu-page">
    <header class="page-head">
      <div>
        <h2 class="page-title">教务管理</h2>
        <p class="page-desc">
          维护行政班与排课、批量导入学生和教师。行政班与教师名单都来自数据库实时数据；点任意行政班可查看该班学生名单。
        </p>
      </div>
      <div class="head-actions">
        <el-button :icon="Refresh" :loading="anyLoading" @click="reloadAll">刷新</el-button>
      </div>
    </header>

    <!-- 概览 -->
    <section class="stat-grid">
      <div class="stat" v-for="s in stats" :key="s.label">
        <div class="stat-value">{{ s.value }}</div>
        <div class="stat-label">{{ s.label }}</div>
      </div>
    </section>

    <el-tabs v-model="tab" class="edu-tabs" @tab-change="onTabChange">
      <!-- ==================== 行政班 ==================== -->
      <el-tab-pane label="行政班" name="cohort">
        <div class="toolbar">
          <el-input
            v-model="cohortKeyword"
            placeholder="搜班名 / 年级 / 专业"
            clearable
            class="w-240"
            :prefix-icon="Search"
            @keyup.enter="loadCohorts"
            @clear="loadCohorts"
          />
          <el-button @click="loadCohorts">查询</el-button>
          <div class="spacer" />
          <el-button type="primary" :icon="Plus" @click="openCohortCreate">新建行政班</el-button>
        </div>

        <div class="cohort-grid" v-loading="cohortLoading">
          <el-empty v-if="!cohorts.length" description="还没有行政班，点「新建行政班」开始" class="empty-block" />
          <article v-for="c in cohorts" :key="c.id" class="cohort-card" @click="openCohortStudents(c)">
            <div class="cc-top">
              <span class="cc-name">{{ c.cohortName }}</span>
              <el-tag size="small" type="info" effect="plain">{{ c.studentCount }} 人</el-tag>
            </div>
            <div class="cc-meta">
              <span>{{ c.grade || '未填年级' }}</span>
              <span class="dot">·</span>
              <span>{{ c.major || '未填专业' }}</span>
            </div>
            <div class="cc-college">{{ c.college || '未填学院' }}</div>
            <div class="cc-actions" @click.stop>
              <el-button link type="primary" @click="openCohortStudents(c)">学生名单</el-button>
              <el-button link @click="openCohortEdit(c)">编辑</el-button>
              <el-button link type="danger" @click="onDeleteCohort(c)">删除</el-button>
            </div>
          </article>
        </div>
      </el-tab-pane>

      <!-- ==================== 学生 ==================== -->
      <el-tab-pane label="学生" name="student">
        <div class="toolbar">
          <el-input
            v-model="studentKeyword"
            placeholder="搜学号 / 姓名 / 班级"
            clearable
            class="w-220"
            :prefix-icon="Search"
            @keyup.enter="loadStudents"
            @clear="loadStudents"
          />
          <el-select v-model="studentCohortFilter" placeholder="全部行政班" class="w-200" @change="loadStudents">
            <el-option label="全部行政班" value="" />
            <el-option label="未分班" :value="0" />
            <el-option v-for="c in cohortOptions" :key="c.id" :label="c.cohortName" :value="c.id" />
          </el-select>
          <el-button type="primary" @click="loadStudents">查询</el-button>
          <div class="spacer" />
          <el-button plain :icon="Download" @click="downloadTpl('student')">下载模板</el-button>
          <el-button type="success" :icon="Upload" :loading="importing" @click="pickFile('student')">导入学生 Excel</el-button>
        </div>

        <el-table :data="students" v-loading="studentLoading" empty-text="没有符合条件的学生" class="edu-table">
          <el-table-column label="学号" width="130">
            <template #default="{ row }"><span class="mono">{{ row.identifier || '-' }}</span></template>
          </el-table-column>
          <el-table-column label="姓名" min-width="120">
            <template #default="{ row }">
              <div class="cell-main">{{ row.name || '-' }}</div>
              <div class="cell-sub">{{ row.phone || '未填手机号' }}</div>
            </template>
          </el-table-column>
          <el-table-column label="年级 / 专业" min-width="140">
            <template #default="{ row }">
              <div class="cell-main">{{ row.grade || '-' }}</div>
              <div class="cell-sub">{{ row.major || '-' }}</div>
            </template>
          </el-table-column>
          <el-table-column label="所属行政班" min-width="230">
            <template #default="{ row }">
              <el-select
                :model-value="row.cohortId ?? 0"
                placeholder="未分班"
                class="w-200"
                :loading="assigningId === row.userId"
                @change="(val: number) => onAssign(row, val)"
              >
                <el-option label="未分班（移出）" :value="0" />
                <el-option v-for="c in cohortOptions" :key="c.id" :label="c.cohortName" :value="c.id" />
              </el-select>
            </template>
          </el-table-column>
          <el-table-column label="状态" width="96">
            <template #default="{ row }">
              <span class="state" :class="row.status === 1 ? 'off' : 'on'">
                {{ row.status === 1 ? '已禁用' : '正常' }}
              </span>
            </template>
          </el-table-column>
          <el-table-column label="操作" width="160" align="right">
            <template #default="{ row }">
              <el-button link type="primary" @click="onResetPwd(row)">重置密码</el-button>
              <el-button link :type="row.status === 1 ? 'success' : 'danger'" @click="onToggleStatus(row)">
                {{ row.status === 1 ? '启用' : '禁用' }}
              </el-button>
            </template>
          </el-table-column>
        </el-table>
        <div class="pager">
          <el-pagination
            layout="total, prev, pager, next"
            :total="studentTotal"
            :page-size="studentPageSize"
            :current-page="studentPageNum"
            @current-change="(p: number) => { studentPageNum = p; loadStudents() }"
          />
        </div>
      </el-tab-pane>

      <!-- ==================== 教师 ==================== -->
      <el-tab-pane label="教师" name="teacher">
        <div class="toolbar">
          <el-input
            v-model="teacherKeyword"
            placeholder="搜工号 / 姓名 / 学院"
            clearable
            class="w-240"
            :prefix-icon="Search"
          />
          <span class="hint">教师也可以在前台「教师注册」自助注册（工号 T/L 开头 + 数字）</span>
          <div class="spacer" />
          <el-button plain :icon="Download" @click="downloadTpl('teacher')">下载模板</el-button>
          <el-button type="success" :icon="Upload" :loading="importing" @click="pickFile('teacher')">导入教师 Excel</el-button>
        </div>
        <el-table :data="filteredTeachers" v-loading="teacherLoading" empty-text="没有符合条件的教师" class="edu-table">
          <el-table-column label="工号" width="150">
            <template #default="{ row }"><span class="mono">{{ row.identifier || '-' }}</span></template>
          </el-table-column>
          <el-table-column prop="name" label="姓名" min-width="120">
            <template #default="{ row }">{{ row.name || '-' }}</template>
          </el-table-column>
          <el-table-column prop="college" label="学院" min-width="180">
            <template #default="{ row }">{{ row.college || '未填学院' }}</template>
          </el-table-column>
          <el-table-column label="授课门数" width="110" align="right">
            <template #default="{ row }">{{ teacherCourseCount(row) }}</template>
          </el-table-column>
        </el-table>
      </el-tab-pane>

      <!-- ==================== 排课 ==================== -->
      <el-tab-pane label="排课" name="teaching">
        <div class="toolbar">
          <el-input
            v-model="teachingKeyword"
            placeholder="搜课程 / 教师 / 行政班"
            clearable
            class="w-220"
            :prefix-icon="Search"
            @keyup.enter="loadTeachings"
            @clear="loadTeachings"
          />
          <el-select v-model="teachingTerm" placeholder="全部学期" clearable class="w-160" @change="loadTeachings">
            <el-option label="全部学期" value="" />
            <el-option v-for="t in termOptions" :key="t" :label="t" :value="t" />
          </el-select>
          <el-button type="primary" @click="loadTeachings">查询</el-button>
          <div class="spacer" />
          <el-button plain :icon="Bell" :loading="reminding" @click="onRunReminder">发送今日课前提醒</el-button>
          <el-button plain :icon="Download" @click="downloadTpl('teaching')">下载模板</el-button>
          <el-button type="success" :icon="Upload" :loading="importing" @click="pickFile('teaching')">导入排课 Excel</el-button>
          <el-button type="primary" :icon="Plus" @click="openTeachingCreate">新建排课</el-button>
        </div>
        <p class="tip">
          系统每分钟自动检查：某节课开课前 10 分钟，会给上课教师和该行政班学生发站内消息。上面的按钮可立即触发一次（当天该时间段的课各发一次，同一天不重复）。
          「第几周 / 单双周」按「学期设置」页签里该学期的第 1 周起始日计算，没配置时回退到默认（第一学期 9 月 1 日、第二学期次年 2 月 23 日）。
        </p>

        <el-table :data="teachings" v-loading="teachingLoading" empty-text="还没有排课，点「新建排课」或导入 Excel 开始" class="edu-table">
          <el-table-column label="课程 / 教师" min-width="170">
            <template #default="{ row }">
              <div class="cell-main">{{ row.courseName }}</div>
              <div class="cell-sub">{{ row.teacherName || '-' }}</div>
            </template>
          </el-table-column>
          <el-table-column label="行政班 / 学期" min-width="190">
            <template #default="{ row }">
              <div class="cell-main">{{ row.cohortName || '-' }}</div>
              <div class="cell-sub">{{ row.term }}</div>
            </template>
          </el-table-column>
          <el-table-column label="上课时间地点" min-width="320">
            <template #default="{ row }">
              <div v-if="row.slots && row.slots.length" class="slot-list">
                <span v-for="(s, i) in row.slots" :key="i" class="slot-chip">
                  <b>{{ weekdayName(s.weekday) }}</b> {{ s.sections }}节
                  <span class="slot-sub">{{ s.weeks }}<template v-if="s.room"> · {{ s.room }}</template></span>
                </span>
              </div>
              <span v-else class="muted">{{ row.scheduleDesc || '待定' }}</span>
            </template>
          </el-table-column>
          <el-table-column label="教学班" width="100">
            <template #default="{ row }">
              <span class="state" :class="row.status === 1 ? 'on' : 'idle'">{{ row.status === 1 ? '已开班' : '未开班' }}</span>
            </template>
          </el-table-column>
          <el-table-column label="操作" width="130" align="right">
            <template #default="{ row }">
              <el-button link type="primary" @click="openTeachingEdit(row)">编辑</el-button>
              <el-button link type="danger" @click="onDeleteTeaching(row)">删除</el-button>
            </template>
          </el-table-column>
        </el-table>
      </el-tab-pane>

      <!-- ==================== 学期设置 ==================== -->
      <el-tab-pane label="学期设置" name="term">
        <div class="toolbar">
          <span class="hint">配置每个学期的「第 1 周起始日」，用于单双周和课前提醒的周次判断</span>
          <div class="spacer" />
          <el-button type="primary" :icon="Plus" @click="openTermCreate">新增 / 修改学期起始日</el-button>
        </div>
        <p class="tip">
          起始日填第 1 周的任意一天即可，系统按「该日期所在周的周一」作为第 1 周开始（一周从周一到周日）。
          没配置的学期会回退到默认规则：第一学期按 9 月 1 日、第二学期按次年 2 月 23 日所在周算第 1 周。
        </p>

        <el-table :data="termConfigs" v-loading="termLoading" empty-text="还没有学期配置，点右上角新增" class="edu-table">
          <el-table-column label="学期" width="150">
            <template #default="{ row }"><span class="mono">{{ row.term }}</span></template>
          </el-table-column>
          <el-table-column label="第 1 周起始日" width="140">
            <template #default="{ row }">{{ row.startDate }}</template>
          </el-table-column>
          <el-table-column label="第 1 周周一" width="140">
            <template #default="{ row }">{{ row.week1Monday || '-' }}</template>
          </el-table-column>
          <el-table-column label="今天第几周" width="130">
            <template #default="{ row }">
              <span v-if="row.currentWeek" class="state on">第 {{ row.currentWeek }} 周</span>
              <span v-else class="muted">不在本学期</span>
            </template>
          </el-table-column>
          <el-table-column label="备注" min-width="200">
            <template #default="{ row }"><span class="muted">{{ row.remark || '-' }}</span></template>
          </el-table-column>
          <el-table-column label="操作" width="130" align="right">
            <template #default="{ row }">
              <el-button link type="primary" @click="openTermEdit(row)">编辑</el-button>
              <el-button link type="danger" @click="onDeleteTerm(row)">删除</el-button>
            </template>
          </el-table-column>
        </el-table>
      </el-tab-pane>
    </el-tabs>

    <!-- 隐藏文件选择器 -->
    <input ref="fileInput" type="file" accept=".xlsx,.xls" style="display: none" @change="onFileChange" />

    <!-- 行政班学生名单 -->
    <el-drawer v-model="cohortDrawer" :title="`${cohortCurrent?.cohortName || ''} · 学生名单`" size="620px">
      <div class="drawer-head">
        <div class="dh-item"><span class="dh-label">年级</span>{{ cohortCurrent?.grade || '-' }}</div>
        <div class="dh-item"><span class="dh-label">专业</span>{{ cohortCurrent?.major || '-' }}</div>
        <div class="dh-item"><span class="dh-label">学院</span>{{ cohortCurrent?.college || '-' }}</div>
        <div class="dh-item"><span class="dh-label">人数</span>{{ cohortStudents.length }}</div>
      </div>
      <el-table :data="cohortStudents" v-loading="cohortStudentsLoading" empty-text="这个班还没有学生，可用「导入学生 Excel」批量加" class="edu-table">
        <el-table-column label="学号" width="130">
          <template #default="{ row }"><span class="mono">{{ row.identifier || '-' }}</span></template>
        </el-table-column>
        <el-table-column prop="name" label="姓名" min-width="110">
          <template #default="{ row }">{{ row.name || '-' }}</template>
        </el-table-column>
        <el-table-column label="状态" width="96">
          <template #default="{ row }">
            <span class="state" :class="row.status === 1 ? 'off' : 'on'">{{ row.status === 1 ? '已禁用' : '正常' }}</span>
          </template>
        </el-table-column>
        <el-table-column prop="phone" label="手机号" width="140">
          <template #default="{ row }">{{ row.phone || '-' }}</template>
        </el-table-column>
      </el-table>
    </el-drawer>

    <!-- 行政班 新建/编辑 -->
    <el-dialog v-model="cohortDlg" :title="cohortEditId ? '编辑行政班' : '新建行政班'" width="480px">
      <el-form label-width="88px">
        <el-form-item label="名称" required>
          <el-input v-model="cohortForm.cohortName" placeholder="例如：24级软件工程3班" maxlength="64" show-word-limit />
        </el-form-item>
        <el-form-item label="年级">
          <el-input v-model="cohortForm.grade" placeholder="例如：24级" maxlength="16" />
        </el-form-item>
        <el-form-item label="专业">
          <el-input v-model="cohortForm.major" placeholder="例如：软件工程" maxlength="64" />
        </el-form-item>
        <el-form-item label="学院">
          <el-input v-model="cohortForm.college" placeholder="例如：计算机学院" maxlength="64" />
        </el-form-item>
        <el-form-item label="备注">
          <el-input v-model="cohortForm.remark" type="textarea" :rows="2" maxlength="255" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="cohortDlg = false">取消</el-button>
        <el-button type="primary" :loading="cohortSaving" @click="onSaveCohort">保存</el-button>
      </template>
    </el-dialog>

    <!-- 排课 新建/编辑 -->
    <el-dialog v-model="teachingDlg" :title="teachingEditId ? '编辑排课' : '新建排课'" width="680px">
      <el-form label-width="92px">
        <template v-if="!teachingEditId">
          <el-form-item label="课程" required>
            <el-select v-model="teachingForm.courseId" filterable placeholder="选择课程" style="width: 100%">
              <el-option v-for="c in courses" :key="c.id" :label="c.courseName" :value="c.id" />
            </el-select>
          </el-form-item>
          <el-form-item label="授课教师" required>
            <el-select v-model="teachingForm.teacherId" filterable placeholder="选择教师" style="width: 100%">
              <el-option
                v-for="t in teachers"
                :key="t.userId"
                :label="`${t.name || '用户#' + t.userId}${t.identifier ? '（' + t.identifier + '）' : ''}`"
                :value="t.userId"
              />
            </el-select>
          </el-form-item>
          <el-form-item label="行政班" required>
            <el-select v-model="teachingForm.cohortId" filterable placeholder="选择行政班" style="width: 100%">
              <el-option v-for="c in cohortOptions" :key="c.id" :label="c.cohortName" :value="c.id" />
            </el-select>
          </el-form-item>
        </template>
        <el-form-item label="学期" required>
          <el-select v-model="teachingForm.term" filterable allow-create placeholder="选择学期" style="width: 100%">
            <el-option v-for="t in termOptions" :key="t" :label="t" :value="t" />
          </el-select>
        </el-form-item>
        <el-form-item label="上课时间段" required>
          <div class="slots">
            <div v-for="(s, idx) in teachingForm.slots" :key="idx" class="slot-row">
              <el-select v-model="s.weeks" placeholder="周次" style="width: 130px">
                <el-option v-for="w in weekOptions" :key="w" :label="w" :value="w" />
              </el-select>
              <el-select v-model="s.weekday" placeholder="星期" style="width: 100px">
                <el-option v-for="d in weekdayOptions" :key="d.value" :label="d.label" :value="d.value" />
              </el-select>
              <el-select v-model="s.sections" placeholder="节次" style="width: 110px">
                <el-option v-for="sec in sectionOptions" :key="sec" :label="sec + '节'" :value="sec" />
              </el-select>
              <el-input v-model="s.room" placeholder="教室，如 教A301" style="width: 140px" maxlength="64" />
              <el-button link type="danger" :disabled="teachingForm.slots.length <= 1" @click="removeSlot(idx)">删除</el-button>
            </div>
            <el-button link type="primary" @click="addSlot">+ 添加时间段</el-button>
          </div>
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="teachingDlg = false">取消</el-button>
        <el-button type="primary" :loading="teachingSaving" @click="onSaveTeaching">保存</el-button>
      </template>
    </el-dialog>

    <!-- 学期起始日 新增/编辑 -->
    <el-dialog v-model="termDlg" :title="termEditId ? '编辑学期起始日' : '新增学期起始日'" width="500px">
      <el-form label-width="110px">
        <el-form-item label="学期" required>
          <el-select v-model="termForm.term" filterable allow-create placeholder="选择或输入，如 2026-2027-1" style="width: 100%">
            <el-option v-for="t in termOptions" :key="t" :label="t" :value="t" />
          </el-select>
        </el-form-item>
        <el-form-item label="第 1 周起始日" required>
          <el-date-picker
            v-model="termForm.startDate"
            type="date"
            value-format="YYYY-MM-DD"
            format="YYYY-MM-DD"
            placeholder="选第 1 周里的任意一天"
            style="width: 100%"
          />
        </el-form-item>
        <el-form-item label="备注">
          <el-input v-model="termForm.remark" placeholder="例如：2026 秋季学期" maxlength="120" />
        </el-form-item>
      </el-form>
      <p class="tip" style="margin-bottom: 0">
        填第 1 周任意一天即可，保存后系统会按「该日期所在周的周一」显示为第 1 周周一，单双周和课前提醒都会按这个日期算第几周。
      </p>
      <template #footer>
        <el-button @click="termDlg = false">取消</el-button>
        <el-button type="primary" :loading="termSaving" @click="onSaveTerm">保存</el-button>
      </template>
    </el-dialog>

    <!-- 导入结果 -->
    <el-dialog v-model="importResultVisible" title="导入结果" width="560px">
      <div v-if="importResult">
        <p class="imp-summary">
          共 <b>{{ importResult.total }}</b> 行，成功 <b class="ok">{{ importResult.successCount }}</b> 行，失败
          <b class="fail">{{ importResult.failCount }}</b> 行。
        </p>
        <p v-if="importResult.defaultPassword" class="imp-pwd">
          成功导入账号的默认密码统一为：<b>{{ importResult.defaultPassword }}</b>（请提醒学生 / 老师首次登录后修改）
        </p>
        <div v-if="importResult.errors && importResult.errors.length" class="imp-errors">
          <div class="imp-errors-title">失败原因：</div>
          <div v-for="(e, i) in importResult.errors" :key="i" class="imp-error-line">{{ e }}</div>
        </div>
      </div>
      <template #footer>
        <el-button type="primary" @click="importResultVisible = false">知道了</el-button>
      </template>
    </el-dialog>

    <!-- 提醒结果 -->
    <el-dialog v-model="reminderVisible" title="课前提醒发送结果" width="620px">
      <div v-if="reminderResult">
        <p class="reminder-summary">
          {{ reminderResult.checkedAt }} 扫描到 {{ reminderResult.slots }} 个时间段，实际发出
          <b class="ok">{{ reminderResult.sent }}</b> 条提醒（同一天同一节课只发一次）。
        </p>
        <el-table v-if="reminderResult.items.length" :data="reminderResult.items" size="small" max-height="360">
          <el-table-column prop="courseName" label="课程" min-width="110" />
          <el-table-column prop="cohortName" label="行政班" min-width="140" />
          <el-table-column label="时间" width="160">
            <template #default="{ row }">{{ row.weekdayName }} {{ row.sections }}节 {{ row.startTime }}</template>
          </el-table-column>
          <el-table-column prop="room" label="教室" width="100" />
          <el-table-column label="通知" width="110">
            <template #default="{ row }">师 {{ row.teacherCount }} / 生 {{ row.studentCount }}</template>
          </el-table-column>
        </el-table>
        <el-empty v-else description="当前没有需要提醒的课（或今天都已经提醒过了）" :image-size="80" />
      </div>
      <template #footer>
        <el-button type="primary" @click="reminderVisible = false">知道了</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Bell, Download, Plus, Refresh, Search, Upload } from '@element-plus/icons-vue'
import {
  assignStudent,
  createCohort,
  createTeaching,
  deleteCohort,
  deleteTeaching,
  deleteTermConfig,
  downloadTemplate,
  fetchCohortPage,
  fetchCohortList,
  fetchCohortStudents,
  fetchCourses,
  fetchStudentPage,
  fetchTeachers,
  fetchTeachingPage,
  importStudentsExcel,
  importTeachersExcel,
  importTeachingExcel,
  resetStudentPassword,
  runReminder,
  saveTermConfig,
  setStudentStatus,
  updateCohort,
  updateTeaching,
  fetchTermConfigs,
  type CohortVO,
  type ImportResultVO,
  type ReminderResultVO,
  type StudentVO,
  type TeachingSlot,
  type TeachingVO,
  type TermConfigVO,
  type UserBriefVO
} from '@/api'

const tab = ref<'cohort' | 'student' | 'teacher' | 'teaching' | 'term'>('cohort')
const anyLoading = ref(false)

// ---------------- 公共：学期 / 时间段选项 ----------------
const nowYear = new Date().getFullYear()
const termOptions = ref<string[]>([])
for (let y = nowYear - 1; y <= nowYear + 1; y++) {
  termOptions.value.push(`${y}-${y + 1}-1`, `${y}-${y + 1}-2`)
}
const weekOptions = ['1-16周', '1-8周', '1-16周（单）', '1-16周（双）']
const weekdayOptions = [
  { value: 1, label: '周一' },
  { value: 2, label: '周二' },
  { value: 3, label: '周三' },
  { value: 4, label: '周四' },
  { value: 5, label: '周五' },
  { value: 6, label: '周六' },
  { value: 7, label: '周日' }
]
const sectionOptions = ['1-2', '3-4', '5-6', '7-8', '9-10']
function weekdayName(d: number) {
  return ['', '周一', '周二', '周三', '周四', '周五', '周六', '周日'][d] || ''
}

// ---------------- 概览 ----------------
const totals = reactive({ cohorts: 0, students: 0, teachers: 0, teachings: 0 })
const stats = computed(() => [
  { label: '行政班', value: totals.cohorts },
  { label: '学生', value: totals.students },
  { label: '教师', value: totals.teachers },
  { label: '排课记录', value: totals.teachings }
])

// ---------------- 行政班 ----------------
const cohorts = ref<CohortVO[]>([])
const cohortOptions = ref<CohortVO[]>([])
const cohortLoading = ref(false)
const cohortKeyword = ref('')
const cohortDlg = ref(false)
const cohortSaving = ref(false)
const cohortEditId = ref<number | null>(null)
const cohortForm = reactive({ cohortName: '', grade: '', major: '', college: '', remark: '' })

const cohortDrawer = ref(false)
const cohortCurrent = ref<CohortVO | null>(null)
const cohortStudents = ref<StudentVO[]>([])
const cohortStudentsLoading = ref(false)

async function loadCohortOptions() {
  try {
    const res = await fetchCohortList()
    cohortOptions.value = res.data.data || []
  } catch { /* 拦截器已提示 */ }
}

async function loadCohorts() {
  cohortLoading.value = true
  try {
    const res = await fetchCohortPage({ pageNum: 1, pageSize: 100, keyword: cohortKeyword.value || undefined })
    cohorts.value = res.data.data.list || []
    totals.cohorts = res.data.data.total || cohorts.value.length
  } catch { /* 拦截器已提示 */ } finally {
    cohortLoading.value = false
  }
}

async function openCohortStudents(c: CohortVO) {
  cohortCurrent.value = c
  cohortDrawer.value = true
  cohortStudentsLoading.value = true
  cohortStudents.value = []
  try {
    const res = await fetchCohortStudents(c.id)
    cohortStudents.value = res.data.data || []
  } catch { /* 拦截器已提示 */ } finally {
    cohortStudentsLoading.value = false
  }
}

function openCohortCreate() {
  cohortEditId.value = null
  Object.assign(cohortForm, { cohortName: '', grade: '', major: '', college: '', remark: '' })
  cohortDlg.value = true
}

function openCohortEdit(row: CohortVO) {
  cohortEditId.value = row.id
  Object.assign(cohortForm, {
    cohortName: row.cohortName,
    grade: row.grade || '',
    major: row.major || '',
    college: row.college || '',
    remark: row.remark || ''
  })
  cohortDlg.value = true
}

async function onSaveCohort() {
  if (!cohortForm.cohortName.trim()) {
    ElMessage.warning('请填写行政班名称')
    return
  }
  cohortSaving.value = true
  try {
    const body = {
      cohortName: cohortForm.cohortName.trim(),
      grade: cohortForm.grade.trim() || undefined,
      major: cohortForm.major.trim() || undefined,
      college: cohortForm.college.trim() || undefined,
      remark: cohortForm.remark.trim() || undefined
    }
    if (cohortEditId.value) {
      await updateCohort(cohortEditId.value, body)
      ElMessage.success('已保存')
    } else {
      await createCohort(body)
      ElMessage.success('行政班已创建')
    }
    cohortDlg.value = false
    await Promise.all([loadCohorts(), loadCohortOptions()])
    if (tab.value === 'student') await loadStudents()
  } catch { /* 拦截器已提示 */ } finally {
    cohortSaving.value = false
  }
}

async function onDeleteCohort(row: CohortVO) {
  try {
    await ElMessageBox.confirm(`确定删除行政班「${row.cohortName}」吗？班里还有学生时不能删除。`, '删除行政班', { type: 'warning' })
  } catch { return }
  try {
    await deleteCohort(row.id)
    ElMessage.success('已删除')
    await Promise.all([loadCohorts(), loadCohortOptions()])
  } catch { /* 拦截器已提示 */ }
}

// ---------------- 学生 ----------------
const students = ref<StudentVO[]>([])
const studentLoading = ref(false)
const studentKeyword = ref('')
const studentCohortFilter = ref<number | ''>('')
const studentPageNum = ref(1)
const studentPageSize = 10
const studentTotal = ref(0)
const assigningId = ref<number | null>(null)

async function loadStudents() {
  studentLoading.value = true
  try {
    const res = await fetchStudentPage({
      pageNum: studentPageNum.value,
      pageSize: studentPageSize,
      keyword: studentKeyword.value || undefined,
      cohortId: studentCohortFilter.value === '' ? undefined : studentCohortFilter.value
    })
    students.value = res.data.data.list || []
    studentTotal.value = res.data.data.total || 0
    if (studentCohortFilter.value === '' && !studentKeyword.value) totals.students = studentTotal.value
  } catch { /* 拦截器已提示 */ } finally {
    studentLoading.value = false
  }
}

async function onAssign(row: StudentVO, val: number) {
  assigningId.value = row.userId
  try {
    await assignStudent(row.userId, val === 0 ? null : val)
    ElMessage.success(val === 0 ? '已移出行政班' : '已分班')
  } catch { /* 拦截器已提示 */ } finally {
    assigningId.value = null
    await Promise.all([loadStudents(), loadCohorts()])
  }
}

async function onResetPwd(row: StudentVO) {
  try {
    await ElMessageBox.confirm(
      `确定把「${row.name || row.identifier}（${row.identifier}）」的密码重置为初始密码 kxm123456 吗？`,
      '重置密码',
      { type: 'warning' }
    )
  } catch { return }
  try {
    await resetStudentPassword(row.userId)
    ElMessage.success('已重置为初始密码 kxm123456')
  } catch { /* 拦截器已提示 */ }
}

async function onToggleStatus(row: StudentVO) {
  // 后端约定：status=0 正常，status=1 禁用
  const toStatus = row.status === 1 ? 0 : 1
  const label = toStatus === 1 ? '禁用' : '启用'
  try {
    await ElMessageBox.confirm(`确定${label}「${row.name || row.identifier}」的账号吗？`, `${label}账号`, { type: 'warning' })
  } catch { return }
  try {
    await setStudentStatus(row.userId, toStatus)
    ElMessage.success(`已${label}`)
    await loadStudents()
  } catch { /* 拦截器已提示 */ }
}

// ---------------- 教师 ----------------
const teachers = ref<UserBriefVO[]>([])
const teacherLoading = ref(false)
const teacherKeyword = ref('')
const filteredTeachers = computed(() => {
  const kw = teacherKeyword.value.trim().toLowerCase()
  if (!kw) return teachers.value
  return teachers.value.filter((t) =>
    [t.name, t.identifier, t.college].some((v) => (v || '').toLowerCase().includes(kw))
  )
})
const teachingCountByTeacher = computed(() => {
  const map = new Map<string, number>()
  for (const t of teachings.value) {
    const key = (t.teacherName || '').trim()
    if (!key) continue
    map.set(key, (map.get(key) || 0) + 1)
  }
  return map
})
function teacherCourseCount(t: UserBriefVO) {
  return teachingCountByTeacher.value.get((t.name || '').trim()) || 0
}

async function loadTeachers() {
  teacherLoading.value = true
  try {
    const res = await fetchTeachers()
    teachers.value = res.data.data || []
    totals.teachers = teachers.value.length
  } catch { /* 拦截器已提示 */ } finally {
    teacherLoading.value = false
  }
}

// ---------------- 导入 / 模板 ----------------
const fileInput = ref<HTMLInputElement | null>(null)
const importing = ref(false)
const importTarget = ref<'student' | 'teacher' | 'teaching'>('student')
const importResult = ref<ImportResultVO | null>(null)
const importResultVisible = ref(false)

function pickFile(type: 'student' | 'teacher' | 'teaching') {
  importTarget.value = type
  fileInput.value?.click()
}

async function onFileChange(e: Event) {
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  input.value = ''
  if (!file) return
  importing.value = true
  try {
    let res
    if (importTarget.value === 'student') res = await importStudentsExcel(file)
    else if (importTarget.value === 'teacher') res = await importTeachersExcel(file)
    else res = await importTeachingExcel(file)
    importResult.value = res.data.data
    importResultVisible.value = true
    if (importTarget.value === 'student') { await Promise.all([loadStudents(), loadCohorts(), loadCohortOptions()]) }
    else if (importTarget.value === 'teacher') { await loadTeachers() }
    else { await loadTeachings() }
  } catch { /* 拦截器已提示 */ } finally {
    importing.value = false
  }
}

async function downloadTpl(type: 'student' | 'teacher' | 'teaching') {
  try {
    const res = await downloadTemplate(type)
    const names: Record<string, string> = {
      student: '学生导入模板.xlsx',
      teacher: '教师导入模板.xlsx',
      teaching: '排课导入模板.xlsx'
    }
    const blob = new Blob([res.data])
    const url = URL.createObjectURL(blob)
    const a = document.createElement('a')
    a.href = url
    a.download = names[type]
    a.click()
    URL.revokeObjectURL(url)
  } catch { /* 拦截器已提示 */ }
}

// ---------------- 排课 ----------------
const teachings = ref<TeachingVO[]>([])
const teachingLoading = ref(false)
const teachingKeyword = ref('')
const teachingTerm = ref('')
const teachingDlg = ref(false)
const teachingSaving = ref(false)
const teachingEditId = ref<number | null>(null)
interface SlotRow { weeks: string; weekday: number; sections: string; room: string }
const teachingForm = reactive({
  courseId: undefined as number | undefined,
  teacherId: undefined as number | undefined,
  cohortId: undefined as number | undefined,
  term: '',
  slots: [] as SlotRow[]
})
const courses = ref<any[]>([])

function emptySlot(): SlotRow {
  return { weeks: '1-16周', weekday: 1, sections: '1-2', room: '' }
}
function addSlot() {
  teachingForm.slots.push(emptySlot())
}
function removeSlot(idx: number) {
  teachingForm.slots.splice(idx, 1)
}

async function loadTeachings() {
  teachingLoading.value = true
  try {
    const res = await fetchTeachingPage({
      pageNum: 1,
      pageSize: 100,
      keyword: teachingKeyword.value || undefined,
      term: teachingTerm.value || undefined
    })
    teachings.value = res.data.data.list || []
    if (!teachingKeyword.value && !teachingTerm.value) totals.teachings = res.data.data.total || teachings.value.length
  } catch { /* 拦截器已提示 */ } finally {
    teachingLoading.value = false
  }
}

async function loadTeachingRefs() {
  try {
    const [cRes, chRes, tRes] = await Promise.all([
      fetchCourses({ pageNum: 1, pageSize: 200 }),
      fetchCohortList(),
      fetchTeachers()
    ])
    courses.value = cRes.data.data.list || []
    cohortOptions.value = chRes.data.data || []
    teachers.value = tRes.data.data || []
  } catch { /* 拦截器已提示 */ }
}

function openTeachingCreate() {
  teachingEditId.value = null
  Object.assign(teachingForm, {
    courseId: undefined,
    teacherId: undefined,
    cohortId: undefined,
    term: `${nowYear}-${nowYear + 1}-1`,
    slots: [emptySlot()]
  })
  teachingDlg.value = true
  loadTeachingRefs()
}

function openTeachingEdit(row: TeachingVO) {
  teachingEditId.value = row.id
  const slots: SlotRow[] = (row.slots && row.slots.length ? row.slots : []).map((s: TeachingSlot) => ({
    weeks: s.weeks || '1-16周',
    weekday: s.weekday || 1,
    sections: s.sections || '1-2',
    room: s.room || ''
  }))
  if (!slots.length) slots.push({ weeks: '1-16周', weekday: 1, sections: '1-2', room: '' })
  Object.assign(teachingForm, {
    courseId: row.courseId,
    teacherId: row.teacherId,
    cohortId: row.cohortId,
    term: row.term,
    slots
  })
  teachingDlg.value = true
}

async function onSaveTeaching() {
  if (!teachingForm.term) {
    ElMessage.warning('请选择学期')
    return
  }
  if (!teachingEditId.value) {
    if (!teachingForm.courseId || !teachingForm.teacherId || !teachingForm.cohortId) {
      ElMessage.warning('请选择课程、授课教师和行政班')
      return
    }
  }
  if (!teachingForm.slots.length) {
    ElMessage.warning('请至少添加一个上课时间段')
    return
  }
  const slots: TeachingSlot[] = teachingForm.slots.map((s) => ({
    weekday: s.weekday,
    sections: s.sections,
    weeks: s.weeks,
    room: s.room.trim() || undefined
  }))
  teachingSaving.value = true
  try {
    if (teachingEditId.value) {
      await updateTeaching(teachingEditId.value, { term: teachingForm.term, slots })
      ElMessage.success('已保存')
    } else {
      await createTeaching({
        courseId: teachingForm.courseId!,
        teacherId: teachingForm.teacherId!,
        cohortId: teachingForm.cohortId!,
        term: teachingForm.term,
        slots
      })
      ElMessage.success('排课已创建')
    }
    teachingDlg.value = false
    await loadTeachings()
  } catch { /* 拦截器已提示 */ } finally {
    teachingSaving.value = false
  }
}

async function onDeleteTeaching(row: TeachingVO) {
  try {
    await ElMessageBox.confirm(`确定删除「${row.courseName} · ${row.cohortName} · ${row.term}」这条排课吗？`, '删除排课', { type: 'warning' })
  } catch { return }
  try {
    await deleteTeaching(row.id)
    ElMessage.success('已删除')
    await loadTeachings()
  } catch { /* 拦截器已提示 */ }
}

// ---------------- 课前提醒 ----------------
const reminding = ref(false)
const reminderResult = ref<ReminderResultVO | null>(null)
const reminderVisible = ref(false)

async function onRunReminder() {
  reminding.value = true
  try {
    const res = await runReminder({ force: true })
    reminderResult.value = res.data.data
    reminderVisible.value = true
  } catch { /* 拦截器已提示 */ } finally {
    reminding.value = false
  }
}

// ---------------- 学期设置（R2.6） ----------------
const termConfigs = ref<TermConfigVO[]>([])
const termLoading = ref(false)
const termDlg = ref(false)
const termSaving = ref(false)
const termEditId = ref<number | null>(null)
const termForm = reactive({ term: '', startDate: '', remark: '' })

async function loadTermConfigs() {
  termLoading.value = true
  try {
    const res = await fetchTermConfigs()
    termConfigs.value = res.data.data || []
  } catch { /* 拦截器已提示 */ } finally {
    termLoading.value = false
  }
}

function openTermCreate() {
  termEditId.value = null
  Object.assign(termForm, { term: '', startDate: '', remark: '' })
  termDlg.value = true
}

function openTermEdit(row: TermConfigVO) {
  termEditId.value = row.id
  Object.assign(termForm, { term: row.term, startDate: row.startDate, remark: row.remark || '' })
  termDlg.value = true
}

async function onSaveTerm() {
  if (!termForm.term.trim()) {
    ElMessage.warning('请选择或输入学期')
    return
  }
  if (!/^\d{4}-\d{4}-[12]$/.test(termForm.term.trim())) {
    ElMessage.warning('学期格式应为 2026-2027-1（四位年份-四位年份-1 或 2）')
    return
  }
  if (!termForm.startDate) {
    ElMessage.warning('请选择第 1 周起始日')
    return
  }
  termSaving.value = true
  try {
    await saveTermConfig({
      term: termForm.term.trim(),
      startDate: termForm.startDate,
      remark: termForm.remark.trim() || undefined
    })
    ElMessage.success('已保存')
    termDlg.value = false
    await loadTermConfigs()
  } catch { /* 拦截器已提示 */ } finally {
    termSaving.value = false
  }
}

async function onDeleteTerm(row: TermConfigVO) {
  try {
    await ElMessageBox.confirm(
      `确定删除「${row.term}」的起始日配置吗？删除后该学期会回退到默认规则（第一学期 9/1、第二学期次年 2/23）。`,
      '删除学期配置',
      { type: 'warning' }
    )
  } catch { return }
  try {
    await deleteTermConfig(row.id)
    ElMessage.success('已删除')
    await loadTermConfigs()
  } catch { /* 拦截器已提示 */ }
}

// ---------------- tabs ----------------
function onTabChange(name: string | number) {
  if (name === 'cohort') loadCohorts()
  else if (name === 'student') { loadCohortOptions(); loadStudents() }
  else if (name === 'teacher') loadTeachers()
  else if (name === 'teaching') { loadTeachings(); loadCohortOptions(); loadTeachers() }
  else if (name === 'term') loadTermConfigs()
}

async function reloadAll() {
  anyLoading.value = true
  try {
    await Promise.all([loadCohorts(), loadCohortOptions(), loadStudents(), loadTeachers(), loadTeachings(), loadTermConfigs()])
  } finally {
    anyLoading.value = false
  }
}

onMounted(() => {
  loadCohorts()
  loadCohortOptions()
  loadStudents()
  loadTeachers()
  loadTeachings()
  loadTermConfigs()
})
</script>

<style scoped>
.edu-page {
  padding: 4px 2px 12px;
}

.page-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
  margin-bottom: 18px;
}
.page-title {
  margin: 0 0 6px;
  font-size: 22px;
  font-weight: 700;
  color: #262b27;
  letter-spacing: 0.2px;
}
.page-desc {
  margin: 0;
  font-size: 13px;
  line-height: 1.7;
  color: #7c7c6f;
  max-width: 860px;
}

.stat-grid {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 12px;
  margin-bottom: 16px;
}
.stat {
  background: #fdfbf5;
  border: 1px solid #f0eadc;
  border-radius: 14px;
  padding: 14px 16px;
  box-shadow: 0 6px 18px rgba(15, 23, 42, 0.04);
}
.stat-value {
  font-size: 24px;
  font-weight: 700;
  color: #262b27;
  line-height: 1.2;
}
.stat-label {
  margin-top: 4px;
  font-size: 12px;
  color: #8b8a7e;
}

.edu-tabs :deep(.el-tabs__header) {
  margin-bottom: 14px;
}
.edu-tabs :deep(.el-tabs__item) {
  font-size: 14px;
}

.toolbar {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
  margin-bottom: 14px;
}
.spacer {
  flex: 1;
}
.w-160 { width: 160px; }
.w-200 { width: 200px; }
.w-220 { width: 220px; }
.w-240 { width: 240px; }
.hint {
  font-size: 12px;
  color: #8b8a7e;
}
.tip {
  margin: 0 0 12px;
  padding: 8px 12px;
  background: #f3ecdb;
  border: 1px solid #e6ebe8;
  border-radius: 10px;
  font-size: 12.5px;
  color: #5f645b;
  line-height: 1.7;
}

/* 行政班卡片 */
.cohort-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(248px, 1fr));
  gap: 12px;
  min-height: 120px;
}
.empty-block {
  grid-column: 1 / -1;
}
.cohort-card {
  background: #fdfbf5;
  border: 1px solid #f0eadc;
  border-radius: 14px;
  padding: 14px 16px 8px;
  cursor: pointer;
  transition: box-shadow 0.18s, transform 0.18s, border-color 0.18s;
}
.cohort-card:hover {
  border-color: #c9b48c;
  box-shadow: 0 10px 26px rgba(79, 70, 229, 0.1);
  transform: translateY(-1px);
}
.cc-top {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
}
.cc-name {
  font-size: 15px;
  font-weight: 650;
  color: #262b27;
}
.cc-meta {
  margin-top: 8px;
  font-size: 12.5px;
  color: #7c7c6f;
}
.cc-meta .dot {
  margin: 0 6px;
  color: #e0d7c4;
}
.cc-college {
  margin-top: 2px;
  font-size: 12px;
  color: #8b8a7e;
}
.cc-actions {
  margin-top: 10px;
  padding-top: 6px;
  border-top: 1px dashed #f0eadc;
  display: flex;
  justify-content: flex-end;
}

/* 表格内两级信息 */
.cell-main {
  font-size: 13.5px;
  color: #262b27;
  font-weight: 550;
}
.cell-sub {
  margin-top: 2px;
  font-size: 12px;
  color: #8b8a7e;
}
.mono {
  font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  font-size: 13px;
  letter-spacing: 0.4px;
}
.muted {
  color: #b3ab99;
  font-size: 12.5px;
}

/* 状态点 */
.state {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 12.5px;
}
.state::before {
  content: '';
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: currentColor;
}
.state.on { color: #4f7a5a; }
.state.off { color: #8f3b3b; }
.state.idle { color: #8b8a7e; }

/* 时间段 chip */
.slot-list {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}
.slot-chip {
  display: inline-flex;
  align-items: baseline;
  gap: 4px;
  padding: 3px 9px;
  border-radius: 999px;
  background: #f3ecdb;
  border: 1px solid #e6ebe8;
  font-size: 12px;
  color: #2f3a33;
}
.slot-chip b {
  font-weight: 650;
  color: #2f4a3f;
}
.slot-sub {
  color: #8b8a7e;
  margin-left: 2px;
}

.pager {
  display: flex;
  justify-content: flex-end;
  margin-top: 12px;
}

.drawer-head {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 8px 16px;
  padding: 12px 14px;
  margin-bottom: 12px;
  background: #f6f1e5;
  border-radius: 12px;
}
.dh-item {
  font-size: 13px;
  color: #4b544c;
}
.dh-label {
  display: inline-block;
  width: 44px;
  color: #8b8a7e;
  font-size: 12px;
}

.slots {
  width: 100%;
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.slot-row {
  display: flex;
  gap: 8px;
  align-items: center;
  flex-wrap: wrap;
}

.imp-summary {
  margin: 0 0 8px;
}
.imp-summary .ok,
.reminder-summary .ok {
  color: #4f7a5a;
}
.imp-summary .fail {
  color: #8f3b3b;
}
.imp-pwd {
  margin: 0 0 10px;
  padding: 8px 12px;
  background: #eef1ed;
  border-radius: 8px;
  font-size: 13px;
}
.imp-errors {
  max-height: 260px;
  overflow-y: auto;
  padding: 8px 12px;
  background: #f3e8e8;
  border-radius: 8px;
  font-size: 13px;
  color: #8f3b3b;
}
.imp-errors-title {
  font-weight: 600;
  margin-bottom: 4px;
}
.imp-error-line {
  line-height: 1.7;
}
.reminder-summary {
  margin: 0 0 12px;
  font-size: 13px;
  color: #4b544c;
}

@media (max-width: 1100px) {
  .stat-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}
</style>