<template>
  <div class="page-card records-page">
    <CatArt variant="peek" :size="72" class="title-cat" />
    <h2 class="page-title">{{ isManager ? '成绩管理' : '我的成绩' }}</h2>
    <p class="page-desc">
      <span v-if="isManager">批改主观题并发布成绩，或按「试卷 × 班级」查看班级整体成绩分析。</span>
      <span v-else>这里只展示老师已经发布的成绩；未发布的考试等老师批改并发布后再来查看。</span>
    </p>

    <!-- R5-4：教师端两个横向页签头 -->
    <div v-if="isManager" class="section-tabs" role="tablist" aria-label="成绩管理功能分区">
      <button
        class="section-tab"
        :class="{ active: activeTab === 'console' }"
        role="tab"
        :aria-selected="activeTab === 'console'"
        @click="switchTab('console')"
      >
        <span class="st-num">壹</span>
        <span class="st-copy">
          <b>阅卷与发布</b>
          <small>复核主观题 · 按班级发布或撤回成绩</small>
        </span>
      </button>
      <button
        class="section-tab"
        role="tab"
        :class="{ active: activeTab === 'analysis' }"
        :aria-selected="activeTab === 'analysis'"
        @click="switchTab('analysis')"
      >
        <span class="st-num">贰</span>
        <span class="st-copy">
          <b>班级成绩分析</b>
          <small>得分率分段 · 各题得分率 · 一眼看懂整班</small>
        </span>
      </button>
    </div>

    <!-- ================= 教师 ================= -->
    <template v-if="isManager">
      <template v-if="activeTab === 'console'">
      <!-- 成绩发布台 -->
      <section class="console-box">
        <div class="console-head">
          <CatArt variant="paper" :size="86" class="console-cat" />
          <div class="console-copy">
            <h3 class="console-title">成绩发布台</h3>
            <p class="console-desc">
              按「试卷 × 班级」发布：主观题全部复核完才能发布；发布后对应班级学生才会在「我的成绩」看到分数与评语，并收到站内消息。可随时撤回。
            </p>
          </div>
          <el-button size="small" :loading="consoleLoading" @click="loadConsole">刷新</el-button>
        </div>

        <div v-if="consoleRows.length" class="console-table-wrap">
          <el-table :data="consoleRows" v-loading="consoleLoading" size="small" style="width: 100%">
            <el-table-column prop="examName" label="试卷" min-width="180" />
            <el-table-column label="班级" min-width="180">
              <template #default="{ row }">{{ row.className || `班级 #${row.classId}` }}</template>
            </el-table-column>
            <el-table-column label="已交卷 / 班级人数" width="140">
              <template #default="{ row }">
                <b>{{ row.submittedCount }}</b><span class="muted"> / {{ row.memberCount }}</span>
              </template>
            </el-table-column>
            <el-table-column label="主观题批改" width="130">
              <template #default="{ row }">
                <el-tag v-if="row.pendingReviewCount > 0" type="warning" size="small">待批改 {{ row.pendingReviewCount }} 份</el-tag>
                <el-tag v-else type="success" size="small" effect="plain">已批改</el-tag>
              </template>
            </el-table-column>
            <el-table-column label="发布状态" width="170">
              <template #default="{ row }">
                <template v-if="row.scoreReleased === 1">
                  <el-tag type="success" size="small">已发布</el-tag>
                  <span v-if="row.scoreReleaseTime" class="muted rel-time">{{ fmt(row.scoreReleaseTime) }}</span>
                </template>
                <el-tag v-else type="info" size="small">待发布</el-tag>
              </template>
            </el-table-column>
            <el-table-column label="操作" width="250" fixed="right">
              <template #default="{ row }">
                <el-button link type="primary" :disabled="row.submittedCount === 0" @click="goGradeBy(row)">
                  去批改
                </el-button>
                <el-button
                  v-if="row.scoreReleased !== 1"
                  link
                  type="success"
                  :loading="releasingKey === `${row.examId}-${row.classId}`"
                  @click="onRelease(row)"
                >发布成绩</el-button>
                <el-button
                  v-else
                  link
                  type="danger"
                  :loading="releasingKey === `${row.examId}-${row.classId}`"
                  @click="onWithdraw(row)"
                >撤回</el-button>
              </template>
            </el-table-column>
          </el-table>
        </div>
        <el-empty v-else-if="!consoleLoading" :image="false" description="还没有可发布的「试卷 × 班级」——先到「试卷与考试」把试卷发布到班级。">
          <CatArt variant="reading" :size="150" class="empty-cat" />
        </el-empty>
      </section>

      <!-- 待批改队列：只有点「去批改」后才展示，平时不铺逐人分数表 -->
      <section v-if="examIdFilter" class="queue-box">
        <div class="queue-head">
          <div>
            <h3 class="queue-title">待批改答卷</h3>
            <p class="queue-desc">按试卷筛选查看答卷，点「批改」给主观题终评分；批完回到发布台发布成绩。</p>
          </div>
          <el-button size="small" @click="clearExamFilter">收起待批改队列</el-button>
        </div>
        <el-table :data="rows" v-loading="loading" style="width: 100%">
          <el-table-column prop="recordId" label="答卷号" width="90" />
          <el-table-column label="答卷人" width="130">
            <template #default="{ row }">{{ nameOf(row.userId) }}</template>
          </el-table-column>
          <el-table-column prop="examName" label="试卷" min-width="180" />
          <el-table-column label="得分" width="110">
            <template #default="{ row }">
              <b class="score">{{ row.score }}</b><span class="muted"> / {{ row.totalScore ?? '—' }}</span>
            </template>
          </el-table-column>
          <el-table-column label="状态" width="100">
            <template #default="{ row }">
              <el-tag :type="row.submitStatus === 1 ? 'success' : 'warning'" size="small">
                {{ row.submitStatus === 1 ? '已交卷' : '作答中' }}
              </el-tag>
            </template>
          </el-table-column>
          <el-table-column prop="endTime" label="交卷时间" width="170" />
          <el-table-column label="操作" width="140" fixed="right">
            <template #default="{ row }">
              <el-button link type="primary" @click="open(row)">复盘</el-button>
              <el-button v-if="row.submitStatus === 1" link type="warning" @click="openGrade(row)">批改</el-button>
            </template>
          </el-table-column>
        </el-table>
        <el-pagination
          style="margin-top: 14px"
          layout="total, prev, pager, next"
          :total="total"
          :page-size="pageSize"
          :current-page="pageNum"
          @current-change="onPage"
        />
      </section>
      </template>

      <!-- R5-4 班级成绩分析：按试卷×班级、得分率口径 -->
      <template v-else>
        <section class="analysis-box" v-loading="analysisLoading">
          <div class="console-head">
            <CatArt variant="scholar" :size="82" class="console-cat" />
            <div class="console-copy">
              <h3 class="console-title">班级成绩分析</h3>
              <p class="console-desc">
                每张试卷总分不同，所以分布与各题难度都按「得分率 = 得分 ÷ 卷面总分」计算：先选试卷，再选所教班级。
              </p>
            </div>
            <el-button size="small" :loading="analysisLoading" @click="loadAnalysis">刷新</el-button>
          </div>

          <div class="analysis-pickers">
            <div class="picker-item">
              <span class="picker-label">试卷</span>
              <el-select v-model="anaExamId" placeholder="选择试卷" style="width: 240px" @change="onAnaExamChange">
                <el-option v-for="e in anaExamOptions" :key="e.examId" :label="e.examName" :value="e.examId" />
              </el-select>
            </div>
            <div class="picker-item">
              <span class="picker-label">班级</span>
              <el-select v-model="anaClassId" placeholder="选择班级" style="width: 280px" @change="loadAnalysis">
                <el-option v-for="c in anaClassOptions" :key="c.classId" :label="c.className || `班级 #${c.classId}`" :value="c.classId" />
              </el-select>
            </div>
            <el-tag v-if="analysis" effect="plain" size="small">卷面总分 {{ analysis.totalScore }} 分</el-tag>
            <el-tag v-if="analysis" :type="analysis.scoreReleased === 1 ? 'success' : 'info'" size="small">
              {{ analysis.scoreReleased === 1 ? '成绩已发布' : '成绩待发布' }}
            </el-tag>
          </div>

          <div v-if="!anaExamOptions.length" class="empty-published" style="padding: 28px 0">
            <CatArt variant="reading" :size="160" class="empty-cat" />
            <p class="empty-title">还没有可分析的试卷</p>
            <p class="empty-desc">先到「试卷与考试」把试卷发布到自己的教学班，这里就会出现对应分析。</p>
          </div>

          <template v-else-if="analysis">
            <!-- KPI 卡 -->
            <el-row :gutter="12" class="ana-kpis">
              <el-col :span="4">
                <div class="kpi">
                  <div class="kpi-num">{{ analysis.submittedCount }}<small> / {{ analysis.memberCount }}</small></div>
                  <div class="kpi-lbl">已交卷 / 班级人数</div>
                  <div class="kpi-sub">提交率 {{ analysis.submitRate }}%</div>
                </div>
              </el-col>
              <el-col :span="4">
                <div class="kpi">
                  <div class="kpi-num">{{ analysis.avgScore }}<small> / {{ analysis.totalScore }}</small></div>
                  <div class="kpi-lbl">平均分</div>
                  <div class="kpi-sub">平均得分率 {{ analysis.avgRate }}%</div>
                </div>
              </el-col>
              <el-col :span="4">
                <div class="kpi">
                  <div class="kpi-num">{{ analysis.maxScore }}<small> 分</small></div>
                  <div class="kpi-lbl">最高分</div>
                  <div class="kpi-sub">得分率 {{ analysis.maxRate }}%</div>
                </div>
              </el-col>
              <el-col :span="4">
                <div class="kpi">
                  <div class="kpi-num">{{ analysis.minScore }}<small> 分</small></div>
                  <div class="kpi-lbl">最低分</div>
                  <div class="kpi-sub">得分率 {{ analysis.minRate }}%</div>
                </div>
              </el-col>
              <el-col :span="4">
                <div class="kpi">
                  <div class="kpi-num">{{ analysis.passRate }}<small>%</small></div>
                  <div class="kpi-lbl">及格率</div>
                  <div class="kpi-sub">得分率 ≥ 60%</div>
                </div>
              </el-col>
              <el-col :span="4">
                <div class="kpi">
                  <div class="kpi-num">{{ analysis.excellentRate }}<small>%</small></div>
                  <div class="kpi-lbl">优秀率</div>
                  <div class="kpi-sub">得分率 ≥ 90%</div>
                </div>
              </el-col>
            </el-row>

            <div v-if="analysis.submittedCount === 0" class="ana-empty-tip">
              <CatArt variant="sleep" :size="96" class="empty-cat" />
              <span>这个班还没有人交卷，等有学生提交后这里会生成分布图与各题得分率。</span>
            </div>

            <!-- 猫助教课堂提醒：按最低得分率的 1–2 题自动生成讲评提示 -->
            <div v-if="catReminder" class="cat-reminder" :class="catReminder.tone">
              <CatArt variant="teacher" :size="52" class="reminder-cat" />
              <div class="reminder-copy">
                <span class="reminder-label">猫助教课堂提醒</span>
                <p class="reminder-text">{{ catReminder.text }}</p>
              </div>
              <span class="reminder-tag">讲评建议</span>
            </div>

            <div v-if="analysis.submittedCount > 0" class="ana-charts">
              <!-- 分数段分布柱状图 -->
              <div class="chart-card chart-card--dist">
                <div class="chart-head">
                  <h4>得分率分段分布</h4>
                  <span class="chart-sub">纵轴为人数 · 按得分率分段</span>
                </div>
                <div class="dist-chart">
                  <div v-for="(b, i) in analysis.buckets" :key="b.label" class="dist-col">
                    <div class="dist-count">{{ b.count }} 人</div>
                    <div class="dist-track">
                      <div
                        class="dist-bar"
                        :class="`tone-${i}`"
                        :style="{ height: barHeight(b.count) }"
                        :title="`${b.label} ${b.range}：${b.count} 人`"
                      />
                    </div>
                    <div class="dist-label">{{ b.label }}</div>
                    <div class="dist-range">{{ b.range }}</div>
                  </div>
                </div>
                <div class="chart-foot">
                  共 {{ analysis.submittedCount }} 份已交卷答卷；不及格 = 得分率 &lt; 60%，优秀 = 得分率 ≥ 90%
                </div>
              </div>

              <!-- 各题得分率：固定高度内滚动，30+ 题也不撑长页面 -->
              <div class="chart-card chart-card--questions">
                <div class="chart-head q-head">
                  <h4>各题得分率</h4>
                  <span class="chart-sub">默认薄弱题在前 · 条形越长掌握越好</span>
                </div>

                <div v-if="allQuestions.length" class="q-toolbar">
                  <div class="q-filter-row">
                    <div class="q-filters" role="group" aria-label="筛选题目">
                      <button
                        v-for="f in filterOptions"
                        :key="f.key"
                        type="button"
                        class="q-filter"
                        :class="{ active: qFilter === f.key }"
                        :aria-pressed="qFilter === f.key"
                        :disabled="f.count === 0"
                        @click="qFilter = f.key"
                      >
                        {{ f.label }}<span class="q-filter-count">{{ f.count }}</span>
                      </button>
                    </div>
                  </div>

                  <div v-if="weakTop3.length" class="q-top3">
                    <span class="top3-label">薄弱题 Top3</span>
                    <button
                      v-for="q in weakTop3"
                      :key="q.no"
                      type="button"
                      class="top3-chip"
                      :class="rateTone(q.avgRate)"
                      :title="`第 ${q.no} 题：${q.title}`"
                      @click="locateQuestion(q.no)"
                    >
                      <b>第 {{ q.no }} 题</b>
                      <span>{{ q.avgRate }}%</span>
                    </button>
                  </div>

                  <div class="q-heat">
                    <span class="heat-label">题号</span>
                    <div class="heat-strip" role="group" aria-label="题号热力条，点击定位题目">
                      <button
                        v-for="q in heatQuestions"
                        :key="q.no"
                        type="button"
                        class="heat-cell"
                        :class="[rateTone(q.avgRate), { current: flashNo === q.no }]"
                        :title="`第 ${q.no} 题 · 得分率 ${q.avgRate}%`"
                        @click="locateQuestion(q.no)"
                      >
                        {{ q.no }}
                      </button>
                    </div>
                  </div>
                </div>

                <div ref="qListRef" class="qbars qbars--scroll">
                  <div
                    v-for="q in visibleQuestions"
                    :key="q.no"
                    class="qbar"
                    :data-qno="q.no"
                    :class="{ 'is-flash': flashNo === q.no }"
                  >
                    <div class="qbar-top">
                      <span class="qbar-no">{{ q.no }}</span>
                      <span class="qbar-title" :title="q.title">{{ q.title }}</span>
                      <span class="qbar-rate" :class="{ weak: q.avgRate < 60 }">{{ q.avgRate }}%</span>
                    </div>
                    <div class="qbar-track">
                      <div
                        class="qbar-fill"
                        :class="{ weak: q.avgRate < 60, mid: q.avgRate >= 60 && q.avgRate < 80 }"
                        :style="{ width: Math.min(100, q.avgRate) + '%' }"
                      />
                    </div>
                    <div class="qbar-meta">
                      {{ q.typeName }} · 满分 {{ q.fullScore }} 分 · 平均 {{ q.avgScore }} 分
                      <template v-if="q.correctRate != null"> · 满分正确率 {{ q.correctRate }}%</template>
                    </div>
                  </div>
                  <div v-if="!visibleQuestions.length" class="qbars-empty">当前筛选下没有题目</div>
                </div>
              </div>
            </div>
          </template>
        </section>
      </template>
    </template>

    <!-- ================= 学生：只看已发布的成绩 ================= -->
    <template v-else>
      <el-row :gutter="12" class="stats">
        <el-col :span="8"><div class="stat"><div class="num">{{ stats.submitted ?? 0 }}</div><div class="lbl">已发布成绩</div></div></el-col>
        <el-col :span="8"><div class="stat"><div class="num">{{ stats.bestScore ?? 0 }}</div><div class="lbl">最高分</div></div></el-col>
        <el-col :span="8"><div class="stat"><div class="num">{{ stats.avgScore ?? 0 }}</div><div class="lbl">平均分</div></div></el-col>
      </el-row>

      <div v-if="!rows.length && !loading" class="empty-published">
        <CatArt variant="reading" :size="190" class="empty-cat" />
        <p class="empty-title">还没有已发布的成绩</p>
        <p class="empty-desc">交卷后等老师批改并发布成绩，再来这里查看分数、老师评语与答卷复盘。</p>
        <el-button type="primary" plain @click="router.push('/papers')">去「试卷与考试」看看</el-button>
      </div>

      <el-table v-else :data="rows" v-loading="loading" style="width: 100%">
        <el-table-column prop="recordId" label="答卷号" width="90" />
        <el-table-column prop="examName" label="试卷" min-width="220" />
        <el-table-column label="得分" width="120">
          <template #default="{ row }">
            <b class="score">{{ row.score }}</b><span class="muted"> / {{ row.totalScore ?? '—' }}</span>
          </template>
        </el-table-column>
        <el-table-column label="对/错" width="100">
          <template #default="{ row }">{{ row.correctNumber }} / {{ row.inCorrectNumber }}</template>
        </el-table-column>
        <el-table-column label="状态" width="110">
          <template #default>
            <el-tag type="success" size="small">已发布</el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="endTime" label="交卷时间" width="180" />
        <el-table-column label="操作" width="120">
          <template #default="{ row }">
            <el-button link type="primary" @click="open(row)">查看复盘</el-button>
          </template>
        </el-table-column>
      </el-table>
    </template>

    <!-- 复盘抽屉（学生：已发布；教师：只读复盘） -->
    <el-drawer v-model="drawer" :title="detail?.examName || '答卷复盘'" size="640px">
      <el-alert
        v-if="detail && detail.scoreReleased === false"
        type="info"
        :closable="false"
        show-icon
        title="成绩尚未发布：教师发布成绩后才能查看得分与正确答案。"
        style="margin-bottom: 12px"
      />
      <template v-if="detail && detail.scoreReleased !== false">
        <el-descriptions :column="3" border size="small" style="margin-bottom: 14px">
          <el-descriptions-item label="得分">{{ detail?.score }} / {{ detail?.totalScore }}</el-descriptions-item>
          <el-descriptions-item label="对/错">{{ detail?.correctNumber }} / {{ detail?.inCorrectNumber }}</el-descriptions-item>
          <el-descriptions-item label="交卷时间">{{ detail?.endTime || '—' }}</el-descriptions-item>
        </el-descriptions>

        <div v-for="(a, i) in detail?.answers || []" :key="a.answerId || i" class="aitem">
          <div class="ahead">
            <el-tag size="small">{{ a.typeName }}</el-tag>
            <span class="stem">{{ plain(a.subjectName) }}</span>
            <span :class="a.markStatus === 1 ? (a.correct ? 'ok' : 'bad') : 'pending'">
              {{ a.score }}/{{ a.fullScore }}
            </span>
          </div>
          <div class="aline">
            <span class="lbl">学生答案</span>
            <span class="val">{{ plain(a.answer) || '（未作答）' }}</span>
          </div>
          <div class="aline">
            <span class="lbl">正确答案</span>
            <span class="val ok-text">{{ plain(a.rightAnswer) || '—' }}</span>
          </div>
          <div v-if="a.markStatus !== 1" class="aline">
            <span class="lbl">状态</span>
            <span class="val pending">待教师 / AI 复核</span>
          </div>
          <!-- 教师评语：发布后学生可见 -->
          <div v-if="a.teacherComment" class="teacher-note">
            <span class="note-tag">教师评语</span>
            <span class="note-text">{{ a.teacherComment }}</span>
          </div>
          <template v-if="isManager && a.aiComment">
            <div class="ai-note">
              <span class="note-tag ai-tag">AI 建议分 {{ a.aiScore ?? '—' }}</span>
              <span class="note-text">{{ a.aiComment }}</span>
              <span v-if="a.aiSuggestion" class="ai-suggest">改进建议：{{ a.aiSuggestion }}</span>
            </div>
          </template>
        </div>
      </template>
      <div v-else-if="detail" class="muted" style="font-size: 13px">
        交卷时间：{{ detail?.endTime || '—' }}
      </div>
    </el-drawer>

    <!-- 教师批改弹窗（居中）：宽屏左右两栏，窄屏自动堆叠 -->
    <el-dialog
      v-model="gradeDrawer"
      :title="gradeDetail ? `批改答卷：${gradeDetail.examName}（答卷 #${gradeDetail.recordId}）` : '批改答卷'"
      width="min(920px, calc(100vw - 48px))"
      align-center
      append-to-body
      destroy-on-close
      class="grade-dialog"
    >
      <div v-loading="gradeLoading" class="grade-dialog-body">
        <template v-if="gradeDetail">
          <el-descriptions :column="3" border size="small" class="grade-summary">
            <el-descriptions-item label="客观题得分">{{ gradeDetail.score - subjectiveGot }}</el-descriptions-item>
            <el-descriptions-item label="当前总分">{{ gradeDetail.score }} / {{ gradeDetail.totalScore }}</el-descriptions-item>
            <el-descriptions-item label="批改状态">
              <el-tag v-if="pendingSubjective.length" type="warning" size="small">待批改 {{ pendingSubjective.length }} 题</el-tag>
              <el-tag v-else type="success" size="small" effect="plain">已批改</el-tag>
            </el-descriptions-item>
          </el-descriptions>

          <div v-if="!subjectiveList.length" class="no-subjective">
            <CatArt variant="wave" :size="120" class="empty-cat" />
            <p>这份答卷没有简答题，客观题已自动判分，无需人工批改。</p>
          </div>

          <div v-for="a in subjectiveList" :key="a.answerId" class="grade-card" :class="{ done: a.gradeStatus === 3 }">
            <div class="ahead">
              <el-tag size="small">简答</el-tag>
              <el-tag v-if="a.gradeStatus === 3" type="success" size="small" effect="plain">已批改</el-tag>
              <el-tag v-else-if="a.gradeStatus === 1" type="warning" size="small">AI 评分中</el-tag>
              <el-tag v-else-if="a.gradeStatus === 2" type="warning" size="small" effect="plain">AI 已评 · 待复核</el-tag>
              <el-tag v-else type="info" size="small">待评分</el-tag>
              <span class="stem">{{ plain(a.subjectName) }}</span>
              <span class="muted">满分 {{ a.fullScore }}</span>
            </div>

            <div class="grade-cols">
              <!-- 左栏：题目、学生作答、参考答案、AI 初评 -->
              <div class="grade-left">
                <div class="aline">
                  <span class="lbl">学生答案</span>
                  <span class="val">{{ plain(a.answer) || '（未作答，系统直接 0 分）' }}</span>
                </div>
                <div class="aline">
                  <span class="lbl">参考答案</span>
                  <span class="val ok-text">{{ plain(a.rightAnswer) || '—' }}</span>
                </div>

                <!-- R5-4 AI 初评面板（仅教师可见）：建议分 + 置信度 + 得分点命中/证据引用 + 评语 -->
                <div v-if="a.aiScore != null || a.aiComment || aiInfo(a)" class="ai-box">
                  <div class="ai-box-head">
                    <el-tag type="warning" size="small" effect="plain">AI 建议分：{{ a.aiScore ?? '—' }} / {{ a.fullScore }}</el-tag>
                    <el-tag
                      v-if="aiInfo(a)?.confidence"
                      size="small"
                      effect="plain"
                      :type="aiInfo(a).confidence === 'high' ? 'success' : aiInfo(a).confidence === 'medium' ? 'warning' : 'danger'"
                    >置信度 {{ confLabel(aiInfo(a).confidence) }}</el-tag>
                    <el-tag v-if="aiInfo(a)?.invalid" type="danger" size="small" effect="plain">无效作答</el-tag>
                    <el-button
                      v-if="a.aiScore != null"
                      size="small"
                      link
                      type="warning"
                      @click="adoptAi(a)"
                    >采纳 AI 建议分</el-button>
                  </div>

                  <div v-if="aiInfo(a)?.invalid" class="ai-warn">
                    判定为无效作答（{{ aiInfo(a).invalid_reason || '空白 / 乱答' }}），系统按 0 分处理，请教师确认。
                  </div>
                  <div v-else-if="aiInfo(a)?.confidence === 'low' || aiInfo(a)?.disagreement" class="ai-warn">
                    低置信度：两次独立评分差异较大，建议教师重点复核后再给终评分。
                  </div>

                  <div v-if="aiInfo(a)?.key_points?.length" class="kp-list">
                    <div class="kp-caption">得分点命中（引用学生原句作证据）</div>
                    <div v-for="(kp, ki) in aiInfo(a).key_points" :key="ki" class="kp-item" :class="kp.hit">
                      <span class="kp-badge">{{ kp.hit === 'full' ? '命中' : kp.hit === 'partial' ? '部分' : '未中' }}</span>
                      <div class="kp-body">
                        <div class="kp-point">
                          {{ kp.point }}
                          <span class="kp-weight">{{ kp.awarded }} / {{ kp.weight }} 分</span>
                        </div>
                        <div v-if="kp.evidence" class="kp-evidence">证据：“{{ kp.evidence }}”</div>
                        <div v-else-if="kp.hit !== 'miss'" class="kp-evidence muted">未找到对应原句，已按规则不给分</div>
                      </div>
                    </div>
                  </div>

                  <p v-if="a.aiComment" class="ai-line"><b>AI 评语：</b>{{ a.aiComment }}</p>
                  <p v-if="a.aiSuggestion" class="ai-line"><b>改进建议：</b>{{ a.aiSuggestion }}</p>
                  <p class="ai-only-tip">
                    AI 初评仅供参考，需教师确认终评分；AI 内容永不展示给学生。
                    <template v-if="aiInfo(a)?.rubric_version"> · 评分规则 {{ aiInfo(a).rubric_version }}</template>
                  </p>
                </div>
              </div>

              <!-- 右栏：教师终评 -->
              <aside class="grade-right" aria-label="教师终评">
                <div class="grade-panel">
                  <div class="grade-panel-head">
                    <span class="grade-panel-title">教师终评</span>
                    <span v-if="a.teacherScore != null" class="grade-saved">已存 {{ a.teacherScore }} 分</span>
                  </div>
                  <div class="grade-row">
                    <span class="grade-label">终评分</span>
                    <el-input-number
                      v-model="gradeForm[a.answerId].score"
                      :min="0"
                      :max="a.fullScore"
                      :step="1"
                      size="small"
                      controls-position="right"
                    />
                    <span class="muted">/ {{ a.fullScore }} 分</span>
                  </div>
                  <div class="grade-row grade-comment">
                    <span class="grade-label">教师评语</span>
                    <el-input
                      v-model="gradeForm[a.answerId].comment"
                      type="textarea"
                      :rows="4"
                      maxlength="500"
                      show-word-limit
                      placeholder="写给学生的评语（发布成绩后学生可见）"
                    />
                  </div>
                  <div class="grade-actions">
                    <el-button
                      type="primary"
                      size="small"
                      :loading="gradingId === a.answerId"
                      @click="saveGrade(a)"
                    >保存批改</el-button>
                  </div>
                </div>
              </aside>
            </div>
          </div>
        </template>
      </div>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage, ElMessageBox } from 'element-plus'
import {
  fetchAllRecords, fetchClassAnalysis, fetchMyRecords, fetchRecord, fetchScoreConsole, fetchUserBrief,
  gradeAnswer, releaseScore, withdrawScore, type ClassAnalysisVO, type ScoreConsoleVO
} from '@/api'
import { useUserStore } from '@/stores/user'
import CatArt from '@/components/CatArt.vue'

const userStore = useUserStore()
const route = useRoute()
const router = useRouter()
const isManager = computed(() => userStore.canManageExam)

const rows = ref<any[]>([])
const stats = ref<Record<string, number>>({})
const loading = ref(false)
const drawer = ref(false)
const detail = ref<any>(null)

const pageNum = ref(1)
const pageSize = ref(10)
const total = ref(0)
const examIdFilter = ref('')

// 成绩发布台
const consoleRows = ref<ScoreConsoleVO[]>([])
const consoleLoading = ref(false)
const releasingKey = ref('')

// R5-4：两个横向页签 + 班级成绩分析
const activeTab = ref<'console' | 'analysis'>('console')
const analysis = ref<ClassAnalysisVO | null>(null)
const analysisLoading = ref(false)
const anaExamId = ref<number | undefined>(undefined)
const anaClassId = ref<number | undefined>(undefined)
const anaExamOptions = computed(() => {
  const seen = new Set<number>()
  const out: { examId: number; examName: string }[] = []
  for (const r of consoleRows.value) {
    if (!seen.has(r.examId)) {
      seen.add(r.examId)
      out.push({ examId: r.examId, examName: r.examName || `试卷 #${r.examId}` })
    }
  }
  return out
})
const anaClassOptions = computed(() =>
  consoleRows.value.filter((r) => r.examId === anaExamId.value)
)

// AI 初评富结构解析
function aiInfo(a: any): any {
  const raw = a?.aiDimensions
  if (!raw) return null
  if (typeof raw === 'object') return raw
  try {
    const obj = JSON.parse(raw)
    return obj && typeof obj === 'object' ? obj : null
  } catch {
    return null
  }
}
function confLabel(c?: string) {
  return c === 'high' ? '高' : c === 'medium' ? '中' : c === 'low' ? '低' : '—'
}
function barHeight(count: number) {
  const max = Math.max(1, ...(analysis.value?.buckets || []).map((b) => b.count))
  if (!count) return '2px'
  return `${Math.max(8, Math.round((count / max) * 100))}%`
}

// ---------- 各题得分率：排序 / 筛选 / 热力条定位 / 猫助教提醒 ----------
type AnaQuestion = ClassAnalysisVO['questions'][number]
type QFilterKey = 'all' | 'weak' | 'objective' | 'subjective'
const qFilter = ref<QFilterKey>('all')
const flashNo = ref<number | null>(null)
const qListRef = ref<HTMLElement | null>(null)
let flashTimer: number | undefined

const allQuestions = computed<AnaQuestion[]>(() => analysis.value?.questions || [])
/** 默认薄弱在前：按得分率升序，同分按题号 */
const sortedQuestions = computed(() =>
  [...allQuestions.value].sort((a, b) => a.avgRate - b.avgRate || a.no - b.no)
)
const weakTop3 = computed(() => sortedQuestions.value.slice(0, 3))
const heatQuestions = computed(() => [...allQuestions.value].sort((a, b) => a.no - b.no))
const filterOptions = computed(() => {
  const qs = allQuestions.value
  return [
    { key: 'all' as const, label: '全部', count: qs.length },
    { key: 'weak' as const, label: '薄弱 <60%', count: qs.filter((q) => q.avgRate < 60).length },
    { key: 'objective' as const, label: '客观题', count: qs.filter((q) => q.type !== 1).length },
    { key: 'subjective' as const, label: '主观题', count: qs.filter((q) => q.type === 1).length }
  ]
})
const visibleQuestions = computed(() => {
  const qs = sortedQuestions.value
  if (qFilter.value === 'weak') return qs.filter((q) => q.avgRate < 60)
  if (qFilter.value === 'objective') return qs.filter((q) => q.type !== 1)
  if (qFilter.value === 'subjective') return qs.filter((q) => q.type === 1)
  return qs
})

function rateTone(rate: number) {
  if (rate < 60) return 'low'
  if (rate < 80) return 'mid'
  return 'high'
}

function shortTitle(title: string, max = 22) {
  const t = (title || '').replace(/\s+/g, ' ').trim()
  return t.length > max ? `${t.slice(0, max)}…` : t
}

/** 按最低得分率的 1–2 题自动生成猫助教讲评提醒 */
const catReminder = computed<{ tone: 'warn' | 'ok'; text: string } | null>(() => {
  if (!analysis.value || analysis.value.submittedCount === 0) return null
  const qs = sortedQuestions.value
  if (!qs.length) return null
  const weak = qs.filter((q) => q.avgRate < 60).slice(0, 2)
  if (weak.length >= 2) {
    return {
      tone: 'warn',
      text: `本班最需要讲评的是第 ${weak[0].no} 题「${shortTitle(weak[0].title)}」（得分率 ${weak[0].avgRate}%）和第 ${weak[1].no} 题（${weak[1].avgRate}%）。建议先带大家拆这两题的得分点，再各配一道同类变式巩固。`
    }
  }
  if (weak.length === 1) {
    const next = qs.find((q) => q.no !== weak[0].no)
    return {
      tone: 'warn',
      text: `本班最需要讲评的是第 ${weak[0].no} 题「${shortTitle(weak[0].title)}」，得分率只有 ${weak[0].avgRate}%。建议先带大家拆一遍得分点${next ? `，再简要回顾第 ${next.no} 题（${next.avgRate}%）` : ''}。`
    }
  }
  const lowest = qs[0]
  if (lowest.avgRate >= 80) {
    return {
      tone: 'ok',
      text: `本班各题得分率都在 80% 以上，整体掌握扎实；最低的是第 ${lowest.no} 题（${lowest.avgRate}%），可留作课后拓展或轻量回顾。`
    }
  }
  return {
    tone: 'ok',
    text: `本班各题得分率都已达到 60%，没有明显薄弱题；最低的是第 ${lowest.no} 题「${shortTitle(lowest.title)}」（${lowest.avgRate}%），可做一次简要回顾把易错点带过。`
  }
})

/** 点击热力条 / Top3：若被筛选隐藏先恢复全部，再滚动到列表内对应题目并高亮 */
function locateQuestion(no: number) {
  if (!visibleQuestions.value.some((q) => q.no === no)) qFilter.value = 'all'
  window.clearTimeout(flashTimer)
  nextTick(() => {
    const wrap = qListRef.value
    const el = wrap?.querySelector<HTMLElement>(`[data-qno="${no}"]`)
    if (wrap && el) {
      const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches
      wrap.scrollTo({ top: Math.max(0, el.offsetTop - 8), behavior: reduce ? 'auto' : 'smooth' })
    }
    flashNo.value = no
    flashTimer = window.setTimeout(() => {
      if (flashNo.value === no) flashNo.value = null
    }, 1600)
  })
}

onBeforeUnmount(() => {
  window.clearTimeout(flashTimer)
})

// 批改抽屉
const gradeDrawer = ref(false)
const gradeLoading = ref(false)
const gradeDetail = ref<any>(null)
const gradeForm = reactive<Record<string, { score: number | undefined; comment: string }>>({})
const gradingId = ref<number | null>(null)

const avgScore = computed(() => {
  const scored = rows.value.filter((r) => r.submitStatus === 1 && typeof r.score === 'number')
  if (!scored.length) return 0
  const sum = scored.reduce((acc, r) => acc + r.score, 0)
  return Math.round((sum / scored.length) * 10) / 10
})

const pendingCount = computed(() => rows.value.filter((r) => r.submitStatus !== 1).length)

const subjectiveList = computed<any[]>(() =>
  (gradeDetail.value?.answers || []).filter((a: any) => a.type === 1)
)
const pendingSubjective = computed<any[]>(() =>
  subjectiveList.value.filter((a: any) => a.gradeStatus !== 3 && (a.answer || '').trim() !== '')
)
const subjectiveGot = computed(() =>
  subjectiveList.value.reduce((sum, a: any) => sum + (typeof a.score === 'number' ? a.score : 0), 0)
)

/** userId -> 姓名缓存，避免每行重复请求 */
const nameCache = ref<Record<number, string>>({})

function nameOf(userId?: number) {
  if (!userId) return '—'
  return nameCache.value[userId] || `#${userId}`
}

async function loadNames() {
  const ids = Array.from(new Set(rows.value.map((r) => r.userId).filter(Boolean))) as number[]
  const missing = ids.filter((id) => !nameCache.value[id])
  if (!missing.length) return
  const results = await Promise.all(
    missing.map((id) =>
      fetchUserBrief(id)
        .then((res) => res.data.data)
        .catch(() => null)
    )
  )
  const next = { ...nameCache.value }
  results.forEach((u, i) => {
    if (u?.name) next[missing[i]] = u.name
  })
  nameCache.value = next
}

function plain(s?: string) {
  return (s || '').replace(/<[^>]+>/g, '').replace(/&ldquo;|&rdquo;/g, '"').trim()
}

function fmt(s?: string) {
  if (!s) return ''
  return String(s).replace('T', ' ').slice(5, 16)
}

async function loadConsole() {
  if (!isManager.value) return
  consoleLoading.value = true
  try {
    const res = await fetchScoreConsole()
    consoleRows.value = res.data.data || []
    // 分析页签的试卷/班级选项跟随发布台数据
    if (!anaExamId.value || !anaExamOptions.value.some((e) => e.examId === anaExamId.value)) {
      anaExamId.value = anaExamOptions.value[0]?.examId
      anaClassId.value = undefined
    }
    if (!anaClassOptions.value.some((c) => c.classId === anaClassId.value)) {
      anaClassId.value = anaClassOptions.value[0]?.classId
    }
  } catch {
    consoleRows.value = []
  } finally {
    consoleLoading.value = false
  }
}

async function reload() {
  loading.value = true
  try {
    if (isManager.value) {
      const params: { pageNum: number; pageSize: number; examId?: number } = {
        pageNum: pageNum.value,
        pageSize: pageSize.value
      }
      const id = Number(examIdFilter.value)
      if (examIdFilter.value && !Number.isNaN(id)) params.examId = id
      const res = await fetchAllRecords(params)
      rows.value = res.data.data.list || []
      total.value = res.data.data.total || 0
      loadNames()
    } else {
      // 学生端统计只按「已发布」的答卷算，未发布的不计入、不露分
      const list = await fetchMyRecords()
      rows.value = list.data.data || []
      const scores = rows.value.map((r: any) => Number(r.score) || 0)
      stats.value = {
        submitted: rows.value.length,
        bestScore: scores.length ? Math.max(...scores) : 0,
        avgScore: scores.length ? Math.round((scores.reduce((a, b) => a + b, 0) / scores.length) * 10) / 10 : 0
      }
    }
  } finally {
    loading.value = false
  }
}

function reloadAll() {
  pageNum.value = 1
  reload()
  if (isManager.value) loadConsole()
}

function onPage(p: number) {
  pageNum.value = p
  reload()
}

function clearExamFilter() {
  examIdFilter.value = ''
  reloadAll()
}

function switchTab(tab: 'console' | 'analysis') {
  activeTab.value = tab
  if (tab === 'analysis') {
    if (!consoleRows.value.length) loadConsole()
    if (anaExamId.value && anaClassId.value) loadAnalysis()
  }
}

function onAnaExamChange() {
  anaClassId.value = anaClassOptions.value[0]?.classId
  loadAnalysis()
}

async function loadAnalysis() {
  qFilter.value = 'all'
  flashNo.value = null
  if (!anaExamId.value || !anaClassId.value) {
    analysis.value = null
    return
  }
  analysisLoading.value = true
  try {
    const res = await fetchClassAnalysis(anaExamId.value, anaClassId.value)
    analysis.value = res.data.data || null
  } catch {
    analysis.value = null
  } finally {
    analysisLoading.value = false
  }
}

function goGradeBy(row: ScoreConsoleVO) {
  activeTab.value = 'console'
  examIdFilter.value = String(row.examId)
  reloadAll()
  nextTick(() => {
    document.querySelector('.queue-box')?.scrollIntoView({ behavior: 'smooth', block: 'start' })
  })
}

async function onRelease(row: ScoreConsoleVO) {
  if (!row.submittedCount) {
    ElMessage.warning('这个班还没有学生交卷，暂时不用发布成绩')
    return
  }
  if (row.pendingReviewCount > 0) {
    ElMessage.warning(`还有 ${row.pendingReviewCount} 份主观题待复核，先点「去批改」批改完才能发布成绩`)
    return
  }
  try {
    await ElMessageBox.confirm(
      `确认把《${row.examName}》的成绩发布给「${row.className || '班级 #' + row.classId}」？\n发布后该班已交卷（${row.submittedCount} 人）的学生会立刻看到分数与评语，并收到站内消息。`,
      '发布成绩',
      { type: 'warning', confirmButtonText: '发布成绩' }
    )
  } catch {
    return
  }
  const key = `${row.examId}-${row.classId}`
  releasingKey.value = key
  try {
    await releaseScore({ examId: row.examId, classId: row.classId })
    ElMessage.success('成绩已发布，已通知该班学生')
    await loadConsole()
    await reload()
  } catch {
    /* 拦截器已提示 */
  } finally {
    releasingKey.value = ''
  }
}

async function onWithdraw(row: ScoreConsoleVO) {
  try {
    await ElMessageBox.confirm(
      `撤回《${row.examName}》在「${row.className || '班级 #' + row.classId}」的成绩发布？\n撤回后学生端「我的成绩」会立即隐藏这次成绩，可重新发布。`,
      '撤回成绩',
      { type: 'warning', confirmButtonText: '撤回' }
    )
  } catch {
    return
  }
  const key = `${row.examId}-${row.classId}`
  releasingKey.value = key
  try {
    await withdrawScore({ examId: row.examId, classId: row.classId })
    ElMessage.success('已撤回，成绩回到待发布')
    await loadConsole()
  } catch {
    /* 拦截器已提示 */
  } finally {
    releasingKey.value = ''
  }
}

async function open(row: any) {
  const res = await fetchRecord(row.recordId)
  detail.value = res.data.data
  drawer.value = true
}

function fillGradeForm(d: any) {
  // 清空旧表单
  Object.keys(gradeForm).forEach((k) => delete gradeForm[k])
  for (const a of (d?.answers || []).filter((x: any) => x.type === 1)) {
    gradeForm[a.answerId] = {
      score: a.teacherScore != null ? a.teacherScore : undefined,
      comment: a.teacherComment || ''
    }
  }
}

async function openGrade(row: any) {
  gradeDrawer.value = true
  gradeLoading.value = true
  gradeDetail.value = null
  try {
    const res = await fetchRecord(row.recordId)
    gradeDetail.value = res.data.data
    fillGradeForm(gradeDetail.value)
  } catch {
    gradeDrawer.value = false
  } finally {
    gradeLoading.value = false
  }
}

function adoptAi(a: any) {
  if (!gradeForm[a.answerId]) return
  if (a.aiScore != null) gradeForm[a.answerId].score = a.aiScore
  if (!gradeForm[a.answerId].comment && a.aiComment) gradeForm[a.answerId].comment = a.aiComment
  ElMessage.success('已填入 AI 建议分与评语，可修改后再保存')
}

async function saveGrade(a: any) {
  const form = gradeForm[a.answerId]
  if (!form || form.score == null) {
    ElMessage.warning('请填写终评分（0 ~ 满分）')
    return
  }
  gradingId.value = a.answerId
  try {
    const res = await gradeAnswer({ answerId: a.answerId, score: form.score, comment: form.comment })
    gradeDetail.value = res.data.data
    fillGradeForm(gradeDetail.value)
    ElMessage.success('已保存批改')
    await loadConsole()
    await reload()
  } catch {
    /* 拦截器已提示 */
  } finally {
    gradingId.value = null
  }
}

onMounted(() => {
  const q = Number(route.query.examId)
  if (userStore.canManageExam && q && !Number.isNaN(q)) {
    examIdFilter.value = String(q)
  }
  reload()
  loadConsole()
})
</script>

<style scoped>
.records-page {
  position: relative;
}

.title-cat {
  position: absolute;
  top: 14px;
  right: 22px;
  opacity: 0.9;
  pointer-events: none;
}

.console-box {
  border: 1px solid #d8cfbc;
  border-radius: 12px;
  background: #fbf8f0;
  padding: 14px 16px 12px;
  margin-bottom: 18px;
  box-shadow: 0 10px 24px -20px rgba(38, 43, 39, 0.45);
}

.console-head {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-bottom: 10px;
}

.console-cat {
  flex: none;
}

.console-copy {
  flex: 1;
  min-width: 0;
}

.console-title {
  margin: 0 0 3px;
  font-family: var(--kx-serif);
  font-size: 16px;
  font-weight: 700;
  letter-spacing: 0.06em;
  color: #2f4a3f;
}

.console-desc {
  margin: 0;
  font-size: 12.5px;
  color: #64685e;
  line-height: 1.65;
}

.rel-time {
  margin-left: 6px;
}

.stats {
  margin-bottom: 16px;
}

.toolbar {
  display: flex;
  gap: 10px;
  margin-bottom: 14px;
}

.stat {
  background: #f6f1e5;
  border: 1px solid #e0d7c4;
  border-radius: 10px;
  padding: 12px 14px;
}

.num {
  font-size: 22px;
  font-weight: 700;
  color: #262b27;
}

.lbl {
  font-size: 12px;
  color: #64685e;
}

.score {
  color: #2f4a3f;
  font-size: 16px;
}

.muted {
  color: #8b8a7e;
  font-size: 12px;
}

.empty-cat {
  margin: 4px auto 8px;
}

.empty-published {
  text-align: center;
  padding: 26px 12px 30px;
  border: 1px dashed #d8cfbc;
  border-radius: 12px;
  background: #fbf8f0;
}

.empty-title {
  margin: 4px 0 6px;
  font-family: var(--kx-serif);
  font-size: 16px;
  font-weight: 700;
  color: #2f4a3f;
  letter-spacing: 0.05em;
}

.empty-desc {
  margin: 0 auto 14px;
  max-width: 420px;
  font-size: 13px;
  color: #64685e;
  line-height: 1.7;
}

.aitem {
  border-bottom: 1px dashed #e0d7c4;
  padding: 12px 0;
}

.ahead {
  display: flex;
  gap: 8px;
  align-items: baseline;
  margin-bottom: 6px;
  flex-wrap: wrap;
}

.stem {
  flex: 1;
  color: #262b27;
  line-height: 1.6;
  min-width: 180px;
}

.aline {
  display: flex;
  gap: 10px;
  margin-left: 6px;
  font-size: 13px;
  line-height: 1.8;
}

.aline .lbl {
  color: #8b8a7e;
  width: 60px;
  flex: none;
  font-size: 12px;
}

.val {
  color: #43483f;
  white-space: pre-wrap;
  word-break: break-word;
}

.ok-text {
  color: #4f7a5a;
}

.ok {
  color: #4f7a5a;
  font-weight: 600;
}

.bad {
  color: #8f3b3b;
  font-weight: 600;
}

.pending {
  color: #b07d3f;
  font-weight: 600;
}

.teacher-note {
  margin: 8px 0 0 6px;
  padding: 8px 10px;
  background: #f3ecdb;
  border: 1px solid #e0d2b6;
  border-radius: 8px;
  font-size: 13px;
  line-height: 1.7;
}

.ai-note {
  margin: 6px 0 0 6px;
  padding: 8px 10px;
  background: #f7f2e6;
  border: 1px dashed #d8c8a8;
  border-radius: 8px;
  font-size: 13px;
  line-height: 1.7;
}

.note-tag {
  display: inline-block;
  margin-right: 6px;
  padding: 0 6px;
  font-size: 11px;
  font-family: var(--kx-serif);
  color: #2f4a3f;
  border: 1px solid rgba(47, 74, 63, 0.4);
  border-radius: 3px;
}

.ai-tag {
  color: #8a5a1f;
  border-color: rgba(138, 90, 31, 0.45);
}

.note-text {
  color: #3b4139;
  white-space: pre-wrap;
}

.ai-suggest {
  display: block;
  margin-top: 4px;
  color: #64685e;
}

.grade-card {
  border: 1px solid #d8cfbc;
  border-radius: 10px;
  padding: 12px 14px;
  margin-bottom: 12px;
  background: #fffdf7;
}

.grade-card.done {
  border-color: #bfd3c2;
  background: #f8fbf6;
}

.ai-box {
  margin: 10px 0 4px 6px;
  padding: 9px 11px;
  border: 1px dashed #d8c8a8;
  border-radius: 8px;
  background: #f7f2e6;
}

.ai-box-head {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 4px;
}

.ai-line {
  margin: 3px 0;
  font-size: 13px;
  color: #3b4139;
  line-height: 1.65;
}

.ai-only-tip {
  margin: 4px 0 0;
  font-size: 11.5px;
  color: #8b8a7e;
}

.grade-form {
  margin: 10px 0 0 6px;
}

.grade-dialog-body {
  min-height: 140px;
}

.grade-summary {
  margin-bottom: 12px;
}

.grade-cols {
  display: grid;
  grid-template-columns: minmax(0, 1.12fr) minmax(270px, 0.88fr);
  gap: 14px;
  margin-top: 8px;
  align-items: start;
}

.grade-left,
.grade-right {
  min-width: 0;
}

.grade-left .aline {
  margin-left: 0;
}

.grade-left .ai-box {
  margin: 10px 0 0;
}

.grade-panel {
  border: 1px solid #e0d5be;
  border-radius: 9px;
  background: #f7f2e6;
  padding: 11px 12px 12px;
}

.grade-panel-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  margin-bottom: 9px;
  padding-bottom: 7px;
  border-bottom: 1px dashed #d8c8a8;
}

.grade-panel-title {
  font-family: var(--kx-serif);
  font-size: 13px;
  font-weight: 700;
  letter-spacing: 0.08em;
  color: #2f4a3f;
}

.grade-saved {
  font-size: 11.5px;
  font-weight: 600;
  color: #4f7a5a;
}

.grade-panel .grade-row {
  margin-bottom: 9px;
}

.grade-panel .grade-label {
  width: 52px;
}

.grade-panel .grade-comment {
  flex-direction: column;
  align-items: stretch;
  gap: 5px;
}

.grade-panel .grade-comment .grade-label {
  width: auto;
}

.grade-panel .grade-comment :deep(.el-textarea) {
  width: 100%;
}

.grade-comment {
  flex-direction: column;
  align-items: stretch;
  gap: 5px;
}

.grade-row {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 8px;
}

.grade-label {
  width: 60px;
  flex: none;
  font-size: 12.5px;
  color: #64685e;
}

.grade-actions {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-left: 0;
}

:global(.grade-dialog) {
  --el-color-primary: #2f4a3f;
  display: flex;
  flex-direction: column;
  max-height: 86vh;
  padding: 0;
  border-radius: 10px;
  overflow: hidden;
  background: #fcf9f3;
  box-shadow: 0 32px 74px -36px rgba(42, 38, 28, 0.55);
}

:global(.grade-dialog .el-dialog__header) {
  flex: none;
  margin: 0;
  padding: 15px 46px 13px 22px;
  border-bottom: 1px solid #ded4c1;
  background: #f8f3e8;
}

:global(.grade-dialog .el-dialog__title) {
  font-family: var(--kx-serif);
  font-size: 15.5px;
  font-weight: 700;
  letter-spacing: 0.04em;
  color: #2f4a3f;
}

:global(.grade-dialog .el-dialog__headerbtn) {
  top: 10px;
  right: 12px;
}

:global(.grade-dialog .el-dialog__body) {
  min-height: 0;
  max-height: calc(86vh - 56px);
  padding: 14px 20px 18px;
  overflow-y: auto;
  scrollbar-width: thin;
  scrollbar-color: #cbbfa8 transparent;
}

:global(.grade-dialog .el-dialog__body::-webkit-scrollbar) {
  width: 7px;
}

:global(.grade-dialog .el-dialog__body::-webkit-scrollbar-thumb) {
  background: #cbbfa8;
  border-radius: 999px;
}

.no-subjective {
  text-align: center;
  padding: 18px 8px;
  color: #64685e;
  font-size: 13px;
}

/* ---------- R5-4 横向双页签 ---------- */
.section-tabs {
  display: flex;
  gap: 12px;
  margin: 4px 0 18px;
}

.section-tab {
  flex: 1;
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 16px;
  text-align: left;
  cursor: pointer;
  border: 1px solid #d8cfbc;
  border-radius: 12px;
  background: #fbf8f0;
  color: #64685e;
  transition: border-color 0.18s ease, background 0.18s ease, box-shadow 0.18s ease;
}

.section-tab:hover {
  border-color: #b9a988;
  background: #fdfaf3;
}

.section-tab:focus-visible {
  outline: 2px solid #2f4a3f;
  outline-offset: 2px;
}

.section-tab.active {
  border-color: #2f4a3f;
  background: linear-gradient(180deg, #fffdf7 0%, #f3ecdb 100%);
  color: #262b27;
  box-shadow: 0 8px 20px -16px rgba(47, 74, 63, 0.8);
}

.st-num {
  flex: none;
  width: 30px;
  height: 30px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  border-radius: 8px;
  font-family: var(--kx-serif);
  font-size: 14px;
  font-weight: 700;
  color: #8b8a7e;
  background: #eee6d4;
  border: 1px solid #ddd0b6;
}

.section-tab.active .st-num {
  color: #fbf8f0;
  background: #2f4a3f;
  border-color: #2f4a3f;
}

.st-copy {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.st-copy b {
  font-family: var(--kx-serif);
  font-size: 15px;
  letter-spacing: 0.05em;
  color: #2f4a3f;
}

.st-copy small {
  font-size: 12px;
  color: #7b7d70;
  line-height: 1.5;
}

/* 待批改队列 */
.queue-box {
  border: 1px solid #d8cfbc;
  border-radius: 12px;
  background: #fffdf7;
  padding: 14px 16px;
}

.queue-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 12px;
  margin-bottom: 10px;
}

.queue-title {
  margin: 0 0 2px;
  font-family: var(--kx-serif);
  font-size: 15px;
  color: #2f4a3f;
  letter-spacing: 0.05em;
}

.queue-desc {
  margin: 0;
  font-size: 12.5px;
  color: #64685e;
}

/* ---------- R5-4 班级成绩分析 ---------- */
.analysis-box {
  border: 1px solid #d8cfbc;
  border-radius: 12px;
  background: #fbf8f0;
  padding: 16px 18px 18px;
  box-shadow: 0 10px 24px -20px rgba(38, 43, 39, 0.45);
}

/* 左上角学者猫：与卡片上、左边距调匀，避免视觉上贴着边框 */
.analysis-box .console-head {
  padding: 2px 4px 0;
  margin-bottom: 12px;
}

.analysis-box .console-cat {
  margin: 0 4px 0 2px;
}

.analysis-pickers {
  display: flex;
  align-items: center;
  gap: 16px;
  flex-wrap: wrap;
  padding: 10px 12px;
  border-radius: 10px;
  background: #f4eddd;
  border: 1px solid #e2d6bf;
  margin-bottom: 14px;
}

.picker-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.picker-label {
  font-size: 12.5px;
  color: #64685e;
  font-family: var(--kx-serif);
  font-weight: 600;
}

.ana-kpis {
  margin-bottom: 14px;
}

.kpi {
  background: #fffdf7;
  border: 1px solid #e0d5be;
  border-radius: 10px;
  padding: 11px 12px 10px;
  height: 100%;
  box-sizing: border-box;
}

.kpi-num {
  font-family: var(--kx-serif);
  font-size: 22px;
  font-weight: 700;
  color: #2f4a3f;
  line-height: 1.25;
}

.kpi-num small {
  font-size: 12px;
  font-weight: 400;
  color: #8b8a7e;
  font-family: inherit;
}

.kpi-lbl {
  margin-top: 3px;
  font-size: 12px;
  color: #565b50;
}

.kpi-sub {
  margin-top: 1px;
  font-size: 11.5px;
  color: #8b8a7e;
}

.ana-empty-tip {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 10px;
  padding: 16px;
  color: #64685e;
  font-size: 13px;
  background: #fffdf7;
  border: 1px dashed #d8cfbc;
  border-radius: 10px;
}

/* 猫助教课堂提醒 */
.cat-reminder {
  display: flex;
  align-items: center;
  gap: 12px;
  margin: 0 0 14px;
  padding: 8px 14px 8px 10px;
  border: 1px solid #d8cfbc;
  border-radius: 10px;
  background: linear-gradient(90deg, #f6f0e2 0%, #fbf8f0 72%);
}

.cat-reminder.warn {
  border-color: #e0c9b3;
  background: linear-gradient(90deg, #f8eee3 0%, #fbf8f0 72%);
}

.reminder-cat {
  flex: none;
  margin: -4px 0;
}

.reminder-copy {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.reminder-label {
  font-family: var(--kx-serif);
  font-size: 11.5px;
  font-weight: 700;
  letter-spacing: 0.12em;
  color: #2f4a3f;
}

.cat-reminder.warn .reminder-label {
  color: #7a3038;
}

.reminder-text {
  margin: 0;
  font-size: 12.8px;
  line-height: 1.65;
  color: #43483f;
}

.reminder-tag {
  flex: none;
  align-self: flex-start;
  margin-top: 3px;
  padding: 1px 7px;
  border: 1px solid #d9c4a2;
  border-radius: 3px;
  background: #fffaf0;
  font-family: var(--kx-serif);
  font-size: 11px;
  letter-spacing: 0.08em;
  color: #7a5a2e;
}

.ana-charts {
  display: grid;
  grid-template-columns: minmax(0, 1.05fr) minmax(0, 1fr);
  gap: 14px;
  align-items: stretch;
}

.chart-card {
  background: #fffdf7;
  border: 1px solid #e0d5be;
  border-radius: 12px;
  padding: 14px 16px 12px;
  min-width: 0;
  height: 440px;
  display: flex;
  flex-direction: column;
  box-sizing: border-box;
}

.chart-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 10px;
  flex-wrap: wrap;
  margin-bottom: 12px;
}

.chart-head h4 {
  margin: 0;
  font-family: var(--kx-serif);
  font-size: 14.5px;
  color: #2f4a3f;
  letter-spacing: 0.05em;
}

.chart-sub {
  font-size: 11.5px;
  color: #8b8a7e;
}

.dist-chart {
  display: flex;
  align-items: flex-end;
  justify-content: space-around;
  gap: 10px;
  flex: 1;
  min-height: 0;
  padding: 10px 4px 0;
  border-bottom: 1px solid #d8cfbc;
  box-sizing: border-box;
}

.dist-col {
  flex: 1;
  max-width: 96px;
  height: 100%;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: flex-end;
  min-width: 0;
}

.dist-count {
  font-size: 12px;
  color: #3b4139;
  font-weight: 600;
  margin-bottom: 4px;
  white-space: nowrap;
}

.dist-track {
  width: 100%;
  max-width: 44px;
  height: 264px;
  display: flex;
  align-items: flex-end;
  justify-content: center;
}

.dist-bar {
  width: 100%;
  border-radius: 5px 5px 0 0;
  transition: height 0.35s ease;
  min-height: 2px;
}

.dist-bar.tone-0 { background: #9a4b45; }
.dist-bar.tone-1 { background: #c08a4a; }
.dist-bar.tone-2 { background: #b9a35a; }
.dist-bar.tone-3 { background: #6f9378; }
.dist-bar.tone-4 { background: #2f5a46; }

.dist-label {
  margin-top: 7px;
  font-size: 12.5px;
  color: #3b4139;
  font-weight: 600;
  font-family: var(--kx-serif);
  white-space: nowrap;
}

.dist-range {
  font-size: 10.5px;
  color: #8b8a7e;
  margin-top: 1px;
  white-space: nowrap;
}

.chart-foot {
  margin-top: 9px;
  font-size: 11.5px;
  color: #8b8a7e;
  line-height: 1.6;
}

/* 各题得分率：卡片固定高度，内部滚动；筛选 / Top3 / 热力条 */
.chart-card--questions {
  padding: 14px 12px 10px 16px;
}

.q-head {
  flex: none;
  margin-bottom: 8px;
}

.q-toolbar {
  flex: none;
  display: flex;
  flex-direction: column;
  gap: 5px;
  margin-bottom: 8px;
  min-width: 0;
}

.q-filter-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
}

.q-filters {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 5px;
}

.q-filter {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  height: 24px;
  padding: 0 9px;
  border: 1px solid #d8cfbc;
  border-radius: 999px;
  background: #fbf8f0;
  color: #565b50;
  font-family: inherit;
  font-size: 11.5px;
  line-height: 1;
  cursor: pointer;
  transition: background-color 0.18s ease, border-color 0.18s ease, color 0.18s ease;
}

.q-filter:hover:not(:disabled) {
  border-color: #b9a988;
  color: #2f4a3f;
}

.q-filter.active {
  border-color: #2f4a3f;
  background: #2f4a3f;
  color: #fbf8f0;
}

.q-filter:disabled {
  opacity: 0.42;
  cursor: not-allowed;
}

.q-filter:focus-visible {
  outline: 2px solid #2f4a3f;
  outline-offset: 1px;
}

.q-filter-count {
  font-size: 10.5px;
  opacity: 0.78;
}

.q-top3 {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 6px;
  min-height: 22px;
}

.top3-label {
  font-family: var(--kx-serif);
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.08em;
  color: #7a3038;
}

.top3-chip {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  height: 22px;
  padding: 0 8px;
  border: 1px solid #e0d4bd;
  border-radius: 4px;
  background: #f6f0e2;
  color: #43483f;
  font-family: inherit;
  font-size: 11px;
  line-height: 1;
  cursor: pointer;
  transition: border-color 0.18s ease, transform 0.18s ease;
}

.top3-chip b {
  font-weight: 600;
}

.top3-chip.low {
  border-color: #e0bfb8;
  background: #f9ece8;
  color: #8f3b3b;
}

.top3-chip.mid {
  border-color: #e0cda8;
  background: #f8f0df;
  color: #7a5a2e;
}

.top3-chip.high {
  border-color: #bfd3c2;
  background: #eef5ec;
  color: #2f5a46;
}

.top3-chip:hover {
  border-color: #a98854;
  transform: translateY(-1px);
}

.top3-chip:focus-visible {
  outline: 2px solid #2f4a3f;
  outline-offset: 1px;
}

.q-heat {
  display: flex;
  align-items: center;
  gap: 7px;
  min-height: 24px;
  min-width: 0;
}

.heat-label {
  flex: none;
  font-family: var(--kx-serif);
  font-size: 11px;
  letter-spacing: 0.08em;
  color: #8b8a7e;
}

.heat-strip {
  flex: 1;
  min-width: 0;
  display: flex;
  align-items: center;
  gap: 3px;
  padding: 2px 1px 4px;
  overflow-x: auto;
  scrollbar-width: thin;
  scrollbar-color: #cbbfa8 transparent;
}

.heat-strip::-webkit-scrollbar {
  height: 4px;
}

.heat-strip::-webkit-scrollbar-thumb {
  background: #cbbfa8;
  border-radius: 999px;
}

.heat-cell {
  flex: none;
  width: 22px;
  height: 20px;
  padding: 0;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  border: 1px solid transparent;
  border-radius: 4px;
  font-family: inherit;
  font-size: 10.5px;
  font-weight: 600;
  line-height: 1;
  cursor: pointer;
  transition: transform 0.15s ease, box-shadow 0.15s ease;
}

.heat-cell.high {
  background: #e4eee3;
  border-color: #c5d8c7;
  color: #2f5a46;
}

.heat-cell.mid {
  background: #f6edd8;
  border-color: #e3d1ab;
  color: #7a5a2e;
}

.heat-cell.low {
  background: #f7e3df;
  border-color: #e3bfb8;
  color: #8f3b3b;
}

.heat-cell:hover,
.heat-cell.current {
  transform: translateY(-1px);
  box-shadow: 0 0 0 2px rgba(47, 74, 63, 0.24);
}

.heat-cell:focus-visible {
  outline: 2px solid #2f4a3f;
  outline-offset: 1px;
}

.qbars {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.qbars--scroll {
  position: relative;
  flex: 1;
  min-height: 0;
  gap: 3px;
  overflow-y: auto;
  padding-right: 8px;
  scrollbar-width: thin;
  scrollbar-color: #cbbfa8 transparent;
}

.qbars--scroll::-webkit-scrollbar {
  width: 6px;
}

.qbars--scroll::-webkit-scrollbar-thumb {
  background: #cbbfa8;
  border-radius: 999px;
}

.qbar {
  padding: 5px 6px;
  border-radius: 6px;
  transition: background-color 0.3s ease, box-shadow 0.3s ease;
}

.qbar.is-flash {
  background: #f3ecdb;
  box-shadow: inset 0 0 0 1px #d8c39a;
}

.qbars-empty {
  padding: 26px 8px;
  text-align: center;
  font-size: 12.5px;
  color: #8b8a7e;
}

.qbar-top {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 4px;
}

.qbar-no {
  flex: none;
  width: 20px;
  height: 20px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  border-radius: 50%;
  font-size: 11px;
  background: #eee6d4;
  color: #565b50;
  border: 1px solid #ddd0b6;
}

.qbar-title {
  flex: 1;
  min-width: 0;
  font-size: 12.5px;
  color: #3b4139;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.qbar-rate {
  flex: none;
  font-family: var(--kx-serif);
  font-size: 13px;
  font-weight: 700;
  color: #2f4a3f;
}

.qbar-rate.weak {
  color: #9a4b45;
}

.qbar-track {
  height: 9px;
  border-radius: 999px;
  background: #eee7d8;
  overflow: hidden;
}

.qbar-fill {
  height: 100%;
  border-radius: 999px;
  background: #4f7a5a;
  transition: width 0.35s ease;
}

.qbar-fill.mid {
  background: #b9924f;
}

.qbar-fill.weak {
  background: #a9564e;
}

.qbar-meta {
  margin-top: 3px;
  font-size: 11px;
  color: #8b8a7e;
}

/* AI 初评面板：得分点命中 */
.ai-warn {
  margin: 6px 0;
  padding: 6px 9px;
  border-radius: 6px;
  background: #fbeeea;
  border: 1px solid #e6c3bb;
  color: #8f3b3b;
  font-size: 12.5px;
  line-height: 1.6;
}

.kp-list {
  margin: 8px 0 6px;
  padding: 8px 9px;
  border-radius: 8px;
  background: #fffdf7;
  border: 1px solid #e4d8bd;
}

.kp-caption {
  font-size: 11.5px;
  color: #8b8a7e;
  margin-bottom: 6px;
  font-family: var(--kx-serif);
  letter-spacing: 0.04em;
}

.kp-item {
  display: flex;
  align-items: flex-start;
  gap: 8px;
  padding: 5px 0;
  border-top: 1px dashed #e9dfca;
}

.kp-item:first-of-type {
  border-top: none;
}

.kp-badge {
  flex: none;
  margin-top: 1px;
  padding: 1px 6px;
  border-radius: 4px;
  font-size: 11px;
  font-weight: 600;
  color: #4f7a5a;
  background: #e6f0e6;
  border: 1px solid #bcd3bf;
}

.kp-item.partial .kp-badge {
  color: #8a5a1f;
  background: #f7ecd7;
  border-color: #dfc59a;
}

.kp-item.miss .kp-badge {
  color: #8f3b3b;
  background: #f8e6e3;
  border-color: #e2bdb6;
}

.kp-body {
  min-width: 0;
  flex: 1;
}

.kp-point {
  font-size: 12.5px;
  color: #3b4139;
  line-height: 1.55;
}

.kp-weight {
  margin-left: 6px;
  font-size: 11.5px;
  color: #8b8a7e;
  white-space: nowrap;
}

.kp-evidence {
  margin-top: 2px;
  font-size: 12px;
  color: #565b50;
  line-height: 1.55;
  word-break: break-word;
}

@media (max-width: 1080px) {
  .ana-charts {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 980px) {
  .grade-cols {
    grid-template-columns: minmax(0, 1fr);
  }
}

@media (prefers-reduced-motion: reduce) {
  .section-tab,
  .dist-bar,
  .qbar-fill,
  .q-filter,
  .top3-chip,
  .heat-cell,
  .qbar {
    transition: none;
  }
}
</style>