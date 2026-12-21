<template>
  <div class="page-card qa-shell" v-loading="courseLoading">
    <!-- 左侧：课程 / 新对话 / 会话历史 -->
    <aside class="qa-rail">
      <div class="rail-brand">
        <CatArt variant="seal" :size="34" />
        <div>
          <strong>问小喵</strong>
          <span>先翻课件，再回答</span>
        </div>
      </div>

      <div v-if="userStore.isStudent" class="mode-switch" role="tablist" aria-label="问小喵模式">
        <button
          type="button"
          role="tab"
          class="mode-tab"
          :class="{ active: mode === 'qa' }"
          :aria-selected="mode === 'qa'"
          :disabled="sending || studySending"
          @click="switchMode('qa')"
        >
          问课件
        </button>
        <button
          type="button"
          role="tab"
          class="mode-tab"
          :class="{ active: mode === 'study' }"
          :aria-selected="mode === 'study'"
          :disabled="sending || studySending"
          @click="switchMode('study')"
        >
          我的学情
        </button>
      </div>

      <div class="rail-section">
        <p class="rail-label">{{ mode === 'study' ? '诊断的课程' : '提问的课程' }}</p>
        <el-select
          v-model="selectedCourseId"
          class="course-select"
          placeholder="选择一门课程"
          :disabled="!courses.length || sending || studySending"
          @change="onCourseChange"
        >
          <el-option
            v-for="c in courses"
            :key="c.id"
            :value="Number(c.id)"
            :label="c.courseName"
          />
        </el-select>

        <div v-if="selectedCourse" class="rail-course-meta">
          <span>{{ selectedCourse.teacher || '本课程' }} · {{ selectedCourse.courseName }}</span>
          <router-link :to="`/courses/${selectedCourse.id}`" class="rail-link">
            <el-icon><Document /></el-icon>
            查看课程与课件
          </router-link>
        </div>

        <!-- 问课件：案头参考卡（窄栏只留摘要，勾选放进浮层） -->
        <div v-if="mode === 'qa' && selectedCourse && readyMaterials.length" class="rail-scope">
          <el-popover
            v-model:visible="docPopoverOpen"
            placement="right-start"
            :width="344"
            trigger="click"
            popper-class="kxm-scope-popper"
            :disabled="sending || studySending"
          >
            <template #reference>
              <button
                type="button"
                class="scope-card"
                :disabled="sending || studySending"
                :aria-expanded="docPopoverOpen"
                aria-haspopup="dialog"
              >
                <span class="scope-card-kicker">案头参考</span>
                <span class="scope-card-main">
                  {{ scopeAllSelected ? `全部 ${readyMaterials.length} 份课件` : `已选 ${effectiveDocIds.length}/${readyMaterials.length} 份课件` }}
                </span>
                <span class="scope-card-sub">
                  {{ scopeAllSelected ? '点击查看或收窄参考范围' : '只读已勾选的课件' }}
                </span>
                <span class="scope-card-cta">
                  调整
                  <el-icon><ArrowDown /></el-icon>
                </span>
              </button>
            </template>
            <div class="scope-panel">
              <div class="scope-panel-head">
                <div>
                  <strong>参考课件</strong>
                  <p>小喵只读勾选的已解析课件，至少保留 1 份。</p>
                </div>
              </div>
              <div class="scope-list" role="group" aria-label="参考课件">
                <button
                  v-for="m in readyMaterials"
                  :key="m.docId"
                  type="button"
                  class="scope-row"
                  :class="{ checked: selectedDocIds.includes(m.docId) }"
                  role="checkbox"
                  :aria-checked="selectedDocIds.includes(m.docId)"
                  @click="toggleDoc(m.docId)"
                >
                  <span class="scope-mark" aria-hidden="true">
                    <el-icon v-if="selectedDocIds.includes(m.docId)"><Check /></el-icon>
                  </span>
                  <span class="scope-row-body">
                    <span class="scope-row-name">{{ m.fileName }}</span>
                    <span class="scope-row-meta">
                      {{ (m.ext || '').toUpperCase() }} · {{ m.chunkCount || 0 }} 片 · 已解析
                    </span>
                  </span>
                </button>
              </div>
              <div class="scope-panel-foot">
                <span>已选 {{ selectedDocIds.length }}/{{ readyMaterials.length }} 份</span>
                <div class="scope-panel-actions">
                  <el-button size="small" text :disabled="scopeAllSelected" @click="selectAllDocs">
                    全选
                  </el-button>
                  <el-button size="small" type="primary" @click="docPopoverOpen = false">
                    完成
                  </el-button>
                </div>
              </div>
            </div>
          </el-popover>
        </div>

        <!-- 我的学情：参考试卷（只列本人已发布考试，支持多次切换） -->
        <div v-if="mode === 'study' && selectedCourse && diagnosisExams.length" class="rail-scope">
          <el-popover
            v-model:visible="examPopoverOpen"
            placement="right-start"
            :width="344"
            trigger="click"
            popper-class="kxm-scope-popper"
            :disabled="diagnosisLoading || studySending || diagnosisExams.length <= 1"
          >
            <template #reference>
              <button
                type="button"
                class="scope-card"
                :class="{ 'scope-card-static': diagnosisExams.length <= 1 }"
                :disabled="studySending"
                :aria-expanded="examPopoverOpen"
                aria-haspopup="dialog"
              >
                <span class="scope-card-kicker">参考试卷</span>
                <span class="scope-card-main">
                  {{ selectedExam?.examName || diagnosis?.examName || '正在读取试卷…' }}
                </span>
                <span v-if="selectedExam || diagnosis?.hasData" class="scope-card-sub">
                  我的答卷 {{ (selectedExam || diagnosis)?.score ?? 0 }}/{{ (selectedExam || diagnosis)?.totalScore ?? '—' }} 分
                  · {{ formatDateTime((selectedExam || diagnosis)?.submittedAt || '').slice(5) }}
                </span>
                <span class="scope-card-cta">
                  {{ diagnosisExams.length > 1 ? '切换' : '已选' }}
                  <el-icon v-if="diagnosisExams.length > 1"><ArrowDown /></el-icon>
                </span>
              </button>
            </template>
            <div class="scope-panel">
              <div class="scope-panel-head">
                <div>
                  <strong>选择要诊断的试卷</strong>
                  <p>只列出成绩已发布、且有我本人答题记录的考试。</p>
                </div>
              </div>
              <div class="scope-list" role="radiogroup" aria-label="参考试卷">
                <button
                  v-for="e in diagnosisExams"
                  :key="e.recordId"
                  type="button"
                  class="scope-row scope-exam-row"
                  :class="{ checked: e.recordId === selectedRecordId }"
                  role="radio"
                  :aria-checked="e.recordId === selectedRecordId"
                  @click="chooseExam(e.recordId)"
                >
                  <span class="scope-mark scope-radio" aria-hidden="true"><span /></span>
                  <span class="scope-row-body">
                    <span class="scope-row-name">{{ e.examName || '已发布考试' }}</span>
                    <span class="scope-row-meta">
                      {{ e.score ?? 0 }}/{{ e.totalScore ?? '—' }} 分 · {{ formatDateTime(e.submittedAt || '') }}
                    </span>
                  </span>
                </button>
              </div>
              <div class="scope-panel-foot">
                <span>共 {{ diagnosisExams.length }} 次已发布考试</span>
                <el-button size="small" type="primary" @click="examPopoverOpen = false">
                  完成
                </el-button>
              </div>
            </div>
          </el-popover>
        </div>

        <p class="rail-note">
          {{
            mode === 'study'
              ? '学习诊断只读你本人、所选的那一次已发布考试和答题记录；成绩事实由系统计算，小喵只做解释。'
              : '回答只依据本课程已解析的课件，并逐条标注出处；课件里没有的内容会直接说明。'
          }}
        </p>
      </div>

      <div v-if="mode === 'qa'" class="rail-actions">
        <el-button
          class="new-btn"
          :icon="Plus"
          :disabled="sending || !selectedCourseId"
          @click="newSession"
        >
          新对话
        </el-button>
      </div>

      <div v-if="mode === 'qa'" class="rail-history">
        <p class="rail-label">最近会话</p>
        <div v-if="!courseSessions.length" class="history-empty">还没有会话，在右边问第一个问题吧。</div>
        <div v-else class="history-list">
          <div
            v-for="s in courseSessions"
            :key="s.id"
            class="history-item"
            :class="{ active: s.id === activeSessionId }"
          >
            <button type="button" class="history-open" @click="openSession(s)">
              <span class="history-title">{{ s.title }}</span>
              <span class="history-time">{{ shortTime(s.updatedAt) }} · {{ questionCount(s) }} 问</span>
            </button>
            <button
              type="button"
              class="history-del"
              aria-label="删除会话"
              title="删除会话"
              @click="removeSession(s)"
            >
              <el-icon><Delete /></el-icon>
            </button>
          </div>
        </div>
      </div>

      <div v-else class="rail-study-note">
        <p class="rail-label">学情报告</p>
        <p class="rail-note">报告每次打开都会读取你最新的已发布成绩，不保存在浏览器历史里。</p>
        <router-link to="/records" class="rail-link">
          <el-icon><Document /></el-icon>
          查看我的全部成绩
        </router-link>
      </div>
    </aside>

    <!-- 右侧：对话区 -->
    <section class="qa-main">
      <header class="qa-head">
        <div class="qa-head-left">
          <CatArt variant="teacher" :size="54" class="qa-head-cat" />
          <div>
            <h2 class="page-title">问小喵</h2>
            <p class="qa-sub">
              {{ selectedCourse ? (mode === 'study' ? studyHeaderSub : headerSub) : '选一门课，开始提问' }}
            </p>
          </div>
        </div>
        <span v-if="selectedCourse" class="qa-status" :class="{ study: mode === 'study' }">
          <span class="qa-dot" aria-hidden="true" />
          {{ mode === 'study' ? '只读我的成绩' : '只答课程课件' }}
        </span>
      </header>

      <div ref="messagesRef" class="qa-messages" role="log" aria-label="问小喵对话记录">
        <!-- 还没有加入任何课程 / 直接打开未加入的课程：友好引导，不报红 -->
        <div v-if="!courseLoading && (!courses.length || (blockedCourseId && !selectedCourseId))" class="qa-empty">
          <CatArt variant="study" :size="170" />
          <h3>{{ blockedCourseId ? '你还没有加入这门课' : '还没有加入任何课程' }}</h3>
          <p v-if="blockedCourseId">
            问小喵只对已加入的课程开放。可以先去课程广场或「我的课表」加入课程，加入后这里会自动出现。
          </p>
          <p v-else>登录后加入课程，老师上传并解析好课件，就可以在这里问小喵了。</p>
          <div class="qa-empty-actions">
            <el-button type="primary" @click="router.push('/courses')">去课程广场</el-button>
            <el-button plain @click="router.push('/timetable')">去我的课表</el-button>
          </div>
        </div>

        <!-- 我的学情：紧凑速览 + 错题入口 + 追问对话（仅学生） -->
        <div v-else-if="mode === 'study'" class="study-wrap">
          <div v-if="diagnosisLoading" class="study-state study-loading">
            <CatArt variant="teacher" :size="112" />
            <h3>正在读取你的成绩…</h3>
            <p>小喵正在核对你已发布的考试与答题记录，只读取成绩事实，不会先调用大模型。</p>
          </div>

          <div v-else-if="diagnosisError" class="study-state">
            <CatArt variant="study" :size="112" />
            <h3>暂时没能读取学情</h3>
            <p>{{ diagnosisError }}</p>
            <el-button :icon="Refresh" @click="loadDiagnosis()">重新读取</el-button>
          </div>

          <div v-else-if="!diagnosis" class="study-state">
            <CatArt variant="study" :size="112" />
            <h3>还没有可分析的成绩</h3>
            <p>点下面按钮，小喵会重新读取你在这门课的成绩。</p>
            <el-button type="primary" plain :icon="Refresh" @click="loadDiagnosis()">读取学情</el-button>
          </div>

          <div v-else-if="!diagnosis.hasData" class="study-state">
            <CatArt variant="study" :size="132" />
            <h3>还没有可分析的成绩</h3>
            <p>{{ diagnosis.message || '这门课还没有已发布的考试成绩，先完成一次考试并等老师发布成绩。' }}</p>
            <div class="study-state-actions">
              <el-button type="primary" plain @click="router.push('/records')">去我的成绩</el-button>
              <el-button plain @click="router.push('/papers')">去试卷与考试</el-button>
            </div>
          </div>

          <div v-else class="study-panel">
            <!-- 紧凑速览条：第一屏只占一小块 -->
            <section class="study-summary">
              <div class="study-summary-main">
                <span class="diag-eyebrow">参考试卷</span>
                <h3>{{ diagnosis.examName || '已发布考试' }}</h3>
                <div class="study-summary-line">
                  <span class="study-score">
                    {{ diagnosis.score ?? 0 }}<small>/ {{ diagnosis.totalScore ?? '—' }} 分</small>
                  </span>
                  <span class="study-kpi">答对 {{ diagnosis.correctNumber ?? '—' }} 题</span>
                  <span class="study-kpi">失分 {{ diagnosis.inCorrectNumber ?? '—' }} 道</span>
                  <span v-if="diagnosis.submittedAt" class="study-date">{{ formatDateTime(diagnosis.submittedAt) }}</span>
                </div>
              </div>
              <div class="study-summary-actions">
                <el-button
                  size="small"
                  plain
                  :icon="Refresh"
                  :disabled="studySending"
                  @click="askStudyOverall"
                >
                  整体分析
                </el-button>
                <button
                  type="button"
                  class="report-toggle"
                  :aria-expanded="studyExpanded"
                  @click="studyExpanded = !studyExpanded"
                >
                  {{ studyExpanded ? '收起完整诊断' : '展开完整诊断' }}
                  <span class="caret" :class="{ open: studyExpanded }">
                    <el-icon><ArrowDown /></el-icon>
                  </span>
                </button>
              </div>
            </section>

            <!-- 薄弱题 Top3：紧凑错题条，点一下直接问为什么错 -->
            <section class="study-weak-strip">
              <template v-if="diagnosis.weakTop3?.length">
                <p class="weak-strip-label">
                  薄弱题 Top{{ diagnosis.weakTop3.length }}
                  <span>得分率低于 60%，点「为什么错」让小喵对照你的答案讲</span>
                </p>
                <div class="weak-rows">
                  <div v-for="w in diagnosis.weakTop3" :key="w.questionNo" class="weak-row">
                    <span class="weak-row-no">{{ String(w.questionNo).padStart(2, '0') }}</span>
                    <div class="weak-row-body">
                      <div class="weak-row-title">
                        <span class="weak-type">{{ w.typeName || '题目' }}</span>
                        <span class="weak-row-name">{{ w.subjectName || `第 ${w.questionNo} 题` }}</span>
                      </div>
                      <div class="weak-meta">
                        <span>得分 {{ w.score ?? 0 }}/{{ w.fullScore ?? '—' }} 分</span>
                        <span class="weak-rate">得分率 {{ w.scoreRate ?? 0 }}%</span>
                        <span>失 {{ w.lostScore ?? 0 }} 分</span>
                      </div>
                    </div>
                    <button
                      type="button"
                      class="weak-ask-btn"
                      :disabled="studySending"
                      @click="askWeak(w)"
                    >
                      为什么错
                    </button>
                  </div>
                </div>
              </template>
              <div v-else class="diag-weak-empty">
                这次考试没有得分率低于 60% 的薄弱题，整体掌握不错。可以点「整体分析」，或切回「问课件」继续巩固细节。
              </div>
            </section>

            <!-- 完整诊断：默认折叠，需要时再展开 -->
            <section v-if="studyExpanded" class="study-full">
              <div class="diag-kpis">
                <span class="diag-kpi">得分率 <strong>{{ diagnosis.scoreRate ?? 0 }}%</strong></span>
                <span class="diag-kpi">答对 <strong>{{ diagnosis.correctNumber ?? '—' }}</strong> 题</span>
                <span class="diag-kpi">失分题 <strong>{{ diagnosis.inCorrectNumber ?? '—' }}</strong> 道</span>
              </div>
              <p class="diag-disclaimer">
                分数、得分率与薄弱题由系统按你的答卷计算，小喵只负责解释和给建议。薄弱题口径：得分率低于 60%，按失分从高到低取前 3 题。
              </p>
              <div v-if="diagnosis.weakTop3?.length" class="full-weak-list">
                <div v-for="w in diagnosis.weakTop3" :key="w.questionNo" class="full-weak-item">
                  <div class="full-weak-head">
                    <span class="weak-type">{{ w.typeName || '题目' }}</span>
                    <strong>第 {{ w.questionNo }} 题</strong>
                    <span class="weak-rate">得分率 {{ w.scoreRate ?? 0 }}%</span>
                  </div>
                  <p class="full-weak-subject">{{ w.subjectName || `第 ${w.questionNo} 题` }}</p>
                  <div class="full-weak-answers">
                    <p><span>你的答案</span>{{ w.studentAnswer || '未作答' }}</p>
                    <p><span>正确答案</span>{{ w.rightAnswer || '—' }}</p>
                    <p v-if="w.teacherComment"><span>老师评语</span>{{ w.teacherComment }}</p>
                  </div>
                  <div class="weak-actions">
                    <router-link
                      :to="{ path: '/records', query: { recordId: diagnosis.recordId } }"
                      class="weak-link"
                    >
                      查看这道题
                    </router-link>
                    <router-link :to="`/courses/${selectedCourseId}`" class="weak-link">
                      查看课件
                    </router-link>
                  </div>
                </div>
              </div>
              <div class="diag-footer">
                <span>报告只基于你本人这门课已发布的考试和答题记录，不会展示其他同学的数据。</span>
                <div class="diag-footer-actions">
                  <el-button size="small" plain @click="router.push('/records')">去我的成绩</el-button>
                  <el-button size="small" type="primary" plain @click="switchMode('qa')">切回问课件</el-button>
                </div>
              </div>
            </section>

            <!-- 追问对话区：AI 分析放在对话里，不再一打开就铺满整页 -->
            <section class="study-chat" aria-label="问小喵错题追问">
              <div v-if="!studyMessages.length && !studySending" class="study-chat-hint">
                <CatArt variant="teacher" :size="76" />
                <p>点上面的「为什么错」或「整体分析」，也可以直接问：这道题为什么错？</p>
              </div>
              <div v-else class="msg-list study-msg-list">
                <template v-for="msg in studyMessages" :key="msg.id">
                  <div v-if="msg.role === 'user'" class="msg msg-user">
                    <div class="user-bubble">{{ msg.content }}</div>
                  </div>
                  <div v-else class="msg msg-ai">
                    <CatArt variant="seal" :size="32" class="ai-avatar" />
                    <div class="ai-body">
                      <div class="ai-name">问小喵</div>
                      <div v-if="msg.pending" class="ai-bubble ai-thinking">
                        <span class="thinking-dots" aria-hidden="true"><i /><i /><i /></span>
                        <span>{{ studyPendingText }}</span>
                      </div>
                      <div v-else-if="msg.error" class="ai-bubble ai-error">
                        <p>{{ msg.content }}</p>
                        <el-button size="small" :icon="Refresh" @click="retryStudy(msg)">再试一次</el-button>
                      </div>
                      <div v-else class="ai-bubble">
                        <p class="ai-answer">
                          <template v-for="(part, i) in answerParts(msg.content)" :key="i">
                            <button
                              v-if="part.cite && hasCite(msg, part.cite)"
                              type="button"
                              class="cite-mark"
                              :class="{ active: Number(msg.activeCite) === part.cite }"
                              :title="`查看出处 [${part.cite}]`"
                              :aria-label="`查看出处 ${part.cite}`"
                              @click="openCitation(msg, part.cite)"
                            >
                              {{ part.text }}
                            </button>
                            <template v-else>{{ part.text }}</template>
                          </template>
                        </p>
                        <p v-if="msg.degraded" class="degraded-note">{{ degradedNote(msg) }}</p>
                        <div class="answer-foot">
                          <span class="answer-meta">
                            {{ msg.citations?.length ? `依据 ${msg.citations.length} 处课件片段` : '依据成绩事实' }}
                          </span>
                          <button
                            v-if="msg.citations?.length"
                            type="button"
                            class="source-toggle"
                            :aria-expanded="!!msg.sourcesOpen"
                            @click="toggleSources(msg)"
                          >
                            {{ msg.sourcesOpen ? '收起出处' : `查看出处（${msg.citations.length}）` }}
                            <span class="caret" :class="{ open: msg.sourcesOpen }">
                              <el-icon><ArrowDown /></el-icon>
                            </span>
                          </button>
                        </div>
                        <div v-if="msg.sourcesOpen && msg.citations?.length" class="source-list">
                          <div
                            v-for="c in msg.citations"
                            :id="`cite-${msg.id}-${c.index}`"
                            :key="c.index"
                            class="source-item"
                            :class="{ active: Number(msg.activeCite) === Number(c.index) }"
                          >
                            <div class="source-head">
                              <span class="source-no">[{{ c.index }}]</span>
                              <span class="source-title">{{ c.title || '课程课件' }}</span>
                              <span class="source-meta">{{ citationMeta(c) }}</span>
                            </div>
                            <p class="source-text">{{ c.text }}</p>
                          </div>
                        </div>
                      </div>
                    </div>
                  </div>
                </template>
              </div>
            </section>
          </div>
        </div>

        <!-- 空会话欢迎态 -->
        <div v-else-if="!messages.length && !sending" class="qa-welcome">
          <CatArt variant="teacher" :size="150" />
          <h3>{{ greetingTitle }}</h3>
          <p class="qa-welcome-lead">{{ welcomeLead }}</p>
          <p>
            我会只读本课程已解析的课件，并标出引用的片段。课件里没有写到的，我会直接说「课件中未涉及」，不会硬答。
          </p>
          <p v-if="scopeText" class="qa-scope" :class="`tone-${scopeTone}`">
            {{ scopeText }}
          </p>
          <p v-if="aiSuggestions.length" class="qa-suggest-note">根据当前参考课件内容生成</p>
          <p v-else-if="suggestionsLoading" class="qa-suggest-note">问小喵正在根据当前参考课件想几个推荐问题…</p>
          <div v-if="!suggestionsLoading || aiSuggestions.length" class="qa-suggest">
            <button
              v-for="q in suggestions"
              :key="q"
              type="button"
              class="suggest-chip"
              :disabled="!selectedCourseId || sending"
              @click="send(q)"
            >
              {{ q }}
            </button>
          </div>
        </div>

        <!-- 消息列表 -->
        <div v-else class="msg-list">
          <template v-for="msg in messages" :key="msg.id">
            <div v-if="msg.role === 'user'" class="msg msg-user">
              <div class="user-bubble">{{ msg.content }}</div>
            </div>

            <div v-else class="msg msg-ai">
              <CatArt variant="seal" :size="32" class="ai-avatar" />
              <div class="ai-body">
                <div class="ai-name">问小喵</div>

                <!-- 正在检索 / 生成 -->
                <div v-if="msg.pending && !msg.content" class="ai-bubble ai-thinking">
                  <span class="thinking-dots" aria-hidden="true"><i /><i /><i /></span>
                  <span>{{ loadingText }}</span>
                  <span class="thinking-time">{{ loadingSec }}s</span>
                </div>

                <!-- 流式输出中 -->
                <div v-else-if="msg.pending && msg.content" class="ai-bubble ai-streaming" aria-live="polite">
                  <p class="ai-answer">
                    {{ msg.content }}<span class="stream-caret" aria-hidden="true" />
                  </p>
                  <div class="stream-foot">
                    <span>正在逐句生成，可随时停止</span>
                    <el-button link size="small" @click="stopGeneration">停止生成</el-button>
                  </div>
                </div>

                <!-- 请求失败 -->
                <div v-else-if="msg.error" class="ai-bubble ai-error">
                  <p>{{ msg.content }}</p>
                  <el-button size="small" :icon="Refresh" @click="retry(msg)">重新提问</el-button>
                </div>

                <!-- 低分拒答 -->
                <div v-else-if="msg.refused" class="ai-bubble ai-refusal">
                  <div class="refusal-head">
                    <el-icon><InfoFilled /></el-icon>
                    <strong>课件中未涉及</strong>
                  </div>
                  <p>{{ msg.content }}</p>
                  <router-link
                    v-if="selectedCourse"
                    :to="`/courses/${selectedCourse.id}`"
                    class="refusal-link"
                  >
                    去课程详情看看已上传的课件 →
                  </router-link>
                </div>

                <!-- 正常回答 -->
                <div v-else class="ai-bubble">
                  <p v-if="!(msg.stopped && msg.content === '已停止生成。')" class="ai-answer">
                    <template v-for="(part, i) in answerParts(msg.content)" :key="i">
                      <button
                        v-if="part.cite && hasCite(msg, part.cite)"
                        type="button"
                        class="cite-mark"
                        :class="{ active: Number(msg.activeCite) === part.cite }"
                        :title="`查看出处 [${part.cite}]`"
                        :aria-label="`查看出处 ${part.cite}`"
                        @click="openCitation(msg, part.cite)"
                      >
                        {{ part.text }}
                      </button>
                      <template v-else>{{ part.text }}</template>
                    </template>
                  </p>

                  <p v-if="msg.stopped" class="stopped-note">
                    {{ msg.content === '已停止生成。' ? '已停止生成。' : '已停止生成，以上为部分回答。' }}
                    <button type="button" class="stopped-retry" @click="retry(msg)">重新回答</button>
                  </p>

                  <p v-if="msg.degraded" class="degraded-note">
                    {{ degradedNote(msg) }}
                  </p>

                  <div class="answer-foot">
                    <span class="answer-meta">
                      {{ msg.citations?.length ? `依据 ${msg.citations.length} 处课件片段` : '依据本课程课件' }}
                    </span>
                    <button
                      v-if="msg.citations?.length"
                      type="button"
                      class="source-toggle"
                      :aria-expanded="!!msg.sourcesOpen"
                      @click="toggleSources(msg)"
                    >
                      {{ msg.sourcesOpen ? '收起出处' : `查看出处（${msg.citations.length}）` }}
                      <span class="caret" :class="{ open: msg.sourcesOpen }">
                        <el-icon><ArrowDown /></el-icon>
                      </span>
                    </button>
                  </div>

                  <div v-if="msg.sourcesOpen && msg.citations?.length" class="source-list">
                    <div
                      v-for="c in msg.citations"
                      :id="`cite-${msg.id}-${c.index}`"
                      :key="c.index"
                      class="source-item"
                      :class="{ active: Number(msg.activeCite) === Number(c.index) }"
                    >
                      <div class="source-head">
                        <span class="source-no">[{{ c.index }}]</span>
                        <span class="source-title">{{ c.title || '课程课件' }}</span>
                        <span class="source-meta">{{ citationMeta(c) }}</span>
                      </div>
                      <p class="source-text">{{ c.text }}</p>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </template>
        </div>
      </div>

      <footer v-if="mode === 'qa'" class="qa-composer">
        <div class="composer-box" :class="{ disabled: !selectedCourseId }">
          <el-input
            ref="inputRef"
            v-model="input"
            type="textarea"
            resize="none"
            :autosize="{ minRows: 1, maxRows: 4 }"
            maxlength="500"
            :disabled="!selectedCourseId || sending"
            :placeholder="composerPlaceholder"
            @keydown="onKeydown"
          />
          <el-button
            v-if="sending"
            class="stop-btn"
            :icon="CircleClose"
            @click="stopGeneration"
          >
            停止
          </el-button>
          <el-button
            v-else
            type="primary"
            class="send-btn"
            :icon="Promotion"
            :disabled="!canSend"
            @click="send()"
          >
            发送
          </el-button>
        </div>
        <p class="composer-hint">一次最多 500 字 · Enter 发送 · Shift + Enter 换行 · AI 回答请对照出处核验</p>
      </footer>

      <!-- 学情追问输入区：紧跟在紧凑报告下方 -->
      <footer v-else class="qa-composer study-composer">
        <div class="composer-box" :class="{ disabled: !canStudySend && !studySending }">
          <el-input
            ref="studyInputRef"
            v-model="studyInput"
            type="textarea"
            resize="none"
            :autosize="{ minRows: 1, maxRows: 4 }"
            maxlength="500"
            :disabled="studyInputDisabled"
            :placeholder="studyPlaceholder"
            @keydown="onStudyKeydown"
          />
          <el-button
            v-if="studySending"
            class="stop-btn"
            loading
          >
            分析中
          </el-button>
          <el-button
            v-else
            type="primary"
            class="send-btn"
            :icon="Promotion"
            :disabled="!canStudySend"
            @click="askStudy()"
          >
            发送
          </el-button>
        </div>
        <p class="composer-hint">针对所选试卷追问 · 可继续问某道题为什么错 · 回答基于成绩事实与课程知识点</p>
      </footer>
    </section>
  </div>
</template>

<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage, ElMessageBox } from 'element-plus'
import {
  ArrowDown,
  Check,
  CircleClose,
  Delete,
  Document,
  InfoFilled,
  Plus,
  Promotion,
  Refresh
} from '@element-plus/icons-vue'
import {
  askCourseQa,
  askCourseQaStream,
  askLearningDiagnosis,
  fetchCourses,
  fetchLearningDiagnosis,
  fetchMaterials,
  fetchQaSuggestion,
  type DiagnosisCourseCitation,
  type DiagnosisExam,
  type DiagnosisWeakQuestion,
  type LearningDiagnosis,
  type MaterialVO,
  type QaCitation,
  type QaHistoryMessage
} from '@/api'
import { useUserStore } from '@/stores/user'
import CatArt from '@/components/CatArt.vue'

interface ChatMessage {
  id: string
  role: 'user' | 'assistant'
  content: string
  createdAt: number
  pending?: boolean
  error?: boolean
  refused?: boolean
  stopped?: boolean
  degraded?: boolean
  fallbackTo?: string
  citations?: QaCitation[]
  retryQuestion?: string
  retryQuestionNo?: number | null
  sourcesOpen?: boolean
  activeCite?: number | null
}

interface QaSession {
  id: string
  courseId: number
  title: string
  createdAt: number
  updatedAt: number
  messages: ChatMessage[]
}

interface StoredPayload {
  lastCourseId?: number | null
  sessions?: QaSession[]
}

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()

const courses = ref<any[]>([])
const courseLoading = ref(true)
const selectedCourseId = ref<number | null>(null)
const blockedCourseId = ref<number | null>(null)
const sessions = ref<QaSession[]>([])
const activeSessionId = ref<string | null>(null)
const input = ref('')
const mode = ref<'qa' | 'study'>('qa')
const diagnosis = ref<LearningDiagnosis | null>(null)
const diagnosisLoading = ref(false)
const diagnosisError = ref('')
const diagnosisExams = ref<DiagnosisExam[]>([])
const selectedRecordId = ref<number | null>(null)
const examPopoverOpen = ref(false)
const docPopoverOpen = ref(false)
const studyInput = ref('')
const studyInputRef = ref<any>(null)
const studySending = ref(false)
const studyMessages = ref<ChatMessage[]>([])
const studyExpanded = ref(false)
const sending = ref(false)
const loadingSec = ref(0)
const phase = ref<'retrieving' | 'generating'>('retrieving')
const scopeLoading = ref(false)
const scopeMaterials = ref<MaterialVO[]>([])
const scopeError = ref<'' | 'forbidden' | 'failed'>('')
const selectedDocIds = ref<string[]>([])
const aiSuggestions = ref<string[]>([])
const suggestionsLoading = ref(false)
const suggestionCache = new Map<string, string[]>()
const messagesRef = ref<HTMLElement | null>(null)
const inputRef = ref<any>(null)

let clockTimer: number | undefined
let hydrated = false
let savedCourseId: number | null = null
let courseTouched = false
let docSelectionAll = true
let abortController: AbortController | null = null
let stopRequested = false
let diagnosisSeq = 0
let suggestionSeq = 0

const selectedCourse = computed(
  () => courses.value.find((c) => Number(c.id) === selectedCourseId.value) || null
)

const selectedExam = computed(
  () => diagnosisExams.value.find((e) => e.recordId === selectedRecordId.value) || null
)

const courseSessions = computed(() =>
  sessions.value
    .filter((s) => s.courseId === selectedCourseId.value)
    .slice()
    .sort((a, b) => b.updatedAt - a.updatedAt)
)

const activeSession = computed(
  () => courseSessions.value.find((s) => s.id === activeSessionId.value) || null
)

const messages = computed(() => activeSession.value?.messages || [])

const canSend = computed(
  () => !!selectedCourseId.value && input.value.trim().length > 0 && !sending.value
)

const staticSuggestions = computed(() => {
  const name = selectedCourse.value?.courseName || ''
  if (name.includes('数据结构')) {
    return ['冒泡排序的时间复杂度是什么？', '归并排序为什么是稳定的？', '快速排序最坏会退化成什么复杂度？']
  }
  if (name.includes('数据库')) {
    return ['数据库事务的 ACID 是什么？', '什么是第三范式？', '隔离级别分别解决什么问题？']
  }
  return ['这门课的核心概念是什么？', '第一章的重点有哪些？', '有哪些常见易错点？']
})

/** 优先展示「根据当前所选参考课件内容生成」的推荐问题；还没生成/生成失败时回退内置推荐 */
const suggestions = computed(() =>
  aiSuggestions.value.length ? aiSuggestions.value : staticSuggestions.value
)

const loadingText = computed(() => {
  if (phase.value === 'generating') {
    return loadingSec.value < 12 ? '正在组织回答，马上逐句显示…' : '正在核对引用出处…'
  }
  if (loadingSec.value < 10) return '正在翻阅本课程课件…'
  if (loadingSec.value < 25) return '讲义有点厚，正在检索相关片段…'
  return '还在认真检索，马上就好…'
})

const readyMaterials = computed(() =>
  scopeMaterials.value.filter((m) => m.status === 'SUCCESS')
)
const pendingMaterials = computed(() =>
  scopeMaterials.value.filter((m) => ['QUEUED', 'PARSING', 'INDEXING'].includes(m.status))
)
const failedMaterials = computed(() =>
  scopeMaterials.value.filter((m) => m.status === 'FAILED')
)
const readyDocIds = computed(() => {
  const ids: string[] = []
  for (const m of readyMaterials.value) {
    if (m.docId && !ids.includes(m.docId)) ids.push(m.docId)
  }
  return ids
})
const scopeAllSelected = computed(
  () => readyDocIds.value.length > 0 && selectedDocIds.value.length >= readyDocIds.value.length
)
/** 实际传给后端的参考课件范围：选中的有效 docId；为空时回退为整门课程全部已解析课件 */
const effectiveDocIds = computed(() => {
  const all = readyDocIds.value
  if (!all.length) return []
  const chosen = selectedDocIds.value.filter((id) => all.includes(id))
  return chosen.length ? chosen : all
})
/** 推荐问题的缓存键：课程 + 当前所选参考课件（换了课件范围就重新生成） */
const suggestionScopeKey = computed(() => {
  const id = selectedCourseId.value
  if (!id || !effectiveDocIds.value.length) return ''
  return `${id}|${effectiveDocIds.value.slice().sort().join(',')}`
})

const greetingTitle = computed(() => {
  const hour = new Date().getHours()
  const part = hour < 12 ? '上午好' : hour < 18 ? '下午好' : '晚上好'
  const raw = (userStore.displayName || '').trim()
  const name = raw && raw !== '未登录' ? raw : ''
  if (!name) return `欢迎回来，${part}`
  if (userStore.isTeacher) return `${name.endsWith('老师') ? name : `${name}老师`}，${part}`
  if (userStore.isStudent) return `${name.endsWith('同学') ? name : `${name}同学`}，${part}`
  return `${name}，${part}`
})

const welcomeLead = computed(() => {
  if (!selectedCourse.value) return '我是问小喵，先选一门课再开始吧。'
  return `我是问小喵。今天想先问《${selectedCourse.value.courseName}》的哪一节？`
})

const headerSub = computed(() => {
  if (!selectedCourse.value) return '选一门课，开始提问'
  const ready = readyMaterials.value.length
  return `正在读《${selectedCourse.value.courseName}》的课件${ready ? ` · ${ready} 份可用` : ''}`
})

const studyHeaderSub = computed(() => {
  if (!selectedCourse.value) return '选一门课，开始诊断'
  const name = selectedCourse.value.courseName
  if (diagnosisLoading.value) return `正在读取《${name}》的考试与答题记录…`
  if (diagnosis.value?.hasData && diagnosis.value.examName) {
    return `正在看《${name}》· ${diagnosis.value.examName}`
  }
  return `学习诊断 · 只读《${name}》已发布的考试与答题记录`
})

const scopeTone = computed(() => {
  if (scopeLoading.value) return 'muted'
  if (scopeError.value || !selectedCourseId.value || !readyMaterials.value.length) return 'warn'
  if (pendingMaterials.value.length || failedMaterials.value.length) return 'warn'
  return 'ok'
})

const scopeText = computed(() => {
  if (!selectedCourseId.value) return ''
  if (scopeLoading.value) return '正在核对本课程的课件…'
  if (scopeError.value === 'forbidden') {
    return userStore.isStudent
      ? '你还没有加入这门课，加入后再来问小喵吧。'
      : '暂时无权查看这门课的课件。'
  }
  if (scopeError.value === 'failed') return '暂时没能读取课件列表，请稍后刷新重试。'
  if (!scopeMaterials.value.length) return '这门课还没有上传课件，先提醒老师上传吧。'
  const ready = readyMaterials.value
  const pending = pendingMaterials.value
  const failed = failedMaterials.value
  if (ready.length) {
    const ids = effectiveDocIds.value
    const chosenCount = ready.filter((m) => m.docId && ids.includes(m.docId)).length
    const allChosen = chosenCount === ready.length
    const prefix = allChosen
      ? `全部 ${ready.length} 份课件`
      : `已选 ${chosenCount}/${ready.length} 份课件`
    const extra = pending.length
      ? `，另有 ${pending.length} 份正在解析`
      : failed.length
        ? `，${failed.length} 份解析失败`
        : ''
    return `当前参考：${prefix}${extra}`
  }
  if (pending.length) return `课件正在解析中（${pending.length} 份），稍等片刻再来问。`
  if (failed.length) return '课件解析失败，请老师重试或重新上传。'
  return '本课程暂无可用课件。'
})

const composerPlaceholder = computed(() => {
  if (!selectedCourse.value) return '先选择一门课程'
  if (sending.value) return '小喵正在翻讲义，稍等片刻…'
  return `关于《${selectedCourse.value.courseName}》的课件，问点什么…`
})

const studyInputDisabled = computed(
  () => !selectedCourseId.value || !diagnosis.value?.hasData || studySending.value
)
const canStudySend = computed(
  () => !studyInputDisabled.value && studyInput.value.trim().length > 0
)
const studyPlaceholder = computed(() => {
  if (!diagnosis.value?.hasData) return '先有已发布成绩，再来追问'
  if (studySending.value) return '小喵正在对照你的答卷和课件…'
  return '问小喵：这道题为什么错？或者继续追问…'
})
const studyPendingText = computed(() =>
  diagnosis.value?.weakTop3?.length === 0
    ? '小喵正在看你的整体成绩…'
    : '小喵正在对照你的答案和课件…'
)

const storageKey = computed(() => `kxm_qa_sessions_v1_u${userStore.userId || 0}`)

function uid() {
  return `m${Date.now().toString(36)}${Math.random().toString(36).slice(2, 8)}`
}

function prefersReducedMotion() {
  return typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches
}

function shortTitle(text: string) {
  const clean = (text || '').replace(/\s+/g, ' ').trim()
  const chars = Array.from(clean)
  return chars.length > 18 ? `${chars.slice(0, 18).join('')}…` : clean || '新会话'
}

function shortTime(ts: number) {
  const d = new Date(ts)
  const now = new Date()
  if (d.toDateString() === now.toDateString()) {
    return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`
  }
  return `${d.getMonth() + 1}-${d.getDate()}`
}

function questionCount(s: QaSession) {
  return s.messages.filter((m) => m.role === 'user').length
}

function answerParts(content: string) {
  const parts: { text: string; cite: number | null }[] = []
  const re = /\[(\d{1,2})\]/g
  let last = 0
  let match: RegExpExecArray | null
  while ((match = re.exec(content || ''))) {
    if (match.index > last) parts.push({ text: content.slice(last, match.index), cite: null })
    parts.push({ text: match[0], cite: Number(match[1]) })
    last = match.index + match[0].length
  }
  if (last < (content || '').length) parts.push({ text: content.slice(last), cite: null })
  return parts.length ? parts : [{ text: content || '', cite: null }]
}

function hasCite(msg: ChatMessage, n: number) {
  return (msg.citations || []).some((c) => Number(c.index) === Number(n))
}

function citationMeta(c: QaCitation) {
  const bits = [`第 ${(Number(c.chunk_index) || 0) + 1} 片`]
  if (typeof c.score === 'number' && Number.isFinite(c.score)) {
    bits.push(`相关度 ${Math.round(c.score * 100)}%`)
  }
  return bits.join(' · ')
}

function formatDateTime(value: string) {
  const s = String(value || '').replace('T', ' ')
  return s.slice(0, 16)
}

function toggleDoc(docId: string) {
  if (!docId) return
  const current = selectedDocIds.value
  if (current.includes(docId)) {
    if (current.length <= 1) {
      ElMessage.warning('至少保留一份参考课件')
      return
    }
    selectedDocIds.value = current.filter((id) => id !== docId)
  } else {
    selectedDocIds.value = [...current, docId]
  }
  docSelectionAll = selectedDocIds.value.length >= readyDocIds.value.length
}

function selectAllDocs() {
  selectedDocIds.value = [...readyDocIds.value]
  docSelectionAll = true
}

/** 按当前所选参考课件内容生成 3 个推荐问题；失败/超时静默回退内置推荐，不影响提问 */
async function loadAiSuggestions(id: number, ids: string[]) {
  const key = `${id}|${ids.slice().sort().join(',')}`
  const cached = suggestionCache.get(key)
  if (cached && cached.length) {
    suggestionSeq += 1
    suggestionsLoading.value = false
    aiSuggestions.value = cached
    return
  }
  const seq = ++suggestionSeq
  aiSuggestions.value = []
  suggestionsLoading.value = true
  try {
    const res = await fetchQaSuggestion(id, ids)
    if (seq !== suggestionSeq || selectedCourseId.value !== id) return
    const list = (res.data?.data?.questions || [])
      .map((q) => String(q || '').trim())
      .filter((q) => q.length >= 6 && q.length <= 45)
      .slice(0, 3)
    if (list.length) {
      suggestionCache.set(key, list)
      aiSuggestions.value = list
    }
  } catch {
    // 生成推荐问题失败不打扰用户：保留内置推荐即可
  } finally {
    if (seq === suggestionSeq) suggestionsLoading.value = false
  }
}

function toStudyHistory(list: ChatMessage[]): QaHistoryMessage[] {
  return list
    .filter((m) => !m.pending && !m.error && m.content.trim() && (m.role === 'user' || m.role === 'assistant'))
    .slice(-8)
    .map((m) => ({ role: m.role, content: m.content.trim() }))
}

function normalizeDiagnosisCitations(raw?: DiagnosisCourseCitation[]): QaCitation[] {
  return (raw || []).map((c) => ({
    index: c.index,
    title: c.title,
    chunk_index: c.chunkIndex,
    score: c.score,
    text: c.text
  }))
}

function applyStudyAnswer(msg: ChatMessage, d: any) {
  msg.pending = false
  msg.error = false
  msg.content = d.answer || '暂时没有分析结果，请换个问法再试。'
  msg.citations = normalizeDiagnosisCitations(d.courseCitations)
  msg.degraded = !!d.degraded
  msg.fallbackTo = d.fallbackTo || undefined
  msg.sourcesOpen = false
  msg.activeCite = null
  msg.createdAt = Date.now()
}

async function runStudyRequest(
  msg: ChatMessage,
  question: string,
  questionNo: number | null | undefined,
  history: QaHistoryMessage[]
) {
  const id = selectedCourseId.value
  if (!id) return
  studySending.value = true
  nextTick(() => scrollToBottom(true))
  try {
    const res = await askLearningDiagnosis({
      courseId: id,
      recordId: selectedRecordId.value,
      ...(questionNo != null ? { questionNo } : {}),
      question,
      history
    })
    if (selectedCourseId.value !== id) return
    applyStudyAnswer(msg, res.data.data)
  } catch (e: any) {
    if (selectedCourseId.value !== id) return
    const detail = e?.response?.data?.msg || e?.message || ''
    msg.pending = false
    msg.error = true
    msg.content = detail ? `没能得到回答：${detail}` : '没能连上小喵，请稍后再试。'
  } finally {
    if (selectedCourseId.value === id) studySending.value = false
    nextTick(() => scrollToBottom(true))
  }
}

async function askStudy(question?: string, questionNo?: number | null) {
  const q = (question ?? studyInput.value).trim()
  if (!q || !selectedCourseId.value || !diagnosis.value?.hasData || studySending.value) return
  if (q.length > 500) {
    ElMessage.warning('一次最多问 500 字，请精简一下问题')
    return
  }
  const history = toStudyHistory(studyMessages.value)
  studyMessages.value.push({ id: uid(), role: 'user', content: q, createdAt: Date.now() })
  const pendingId = uid()
  const pending: ChatMessage = {
    id: pendingId,
    role: 'assistant',
    content: '',
    createdAt: Date.now(),
    pending: true,
    citations: [],
    retryQuestion: q,
    retryQuestionNo: questionNo ?? null
  }
  studyMessages.value.push(pending)
  studyInput.value = ''
  await runStudyRequest(pending, q, questionNo ?? null, history)
}

async function askWeak(w: DiagnosisWeakQuestion) {
  await askStudy(`第 ${w.questionNo} 题我为什么错？`, w.questionNo)
}

async function askStudyOverall() {
  await askStudy('请整体分析我这次已发布考试：先概述整体表现，再指出最需要补的薄弱点，并给出 2-3 条复习建议。')
}

async function retryStudy(msg: ChatMessage) {
  if (studySending.value) return
  const idx = studyMessages.value.findIndex((m) => m.id === msg.id)
  if (idx < 0) return
  const question = msg.retryQuestion || ''
  if (!question) return
  const userIdx = idx > 0 && studyMessages.value[idx - 1]?.role === 'user' ? idx - 1 : idx
  const history = toStudyHistory(studyMessages.value.slice(0, userIdx))
  msg.pending = true
  msg.error = false
  msg.content = ''
  msg.citations = []
  msg.degraded = false
  msg.fallbackTo = undefined
  await runStudyRequest(msg, question, msg.retryQuestionNo, history)
}

function onStudyKeydown(e: KeyboardEvent) {
  if (e.key !== 'Enter' || e.shiftKey) return
  if (e.isComposing || e.keyCode === 229) return
  e.preventDefault()
  askStudy()
}

async function loadDiagnosis(recordId?: number | null) {
  const id = selectedCourseId.value
  const seq = ++diagnosisSeq
  diagnosisError.value = ''
  examPopoverOpen.value = false
  if (!id) {
    diagnosis.value = null
    diagnosisExams.value = []
    selectedRecordId.value = null
    diagnosisLoading.value = false
    studyMessages.value = []
    return
  }
  const wantedRecordId = recordId !== undefined ? recordId : selectedRecordId.value
  diagnosisLoading.value = true
  diagnosis.value = null
  studyMessages.value = []
  studyExpanded.value = false
  studyInput.value = ''
  try {
    // withAi=false：只取成绩事实与薄弱题，打开学情页不先调大模型
    const res = await fetchLearningDiagnosis(id, false, wantedRecordId)
    if (seq !== diagnosisSeq || selectedCourseId.value !== id || mode.value !== 'study') return
    const data = res.data.data
    diagnosis.value = data
    if (Array.isArray(data.availableExams)) diagnosisExams.value = data.availableExams
    selectedRecordId.value = data.recordId ?? wantedRecordId ?? null
  } catch (e: any) {
    if (seq !== diagnosisSeq || selectedCourseId.value !== id) return
    if (e?.response?.status === 403 && userStore.isStudent) {
      // 列表已只展示已加入课程；这里兜底处理刚被移出课程的情况，不显示红色报错
      blockedCourseId.value = id
      selectedCourseId.value = null
      return
    }
    const detail = e?.response?.data?.msg || e?.message || ''
    diagnosisError.value = detail ? `没能读取学情诊断：${detail}` : `没能读取学习诊断，请稍后重试。`
  } finally {
    if (seq === diagnosisSeq) diagnosisLoading.value = false
  }
}

function chooseExam(recordId: number) {
  if (diagnosisLoading.value || studySending.value) return
  examPopoverOpen.value = false
  if (recordId === selectedRecordId.value) return
  selectedRecordId.value = recordId
  loadDiagnosis(recordId)
}

function switchMode(next: 'qa' | 'study') {
  if (sending.value || studySending.value || mode.value === next) return
  mode.value = next
  if (next === 'study') {
    if (!diagnosis.value) loadDiagnosis()
    nextTick(() => scrollToBottom())
  } else {
    diagnosisSeq += 1
    diagnosisLoading.value = false
    focusInput()
  }
}

function scrollToBottom(smooth = false) {
  const el = messagesRef.value
  if (!el) return
  el.scrollTo({
    top: el.scrollHeight,
    behavior: smooth && !prefersReducedMotion() ? 'smooth' : 'auto'
  })
}

function focusInput() {
  nextTick(() => inputRef.value?.focus?.())
}

function startClock() {
  stopClock()
  loadingSec.value = 0
  phase.value = 'retrieving'
  clockTimer = window.setInterval(() => {
    loadingSec.value += 1
  }, 1000)
}

function stopClock() {
  if (clockTimer) {
    window.clearInterval(clockTimer)
    clockTimer = undefined
  }
  loadingSec.value = 0
}

function sanitizeSessions(raw: any): QaSession[] {
  if (!Array.isArray(raw)) return []
  const out: QaSession[] = []
  for (const s of raw) {
    if (!s || typeof s !== 'object') continue
    const courseId = Number(s.courseId)
    if (!Number.isFinite(courseId) || !Array.isArray(s.messages)) continue
    const msgs: ChatMessage[] = s.messages
      .filter((m: any) => m && !m.pending && (m.role === 'user' || m.role === 'assistant'))
      .map((m: any) => ({
        id: String(m.id || uid()),
        role: m.role,
        content: String(m.content || ''),
        createdAt: Number(m.createdAt) || Date.now(),
        error: m.error ? true : undefined,
        refused: m.refused ? true : undefined,
        stopped: m.stopped ? true : undefined,
        degraded: m.degraded ? true : undefined,
        fallbackTo: m.fallbackTo || undefined,
        citations: Array.isArray(m.citations) ? m.citations : [],
        retryQuestion: m.retryQuestion || undefined,
        sourcesOpen: false,
        activeCite: null
      }))
    if (!msgs.length) continue
    const times = msgs.map((m) => m.createdAt)
    out.push({
      id: String(s.id || uid()),
      courseId,
      title: String(s.title || shortTitle(msgs.find((m) => m.role === 'user')?.content || '会话')),
      createdAt: Number(s.createdAt) || Math.min(...times),
      updatedAt: Number(s.updatedAt) || Math.max(...times),
      messages: msgs
    })
  }
  return out.slice(0, 60)
}

function loadStore() {
  if (!userStore.userId) return
  try {
    const raw = localStorage.getItem(storageKey.value)
    if (raw) {
      const data = JSON.parse(raw) as StoredPayload
      sessions.value = sanitizeSessions(data.sessions)
      const last = Number(data.lastCourseId)
      savedCourseId = Number.isFinite(last) && last > 0 ? last : null
    }
  } catch {
    sessions.value = []
  }
  hydrated = true
  resolveInitialCourse()
}

function persist() {
  if (!userStore.userId) return
  try {
    const clean = sessions.value.map((s) => ({
      ...s,
      messages: s.messages
        .filter((m) => !m.pending)
        .map((m) => ({ ...m, sourcesOpen: false, activeCite: null }))
    }))
    localStorage.setItem(
      storageKey.value,
      JSON.stringify({ lastCourseId: selectedCourseId.value, sessions: clean })
    )
  } catch {
    /* 本地存储不可用时仅保留当前页内会话 */
  }
}

function syncActiveSession() {
  activeSessionId.value = courseSessions.value[0]?.id || null
  nextTick(() => scrollToBottom())
}

function setCourse(id: number, remember = true) {
  selectedCourseId.value = id
  syncActiveSession()
  if (remember) persist()
}

function resolveInitialCourse() {
  if (courseTouched || sending.value || studySending.value || courseLoading.value) return
  const queryId = Number(route.query.courseId)
  if (Number.isFinite(queryId) && queryId > 0) {
    const joined = courses.value.some((c) => Number(c.id) === queryId)
    if (joined) {
      blockedCourseId.value = null
      setCourse(queryId, false)
      return
    }
    if (userStore.isStudent) {
      // 直接打开未加入课程的链接：不选中课程、不发 403 请求，右侧给加入课程引导
      blockedCourseId.value = queryId
      selectedCourseId.value = null
      courseTouched = true
      return
    }
  }
  blockedCourseId.value = null
  if (!courses.value.length) {
    selectedCourseId.value = null
    return
  }
  const hasSaved = savedCourseId && courses.value.some((c) => Number(c.id) === savedCourseId)
  if (hasSaved) {
    setCourse(savedCourseId as number, false)
    return
  }
  if (!selectedCourseId.value) setCourse(Number(courses.value[0].id), false)
}

async function loadCourses() {
  courseLoading.value = true
  try {
    // 教师：自己建/有授课的课程；学生：只取已加入课程（joined=true），未加入的不进入问小喵下拉
    const res = await fetchCourses({
      pageNum: 1,
      pageSize: 100,
      ...(userStore.isStudent ? { joined: true } : {})
    })
    courses.value = res.data.data.list || []
  } catch {
    courses.value = []
  } finally {
    courseLoading.value = false
    resolveInitialCourse()
  }
}

async function loadScope() {
  const id = selectedCourseId.value
  scopeMaterials.value = []
  scopeError.value = ''
  if (!id) return
  scopeLoading.value = true
  try {
    const r = await fetchMaterials({ courseId: id, pageNum: 1, pageSize: 100 })
    if (selectedCourseId.value !== id) return
    scopeMaterials.value = r.data.data.list || []
  } catch (e: any) {
    if (selectedCourseId.value !== id) return
    if (e?.response?.status === 403 && userStore.isStudent) {
      // 兜底：课程刚被移出或权限变化，不显示红色报错，改为引导加入
      blockedCourseId.value = id
      selectedCourseId.value = null
      return
    }
    scopeError.value = 'failed'
  } finally {
    if (selectedCourseId.value === id) scopeLoading.value = false
  }
}

function onCourseChange(value: number) {
  if (sending.value || studySending.value) return
  blockedCourseId.value = null
  courseTouched = true
  setCourse(Number(value))
  if (mode.value === 'qa') focusInput()
}

function newSession() {
  if (sending.value || !selectedCourseId.value) return
  activeSessionId.value = null
  focusInput()
}

function openSession(s: QaSession) {
  if (sending.value) return
  activeSessionId.value = s.id
  nextTick(() => scrollToBottom())
}

async function removeSession(s: QaSession) {
  if (sending.value) return
  try {
    await ElMessageBox.confirm(`删除会话「${s.title}」？`, '删除会话', {
      type: 'warning',
      confirmButtonText: '删除',
      cancelButtonText: '取消'
    })
  } catch {
    return
  }
  sessions.value = sessions.value.filter((x) => x.id !== s.id)
  if (activeSessionId.value === s.id) syncActiveSession()
  persist()
}

function historyBefore(session: QaSession, beforeId: string): QaHistoryMessage[] {
  const idx = session.messages.findIndex((m) => m.id === beforeId)
  const before = idx >= 0 ? session.messages.slice(0, idx) : session.messages
  return before
    .filter((m) => !m.pending && !m.error && !m.stopped && (m.role === 'user' || m.role === 'assistant') && m.content.trim())
    .slice(-6)
    .map((m) => ({ role: m.role, content: m.content }))
}

function degradedNote(m: ChatMessage): string {
  if (m.fallbackTo === 'cloud') {
    return '本地模型当前不可用，本回答已切换云端模型生成，请对照出处阅读。'
  }
  return '云端模型当前繁忙，本回答由本机模型降级生成，请对照出处阅读。'
}

function applyAnswer(m: ChatMessage, d: any) {
  m.pending = false
  m.error = false
  m.stopped = false
  m.content = d.answer || '课件中未涉及相关内容。'
  m.citations = d.citations || []
  m.refused = !!d.retrieval?.refused || m.content.trim().startsWith('课件中未涉及')
  m.degraded = !!d.degraded
  m.fallbackTo = d.fallback_to || undefined
  m.retryQuestion = undefined
  m.sourcesOpen = false
  m.activeCite = null
  m.createdAt = Date.now()
}

function stopGeneration() {
  if (!sending.value) return
  stopRequested = true
  abortController?.abort()
}

async function requestAnswer(session: QaSession, pendingId: string, question: string) {
  sending.value = true
  stopRequested = false
  startClock()
  nextTick(() => scrollToBottom(true))

  const history = historyBefore(session, pendingId)
  const docIds = effectiveDocIds.value
  const m = session.messages.find((x) => x.id === pendingId)
  const controller = new AbortController()
  abortController = controller
  let streamedText = ''
  let gotMeta = false
  let streamDone = false

  try {
    if (!m) return
    await askCourseQaStream(
      session.courseId,
      question,
      history,
      {
        onMeta: () => {
          gotMeta = true
          phase.value = 'generating'
        },
        onDelta: (text) => {
          streamedText += text
          m.pending = true
          m.content = streamedText
          nextTick(() => scrollToBottom())
        },
        onDone: (d) => {
          streamDone = true
          applyAnswer(m, d)
        }
      },
      controller.signal,
      docIds
    )
    if (!streamDone) throw new Error('回答没有完整返回，请重试')
    session.updatedAt = Date.now()
  } catch (e: any) {
    if (stopRequested || e?.name === 'AbortError') {
      if (m) {
        m.pending = false
        m.error = false
        m.stopped = true
        m.content = streamedText || '已停止生成。'
        m.retryQuestion = question
        m.createdAt = Date.now()
      }
      session.updatedAt = Date.now()
    } else if (!streamedText && !gotMeta && !stopRequested) {
      // 流式通道不可用时回退到原来的 JSON 接口，避免网关/旧后端不支持 SSE 时页面直接失败
      try {
        const res = await askCourseQa(session.courseId, question, history, docIds)
        if (m) applyAnswer(m, res.data.data)
        session.updatedAt = Date.now()
      } catch (e2: any) {
        if (m) {
          m.pending = false
          m.error = true
          m.content = e2?.message ? `没能得到回答：${e2.message}` : '没能连上小喵，请稍后再试。'
          m.retryQuestion = question
          m.createdAt = Date.now()
        }
        session.updatedAt = Date.now()
      }
    } else if (m) {
      m.pending = false
      m.error = true
      m.content = streamedText
        ? `回答中途断开了：${e?.message || '请重试'}`
        : e?.message
          ? `没能得到回答：${e.message}`
          : '没能连上小喵，请稍后再试。'
      m.retryQuestion = question
      m.createdAt = Date.now()
      session.updatedAt = Date.now()
    }
  } finally {
    if (abortController === controller) abortController = null
    sending.value = false
    stopClock()
    persist()
    nextTick(() => scrollToBottom(true))
  }
}

async function send(text?: string) {
  const question = (text ?? input.value).trim()
  if (!question || sending.value || !selectedCourseId.value) return
  if (question.length > 500) {
    ElMessage.warning('一次最多问 500 字，请精简一下问题')
    return
  }

  let session = activeSession.value
  if (!session) {
    const draft: QaSession = {
      id: uid(),
      courseId: selectedCourseId.value,
      title: shortTitle(question),
      createdAt: Date.now(),
      updatedAt: Date.now(),
      messages: []
    }
    sessions.value.unshift(draft)
    session = sessions.value.find((s) => s.id === draft.id) as QaSession
    activeSessionId.value = session.id
  } else if (!session.messages.some((m) => m.role === 'user')) {
    session.title = shortTitle(question)
  }

  const pendingId = uid()
  session.messages.push({ id: uid(), role: 'user', content: question, createdAt: Date.now() })
  session.messages.push({
    id: pendingId,
    role: 'assistant',
    content: '',
    createdAt: Date.now(),
    pending: true,
    citations: []
  })
  session.updatedAt = Date.now()
  input.value = ''
  persist()
  await requestAnswer(session, pendingId, question)
}

async function retry(msg: ChatMessage) {
  const session = activeSession.value
  if (!session || sending.value) return
  const live = session.messages.find((m) => m.id === msg.id)
  const question = live?.retryQuestion || ''
  if (!live || !question) return
  live.pending = true
  live.error = false
  live.stopped = false
  live.content = ''
  live.citations = []
  live.degraded = false
  live.fallbackTo = undefined
  live.retryQuestion = undefined
  await requestAnswer(session, live.id, question)
}

function toggleSources(msg: ChatMessage) {
  msg.sourcesOpen = !msg.sourcesOpen
  if (!msg.sourcesOpen) msg.activeCite = null
}

function openCitation(msg: ChatMessage, n: number) {
  msg.sourcesOpen = true
  msg.activeCite = n
  nextTick(() => {
    const el = document.getElementById(`cite-${msg.id}-${n}`)
    if (el) {
      el.scrollIntoView({
        block: 'nearest',
        behavior: prefersReducedMotion() ? 'auto' : 'smooth'
      })
    }
  })
}

function onKeydown(e: KeyboardEvent) {
  if (e.key !== 'Enter' || e.shiftKey) return
  if (e.isComposing || e.keyCode === 229) return
  e.preventDefault()
  send()
}

watch(
  () => userStore.userId,
  (id) => {
    if (id > 0 && !hydrated) loadStore()
  },
  { immediate: true }
)

watch(
  readyDocIds,
  (ids) => {
    if (!ids.length) {
      selectedDocIds.value = []
      docSelectionAll = true
      return
    }
    if (docSelectionAll) {
      selectedDocIds.value = [...ids]
      return
    }
    const kept = selectedDocIds.value.filter((id) => ids.includes(id))
    if (!kept.length) {
      selectedDocIds.value = [...ids]
      docSelectionAll = true
    } else {
      selectedDocIds.value = kept
    }
  },
  { immediate: true }
)

watch(
  () => selectedCourseId.value,
  (id) => {
    aiSuggestions.value = []
    suggestionsLoading.value = false
    suggestionSeq += 1
    docPopoverOpen.value = false
    examPopoverOpen.value = false
    diagnosisSeq += 1
    diagnosis.value = null
    diagnosisError.value = ''
    diagnosisLoading.value = false
    diagnosisExams.value = []
    selectedRecordId.value = null
    studyMessages.value = []
    studyExpanded.value = false
    studySending.value = false
    if (id) {
      loadScope()
    } else {
      scopeMaterials.value = []
      scopeError.value = ''
      scopeLoading.value = false
      selectedDocIds.value = []
      docSelectionAll = true
    }
    if (id && mode.value === 'study') {
      loadDiagnosis(null)
    }
  }
)

watch(
  [suggestionScopeKey, scopeLoading],
  ([key, loading]) => {
    if (loading) return
    if (!key) {
      suggestionSeq += 1
      aiSuggestions.value = []
      suggestionsLoading.value = false
      return
    }
    const id = selectedCourseId.value
    if (!id) return
    loadAiSuggestions(id, effectiveDocIds.value)
  },
  { immediate: true }
)

watch(
  () => route.query.courseId,
  (value) => {
    if (!value || sending.value || studySending.value) return
    const id = Number(value)
    if (!Number.isFinite(id) || id <= 0) return
    if (courses.value.some((c) => Number(c.id) === id)) {
      blockedCourseId.value = null
      courseTouched = true
      setCourse(id)
      return
    }
    if (userStore.isStudent) {
      blockedCourseId.value = id
      selectedCourseId.value = null
      courseTouched = true
    }
  }
)

onMounted(async () => {
  await loadCourses()
  nextTick(() => scrollToBottom())
})

onBeforeUnmount(() => {
  stopRequested = true
  abortController?.abort()
  abortController = null
  stopClock()
})
</script>

<style scoped>
.qa-shell {
  position: relative;
  display: grid;
  grid-template-columns: 264px minmax(0, 1fr);
  height: calc(100vh - 120px);
  min-height: 600px;
  padding: 0;
  overflow: hidden;
  background: var(--kx-paper-bright);
}

/* ---------------- 左侧：课程与会话 ---------------- */
.qa-rail {
  position: relative;
  z-index: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  padding: 20px 16px 16px;
  background: linear-gradient(180deg, #f6f1e6 0%, #f0e9da 100%);
  border-right: 1px solid var(--kx-line);
}

.rail-brand {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 2px 2px 14px;
  margin-bottom: 16px;
  border-bottom: 1px dashed var(--kx-line);
}

.rail-brand strong {
  display: block;
  font-family: var(--kx-serif);
  font-size: 18px;
  line-height: 1.25;
  color: var(--kx-ink);
  letter-spacing: 0.02em;
}

.rail-brand span {
  display: block;
  margin-top: 2px;
  font-size: 11.5px;
  color: var(--kx-ink-soft);
  letter-spacing: 0.03em;
}

.rail-label {
  margin: 0 0 8px;
  font-size: 12px;
  font-weight: 600;
  color: var(--kx-ink-soft);
  letter-spacing: 0.04em;
}

.rail-section {
  flex-shrink: 0;
}

/* A4 双模式切换：问课件 / 我的学情 */
.mode-switch {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 4px;
  margin: 0 0 16px;
  padding: 3px;
  border: 1px solid var(--kx-line);
  border-radius: 10px;
  background: #fffdf7;
}

.mode-tab {
  height: 32px;
  padding: 0 6px;
  border: none;
  border-radius: 7px;
  background: transparent;
  font-family: var(--kx-sans);
  font-size: 12.5px;
  font-weight: 600;
  color: var(--kx-ink-soft);
  cursor: pointer;
  transition: background-color 0.16s ease, color 0.16s ease, box-shadow 0.16s ease;
}

.mode-tab:hover:not(:disabled) {
  background: rgba(47, 74, 63, 0.06);
  color: var(--kx-green-deep);
}

.mode-tab.active {
  background: var(--kx-green);
  color: #fbf8f0;
  box-shadow: 0 6px 12px -10px rgba(34, 56, 47, 0.7);
}

.mode-tab:disabled {
  cursor: not-allowed;
  opacity: 0.55;
}

.mode-tab:focus-visible {
  outline: 2px solid var(--kx-brass);
  outline-offset: 1px;
}

.rail-study-note {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  margin-top: 16px;
  padding-top: 14px;
  border-top: 1px dashed var(--kx-line);
}

.rail-study-note .rail-link {
  margin-top: 10px;
}

.course-select {
  width: 100%;
}

.course-select :deep(.el-select__wrapper) {
  min-height: 38px;
  background: #fffdf7;
  box-shadow: 0 0 0 1px var(--kx-line) inset;
  border-radius: 8px;
}

.rail-course-meta {
  display: flex;
  flex-direction: column;
  gap: 4px;
  margin-top: 8px;
  font-size: 12px;
  line-height: 1.5;
  color: var(--kx-ink-soft);
}

/* 参考范围：案头参考卡 + 浮层 checklist / 试卷单选 */
.rail-scope {
  margin-top: 10px;
  padding-top: 10px;
  border-top: 1px dashed var(--kx-line);
}

.scope-card {
  width: 100%;
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  grid-template-areas:
    'kicker cta'
    'main main'
    'sub sub';
  column-gap: 8px;
  row-gap: 3px;
  padding: 10px 11px;
  border: 1px solid #d8cfbb;
  border-radius: 10px;
  background: #fffdf7;
  text-align: left;
  cursor: pointer;
  font-family: var(--kx-sans);
  transition: border-color 0.18s ease, background-color 0.18s ease;
}

.scope-card:hover:not(:disabled) {
  border-color: #b9a98c;
  background: #fffaf0;
}

.scope-card:focus-visible {
  outline: 2px solid var(--kx-brass);
  outline-offset: 2px;
}

.scope-card:disabled {
  cursor: not-allowed;
  opacity: 0.65;
}

.scope-card-static {
  cursor: default;
}

.scope-card-static:hover:not(:disabled) {
  border-color: #d8cfbb;
  background: #fffdf7;
}

.scope-card-static .scope-card-cta {
  color: var(--kx-ink-soft);
}

.scope-card-kicker {
  grid-area: kicker;
  font-size: 10.5px;
  font-weight: 600;
  letter-spacing: 0.09em;
  color: var(--kx-ink-soft);
}

.scope-card-main {
  grid-area: main;
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
  font-family: var(--kx-serif);
  font-size: 13.5px;
  font-weight: 600;
  line-height: 1.4;
  color: var(--kx-ink);
  word-break: break-word;
}

.scope-card-sub {
  grid-area: sub;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-size: 11px;
  line-height: 1.45;
  color: var(--kx-ink-soft);
}

.scope-card-cta {
  grid-area: cta;
  align-self: start;
  padding-top: 1px;
  display: inline-flex;
  align-items: center;
  gap: 2px;
  white-space: nowrap;
  font-size: 11px;
  font-weight: 600;
  color: var(--kx-green);
}

.scope-card-cta .el-icon {
  font-size: 12px;
}

:global(.kxm-scope-popper.el-popper) {
  padding: 0;
  border: none;
  border-radius: 12px;
  background: #fffdf7;
  box-shadow: 0 16px 36px -20px rgba(34, 56, 47, 0.52), 0 4px 10px -6px rgba(34, 56, 47, 0.22);
}

.scope-panel {
  padding: 14px;
  font-family: var(--kx-sans);
}

.scope-panel-head {
  margin-bottom: 10px;
}

.scope-panel-head strong {
  display: block;
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.02em;
  color: var(--kx-ink);
}

.scope-panel-head p {
  margin: 3px 0 0;
  font-size: 11.5px;
  line-height: 1.55;
  color: var(--kx-ink-soft);
}

.scope-list {
  display: flex;
  flex-direction: column;
  gap: 6px;
  max-height: 300px;
  overflow-x: hidden;
  overflow-y: auto;
  padding-right: 2px;
}

.scope-row {
  box-sizing: border-box;
  max-width: 100%;
  position: relative;
  display: flex;
  align-items: flex-start;
  gap: 10px;
  width: 100%;
  padding: 9px 10px;
  border: 1px solid transparent;
  border-radius: 8px;
  background: transparent;
  text-align: left;
  cursor: pointer;
  font-family: var(--kx-sans);
  font-size: inherit;
  color: inherit;
  transition: background-color 0.16s ease, border-color 0.16s ease;
}

.scope-row:hover {
  background: rgba(47, 74, 63, 0.055);
}

.scope-row.checked {
  border-color: rgba(47, 74, 63, 0.2);
  background: rgba(47, 74, 63, 0.065);
}

.scope-row:focus-visible {
  outline: 2px solid var(--kx-brass);
  outline-offset: 1px;
}

.scope-mark {
  flex-shrink: 0;
  width: 17px;
  height: 17px;
  margin-top: 1px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  border: 1.5px solid #b9a98c;
  border-radius: 5px;
  background: #fffdf7;
  color: transparent;
  transition: background-color 0.16s ease, border-color 0.16s ease, color 0.16s ease;
}

.scope-mark .el-icon {
  font-size: 11px;
}

.scope-row.checked .scope-mark {
  border-color: var(--kx-green);
  background: var(--kx-green);
  color: #fffdf7;
}

.scope-radio {
  border-radius: 50%;
}

.scope-radio > span {
  width: 7px;
  height: 7px;
  border-radius: 50%;
  background: transparent;
  transition: background-color 0.16s ease;
}

.scope-row.checked .scope-radio {
  border-color: var(--kx-green);
  background: #fffdf7;
}

.scope-row.checked .scope-radio > span {
  background: var(--kx-green);
}

.scope-row-body {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.scope-row-name {
  font-size: 12.5px;
  font-weight: 600;
  line-height: 1.45;
  color: var(--kx-ink);
  word-break: break-word;
}

.scope-row-meta {
  font-size: 11px;
  line-height: 1.45;
  color: var(--kx-ink-soft);
}

.scope-panel-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  margin-top: 12px;
  padding-top: 10px;
  border-top: 1px dashed var(--kx-line);
  font-size: 11.5px;
  color: var(--kx-ink-soft);
}

.scope-panel-actions {
  display: flex;
  align-items: center;
  gap: 4px;
}

.rail-link {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  align-self: flex-start;
  color: var(--kx-green);
  font-weight: 600;
  text-decoration: none;
  border-bottom: 1px solid rgba(47, 74, 63, 0.35);
  padding-bottom: 1px;
  transition: color 0.16s ease, border-color 0.16s ease;
}

.rail-link:hover {
  color: var(--kx-oxblood);
  border-color: rgba(122, 48, 56, 0.45);
}

.rail-link .el-icon {
  font-size: 13px;
}

.rail-note {
  margin: 10px 0 0;
  padding: 8px 10px;
  border: 1px solid rgba(47, 74, 63, 0.14);
  border-radius: 7px;
  background: rgba(47, 74, 63, 0.055);
  font-size: 11.5px;
  line-height: 1.65;
  color: #566058;
}

.rail-actions {
  margin-top: 14px;
  flex-shrink: 0;
}

.new-btn {
  width: 100%;
  height: 36px;
  border-style: dashed;
  border-color: #b9a98c;
  background: rgba(255, 253, 247, 0.55);
  color: var(--kx-green-deep);
}

.new-btn:hover:not(.is-disabled) {
  border-style: solid;
  border-color: var(--kx-green);
  background: #fffdf7;
}

.rail-history {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  margin-top: 16px;
  padding-top: 14px;
  border-top: 1px dashed var(--kx-line);
}

.history-empty {
  padding: 4px 2px;
  font-size: 12px;
  line-height: 1.65;
  color: var(--kx-ink-soft);
}

.history-list {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  display: flex;
  flex-direction: column;
  gap: 4px;
  padding-right: 2px;
}

.history-item {
  display: flex;
  align-items: center;
  gap: 4px;
  border-radius: 8px;
  transition: background-color 0.16s ease, box-shadow 0.16s ease;
}

.history-item:hover {
  background: rgba(255, 253, 247, 0.72);
}

.history-item.active {
  background: var(--kx-paper-bright);
  box-shadow: 0 0 0 1px var(--kx-line);
}

.history-open {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 2px;
  padding: 8px 6px 8px 10px;
  border: none;
  background: transparent;
  text-align: left;
  cursor: pointer;
}

.history-title {
  width: 100%;
  font-size: 13px;
  line-height: 1.45;
  color: var(--kx-ink);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.history-item.active .history-title {
  color: var(--kx-green-deep);
  font-weight: 600;
}

.history-time {
  font-size: 11px;
  line-height: 1.5;
  color: #6b6f64;
  white-space: nowrap;
}

.history-del {
  flex-shrink: 0;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 26px;
  height: 26px;
  margin-right: 4px;
  border: none;
  border-radius: 6px;
  background: transparent;
  color: #7b766a;
  cursor: pointer;
  opacity: 0;
  transition: opacity 0.16s ease, background-color 0.16s ease, color 0.16s ease;
}

.history-item:hover .history-del,
.history-del:focus-visible {
  opacity: 1;
}

.history-del:hover {
  color: var(--kx-oxblood);
  background: rgba(122, 48, 56, 0.08);
}

/* ---------------- 右侧：对话 ---------------- */
.qa-main {
  position: relative;
  z-index: 1;
  min-width: 0;
  min-height: 0;
  display: flex;
  flex-direction: column;
  background:
    radial-gradient(70% 45% at 96% 0%, rgba(246, 239, 224, 0.7) 0%, rgba(246, 239, 224, 0) 70%),
    var(--kx-paper-bright);
}

.qa-head {
  flex-shrink: 0;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 16px 28px 14px;
  border-bottom: 1px solid var(--kx-line-soft);
}

.qa-head-left {
  display: flex;
  align-items: center;
  gap: 10px;
  min-width: 0;
}

.qa-head-cat {
  flex-shrink: 0;
}

.qa-head .page-title {
  margin: 0 0 2px;
  font-size: 20px;
}

.qa-sub {
  margin: 0;
  font-size: 12.5px;
  line-height: 1.55;
  color: var(--kx-ink-soft);
}

.qa-status {
  flex-shrink: 0;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 4px 10px;
  border: 1px solid rgba(47, 74, 63, 0.18);
  border-radius: 999px;
  background: rgba(47, 74, 63, 0.065);
  font-size: 12px;
  font-weight: 600;
  color: var(--kx-green-deep);
  white-space: nowrap;
}

.qa-dot {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: #4f7a5a;
  box-shadow: 0 0 0 3px rgba(79, 122, 90, 0.14);
}

.qa-status.study {
  border-color: rgba(169, 136, 84, 0.35);
  background: #f7f0e2;
  color: #6d4f24;
}

.qa-status.study .qa-dot {
  background: var(--kx-brass);
  box-shadow: 0 0 0 3px rgba(169, 136, 84, 0.16);
}

.qa-messages {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  padding: 20px 28px 10px;
}

.msg-list {
  max-width: 860px;
  margin: 0 auto;
  display: flex;
  flex-direction: column;
  gap: 18px;
}

.msg {
  display: flex;
}

.msg-user {
  justify-content: flex-end;
}

.user-bubble {
  max-width: 76%;
  padding: 10px 15px;
  border-radius: 14px 14px 4px 14px;
  background: var(--kx-green);
  color: #fbf8f0;
  font-size: 14px;
  line-height: 1.72;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
  box-shadow: 0 10px 20px -16px rgba(34, 56, 47, 0.7);
}

.msg-ai {
  align-items: flex-start;
  gap: 10px;
}

.ai-avatar {
  flex-shrink: 0;
  margin-top: 1px;
}

.ai-body {
  max-width: min(80%, 720px);
  min-width: 0;
}

.ai-name {
  margin: 0 0 4px 2px;
  font-size: 11.5px;
  font-weight: 600;
  letter-spacing: 0.04em;
  color: var(--kx-ink-soft);
}

.ai-bubble {
  padding: 13px 16px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 4px 14px 14px 14px;
  background: #fffdf7;
  color: var(--kx-ink);
  box-shadow: 0 10px 20px -20px rgba(48, 41, 28, 0.45);
}

.ai-answer {
  margin: 0;
  font-size: 14.5px;
  line-height: 1.82;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}

.cite-mark {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  margin: 0 1px;
  padding: 2px 4px;
  border: 1px solid rgba(169, 136, 84, 0.58);
  border-radius: 4px;
  background: #f7f0e2;
  color: #6d4f24;
  font-family: var(--kx-sans);
  font-size: 11.5px;
  font-weight: 700;
  line-height: 1;
  vertical-align: baseline;
  cursor: pointer;
  transition: background-color 0.16s ease, border-color 0.16s ease, color 0.16s ease;
}

.cite-mark:hover,
.cite-mark.active {
  border-color: var(--kx-green);
  background: var(--kx-green);
  color: #fbf8f0;
}

.degraded-note {
  margin: 9px 0 0;
  padding: 7px 9px;
  border: 1px solid #e4d4b8;
  border-radius: 6px;
  background: #f7f0e2;
  font-size: 12px;
  line-height: 1.6;
  color: #715228;
}

.ai-streaming {
  min-width: min(420px, 100%);
}

.stream-caret {
  display: inline-block;
  width: 2px;
  height: 1.05em;
  margin-left: 3px;
  vertical-align: -0.16em;
  background: var(--kx-green);
  animation: qa-caret-blink 0.9s steps(1, end) infinite;
}

.stream-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  margin-top: 8px;
  padding-top: 7px;
  border-top: 1px dashed var(--kx-line-soft);
  font-size: 11.5px;
  color: var(--kx-ink-soft);
}

.stream-foot :deep(.el-button) {
  padding: 0;
  font-size: 12px;
  color: var(--kx-green-deep);
}

.stopped-note {
  margin: 9px 0 0;
  font-size: 12px;
  line-height: 1.6;
  color: var(--kx-ink-soft);
}

.stopped-retry {
  margin-left: 4px;
  padding: 0;
  border: none;
  background: transparent;
  color: var(--kx-green-deep);
  font: inherit;
  text-decoration: underline;
  text-underline-offset: 2px;
  cursor: pointer;
}

@keyframes qa-caret-blink {
  0%,
  49% {
    opacity: 1;
  }
  50%,
  100% {
    opacity: 0;
  }
}

.answer-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 8px 10px;
  margin-top: 10px;
  padding-top: 9px;
  border-top: 1px dashed var(--kx-line-soft);
}

.answer-meta {
  font-size: 11.5px;
  color: var(--kx-ink-soft);
}

.source-toggle {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 2px 0;
  border: none;
  background: transparent;
  color: var(--kx-green);
  font-family: var(--kx-sans);
  font-size: 12.5px;
  font-weight: 600;
  cursor: pointer;
  transition: color 0.16s ease;
}

.source-toggle:hover {
  color: var(--kx-oxblood);
}

.caret {
  display: inline-flex;
  font-size: 12px;
  transition: transform 0.18s ease;
}

.caret.open {
  transform: rotate(180deg);
}

.source-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin-top: 10px;
}

.source-item {
  padding: 10px 12px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 8px;
  background: #faf6ec;
  transition: border-color 0.18s ease, background-color 0.18s ease, box-shadow 0.18s ease;
}

.source-item.active {
  border-color: var(--kx-brass);
  background: #f7f0e0;
  box-shadow: 0 0 0 2px rgba(169, 136, 84, 0.13);
}

.source-head {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 4px 6px;
  margin-bottom: 5px;
}

.source-no {
  font-size: 12px;
  font-weight: 700;
  color: #6d4f24;
}

.source-title {
  font-size: 12.5px;
  font-weight: 600;
  color: var(--kx-ink);
}

.source-meta {
  margin-left: auto;
  font-size: 11px;
  color: var(--kx-ink-soft);
}

.source-text {
  margin: 0;
  font-size: 13px;
  line-height: 1.75;
  color: #43483f;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}

/* 拒答 / 错误 / 思考中 */
.ai-refusal {
  border-style: dashed;
  border-color: #cfb68d;
  background: #faf5e8;
}

.refusal-head {
  display: flex;
  align-items: center;
  gap: 6px;
  margin-bottom: 5px;
  font-size: 13.5px;
  color: var(--kx-oxblood);
}

.refusal-head .el-icon {
  color: var(--kx-brass);
  font-size: 15px;
}

.ai-refusal p {
  margin: 0;
  font-size: 13.5px;
  line-height: 1.75;
  color: #43483f;
}

.refusal-link {
  display: inline-block;
  margin-top: 9px;
  padding-bottom: 1px;
  border-bottom: 1px solid rgba(47, 74, 63, 0.35);
  color: var(--kx-green);
  font-size: 12.5px;
  font-weight: 600;
  text-decoration: none;
}

.refusal-link:hover {
  color: var(--kx-oxblood);
  border-color: rgba(122, 48, 56, 0.45);
}

.ai-error p {
  margin: 0 0 9px;
  font-size: 13.5px;
  line-height: 1.7;
  color: var(--kx-oxblood);
}

.ai-thinking {
  display: flex;
  align-items: center;
  gap: 9px;
  font-size: 13.5px;
  color: var(--kx-ink-soft);
}

.thinking-dots {
  display: inline-flex;
  gap: 3px;
}

.thinking-dots i {
  width: 5px;
  height: 5px;
  border-radius: 50%;
  background: var(--kx-green-soft);
  animation: qa-dot-drift 1.2s infinite ease-in-out;
}

.thinking-dots i:nth-child(2) {
  animation-delay: 0.15s;
}

.thinking-dots i:nth-child(3) {
  animation-delay: 0.3s;
}

.thinking-time {
  margin-left: auto;
  font-size: 12px;
  font-variant-numeric: tabular-nums;
  color: var(--kx-ink-soft);
}

@keyframes qa-dot-drift {
  0%,
  80%,
  100% {
    transform: translateY(0);
    opacity: 0.35;
  }
  40% {
    transform: translateY(-4px);
    opacity: 1;
  }
}

/* 空态 */
.qa-welcome,
.qa-empty {
  max-width: 580px;
  margin: 4vh auto 0;
  padding: 0 8px 20px;
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
}

.qa-welcome h3,
.qa-empty h3 {
  margin: 10px 0 8px;
  font-family: var(--kx-serif);
  font-size: 24px;
  font-weight: 700;
  letter-spacing: 0.02em;
  color: var(--kx-ink);
}

.qa-welcome p,
.qa-empty p {
  max-width: 470px;
  margin: 0;
  font-size: 13.5px;
  line-height: 1.8;
  color: var(--kx-ink-soft);
}

.qa-welcome .qa-welcome-lead {
  margin-bottom: 4px;
  font-size: 14px;
  color: var(--kx-ink);
}

.qa-welcome .qa-scope {
  max-width: 500px;
  margin-top: 12px;
  padding: 6px 12px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 999px;
  background: #fffdf7;
  font-size: 12px;
  line-height: 1.6;
  color: var(--kx-ink-soft);
}

.qa-welcome .qa-scope.tone-ok {
  border-color: rgba(47, 74, 63, 0.24);
  background: #f5f7f1;
  color: var(--kx-green-deep);
}

.qa-welcome .qa-scope.tone-warn {
  border-color: #e4d4b8;
  background: #f8f2e5;
  color: #715228;
}

.qa-empty .el-button {
  margin-top: 16px;
}

.qa-empty-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 10px;
  margin-top: 16px;
}

.qa-empty .qa-empty-actions .el-button {
  margin-top: 0;
}

.qa-suggest-note {
  margin: 16px 0 -10px;
  text-align: center;
  font-family: var(--kx-sans);
  font-size: 12px;
  letter-spacing: 0.04em;
  color: var(--kx-ink-muted, #8a8172);
}

.qa-suggest {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 8px;
  margin-top: 20px;
}

.suggest-chip {
  padding: 8px 13px;
  border: 1px solid var(--kx-line);
  border-radius: 999px;
  background: #fffdf7;
  color: var(--kx-ink);
  font-family: var(--kx-sans);
  font-size: 13px;
  line-height: 1.5;
  cursor: pointer;
  transition: border-color 0.16s ease, color 0.16s ease, background-color 0.16s ease,
    box-shadow 0.16s ease, transform 0.16s ease;
}

.suggest-chip:hover:not(:disabled) {
  border-color: var(--kx-green);
  background: #f6f7f1;
  color: var(--kx-green-deep);
  box-shadow: 0 6px 14px -12px rgba(47, 74, 63, 0.55);
  transform: translateY(-1px);
}

.suggest-chip:disabled {
  cursor: not-allowed;
  opacity: 0.55;
}

/* A4 学情诊断：紧凑速览 + 错题入口 + 追问对话 */
.study-wrap {
  max-width: 860px;
  margin: 0 auto;
  padding-bottom: 12px;
}

.study-panel {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.study-summary {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 10px 16px;
  padding: 13px 16px;
  border: 1px solid var(--kx-line);
  border-radius: 12px;
  background: linear-gradient(135deg, #fffdf7 0%, #f8f3e7 100%);
  box-shadow: 0 12px 24px -24px rgba(48, 41, 28, 0.5);
}

.study-summary-main {
  min-width: 0;
}

.study-summary h3 {
  margin: 2px 0 4px;
  font-family: var(--kx-serif);
  font-size: 17px;
  font-weight: 700;
  line-height: 1.4;
  color: var(--kx-ink);
}

.study-summary-line {
  display: flex;
  align-items: baseline;
  flex-wrap: wrap;
  gap: 4px 14px;
}

.study-score {
  font-family: var(--kx-serif);
  font-size: 28px;
  font-weight: 700;
  line-height: 1;
  color: var(--kx-green-deep);
}

.study-score small {
  margin-left: 4px;
  font-family: var(--kx-sans);
  font-size: 12px;
  font-weight: 400;
  color: var(--kx-ink-soft);
}

.study-kpi {
  font-size: 12.5px;
  color: var(--kx-ink-soft);
}

.study-date {
  font-size: 11.5px;
  color: #7b7a6d;
}

.study-summary-actions {
  flex-shrink: 0;
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 5px;
}

.report-toggle {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 2px 0;
  border: none;
  background: transparent;
  color: var(--kx-green);
  font-family: var(--kx-sans);
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
}

.report-toggle:hover {
  color: var(--kx-oxblood);
}

.report-toggle .caret {
  display: inline-flex;
  transition: transform 0.18s ease;
}

.report-toggle .caret.open {
  transform: rotate(180deg);
}

.study-weak-strip {
  padding: 10px 12px 12px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 12px;
  background: #fffdf7;
}

.weak-strip-label {
  display: flex;
  align-items: baseline;
  flex-wrap: wrap;
  gap: 4px 10px;
  margin: 0 0 8px;
  font-size: 12.5px;
  font-weight: 600;
  color: var(--kx-ink);
}

.weak-strip-label span {
  font-size: 11.5px;
  font-weight: 400;
  color: var(--kx-ink-soft);
}

.weak-rows {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.weak-row {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 8px 10px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 9px;
  background: #faf6ec;
}

.weak-row-no {
  flex-shrink: 0;
  width: 28px;
  height: 28px;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1px solid #e2d1b5;
  border-radius: 7px;
  background: #f1e6d1;
  font-family: var(--kx-serif);
  font-size: 13px;
  font-weight: 700;
  color: #6d4f24;
}

.weak-row-body {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 3px;
}

.weak-row-title {
  display: flex;
  align-items: center;
  gap: 6px;
  min-width: 0;
}

.weak-row-name {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-size: 13px;
  font-weight: 600;
  color: var(--kx-ink);
}

.weak-row .weak-meta {
  margin: 0;
  gap: 4px 10px;
  font-size: 11.5px;
}

.weak-ask-btn {
  flex-shrink: 0;
  height: 30px;
  padding: 0 11px;
  border: 1px solid rgba(47, 74, 63, 0.45);
  border-radius: 7px;
  background: #f5f7f1;
  color: var(--kx-green-deep);
  font-family: var(--kx-sans);
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
  transition: background-color 0.16s ease, color 0.16s ease, border-color 0.16s ease;
}

.weak-ask-btn:hover:not(:disabled) {
  border-color: var(--kx-green);
  background: var(--kx-green);
  color: #fbf8f0;
}

.weak-ask-btn:disabled {
  cursor: not-allowed;
  opacity: 0.55;
}

.weak-ask-btn:focus-visible,
.report-toggle:focus-visible {
  outline: 2px solid var(--kx-brass);
  outline-offset: 2px;
}

.study-full {
  display: flex;
  flex-direction: column;
  gap: 10px;
  padding: 12px 16px 14px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 12px;
  background: #fffdf7;
}

.study-full .diag-disclaimer {
  margin: 0;
}

.full-weak-list {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.full-weak-item {
  padding: 10px 12px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 9px;
  background: #faf6ec;
}

.full-weak-head {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 6px 10px;
  margin-bottom: 4px;
  font-size: 13px;
  color: var(--kx-ink);
}

.full-weak-subject {
  margin: 0 0 6px;
  font-size: 13px;
  line-height: 1.7;
  color: var(--kx-ink);
  overflow-wrap: anywhere;
}

.full-weak-answers {
  display: flex;
  flex-direction: column;
  gap: 4px;
  margin-bottom: 6px;
}

.full-weak-answers p {
  margin: 0;
  font-size: 12.5px;
  line-height: 1.7;
  color: var(--kx-ink);
  overflow-wrap: anywhere;
}

.full-weak-answers span {
  display: inline-block;
  margin-right: 6px;
  padding: 1px 6px;
  border-radius: 4px;
  background: rgba(47, 74, 63, 0.08);
  font-size: 11px;
  color: var(--kx-green-deep);
}

.study-chat {
  margin-top: 2px;
}

.study-chat-hint {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 6px;
  padding: 22px 16px 20px;
  text-align: center;
  color: var(--kx-ink-soft);
  font-size: 13px;
  line-height: 1.75;
}

.study-chat-hint p {
  max-width: 440px;
  margin: 0;
}

.study-msg-list {
  max-width: 860px;
  margin: 0 auto;
}

.study-state {
  max-width: 540px;
  margin: 5vh auto 0;
  padding: 0 8px 24px;
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
}

.study-state h3 {
  margin: 10px 0 8px;
  font-family: var(--kx-serif);
  font-size: 24px;
  font-weight: 700;
  letter-spacing: 0.02em;
  color: var(--kx-ink);
}

.study-state p {
  max-width: 470px;
  margin: 0 0 14px;
  font-size: 13.5px;
  line-height: 1.8;
  color: var(--kx-ink-soft);
}

.study-state-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 10px;
}

.study-loading .thinking-dots {
  margin-top: 4px;
}

.study-report {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.diag-overview {
  padding: 20px 22px 18px;
  border: 1px solid var(--kx-line);
  border-radius: 14px;
  background: linear-gradient(135deg, #fffdf7 0%, #f8f3e7 100%);
  box-shadow: 0 14px 28px -26px rgba(48, 41, 28, 0.5);
}

.diag-overview-head {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.diag-eyebrow {
  font-size: 11.5px;
  font-weight: 600;
  letter-spacing: 0.06em;
  color: var(--kx-brass);
}

.diag-overview h3 {
  margin: 0;
  font-family: var(--kx-serif);
  font-size: 21px;
  font-weight: 700;
  line-height: 1.4;
  color: var(--kx-ink);
}

.diag-date {
  margin: 2px 0 0;
  font-size: 12px;
  color: var(--kx-ink-soft);
}

.diag-score-row {
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 16px;
  margin-top: 16px;
  padding-top: 14px;
  border-top: 1px dashed var(--kx-line);
}

.diag-score-main {
  display: flex;
  align-items: baseline;
  gap: 6px;
}

.diag-score-num {
  font-family: var(--kx-serif);
  font-size: 42px;
  font-weight: 700;
  line-height: 1;
  color: var(--kx-green-deep);
}

.diag-score-total {
  font-size: 14px;
  color: var(--kx-ink-soft);
}

.diag-kpis {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.diag-kpi {
  display: inline-flex;
  align-items: baseline;
  gap: 4px;
  padding: 5px 10px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 999px;
  background: rgba(255, 253, 247, 0.8);
  font-size: 12px;
  color: var(--kx-ink-soft);
  white-space: nowrap;
}

.diag-kpi strong {
  font-size: 13px;
  color: var(--kx-ink);
}

.diag-disclaimer {
  margin: 13px 0 0;
  font-size: 12px;
  line-height: 1.65;
  color: var(--kx-ink-soft);
}

.diag-section {
  padding: 16px 18px 17px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 12px;
  background: #fffdf7;
}

.diag-section-head {
  margin-bottom: 11px;
}

.diag-section-head h4 {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 8px;
  margin: 0 0 4px;
  font-family: var(--kx-serif);
  font-size: 16.5px;
  font-weight: 700;
  color: var(--kx-ink);
}

.diag-tag {
  padding: 2px 7px;
  border: 1px solid rgba(47, 74, 63, 0.2);
  border-radius: 999px;
  background: rgba(47, 74, 63, 0.07);
  font-family: var(--kx-sans);
  font-size: 10.5px;
  font-weight: 600;
  letter-spacing: 0.04em;
  color: var(--kx-green-deep);
  white-space: nowrap;
}

.diag-section-head p {
  margin: 0;
  font-size: 12px;
  line-height: 1.6;
  color: var(--kx-ink-soft);
}

.diag-weak-empty,
.diag-cite-empty {
  padding: 12px 14px;
  border: 1px dashed #d8c8ae;
  border-radius: 8px;
  background: #faf5e8;
  font-size: 13px;
  line-height: 1.75;
  color: #6a5a3d;
}

.diag-weak-list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.diag-weak-item {
  display: flex;
  gap: 12px;
  padding: 12px 13px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 10px;
  background: #faf6ec;
}

.weak-rank {
  flex-shrink: 0;
  width: 34px;
  height: 34px;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1px solid #e2d1b5;
  border-radius: 8px;
  background: #f1e6d1;
  font-family: var(--kx-serif);
  font-size: 15px;
  font-weight: 700;
  color: #6d4f24;
}

.weak-body {
  flex: 1;
  min-width: 0;
}

.weak-title {
  display: flex;
  align-items: flex-start;
  flex-wrap: wrap;
  gap: 6px;
  margin-bottom: 6px;
}

.weak-type {
  flex-shrink: 0;
  padding: 2px 6px;
  border-radius: 4px;
  background: rgba(47, 74, 63, 0.09);
  font-size: 11px;
  font-weight: 600;
  color: var(--kx-green-deep);
}

.weak-name {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 3;
  overflow: hidden;
  font-size: 13.5px;
  font-weight: 600;
  line-height: 1.65;
  color: var(--kx-ink);
  overflow-wrap: anywhere;
}

.weak-meta {
  display: flex;
  flex-wrap: wrap;
  gap: 6px 12px;
  font-size: 12px;
  color: var(--kx-ink-soft);
}

.weak-rate {
  font-weight: 700;
  color: var(--kx-oxblood);
}

.weak-comment {
  margin: 8px 0 0;
  padding: 8px 10px;
  border: 1px solid rgba(216, 194, 160, 0.75);
  border-radius: 6px;
  background: rgba(247, 240, 226, 0.65);
  font-size: 12.5px;
  line-height: 1.7;
  color: #5d5548;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}

.weak-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 14px;
  margin-top: 9px;
}

.weak-link {
  padding-bottom: 1px;
  border-bottom: 1px solid rgba(47, 74, 63, 0.35);
  font-size: 12.5px;
  font-weight: 600;
  color: var(--kx-green);
  text-decoration: none;
  transition: color 0.16s ease, border-color 0.16s ease;
}

.weak-link:hover {
  color: var(--kx-oxblood);
  border-color: rgba(122, 48, 56, 0.45);
}

.diag-ai {
  display: flex;
  flex-direction: column;
}

.diag-ai-text {
  padding: 12px 14px;
  border: 1px solid var(--kx-line-soft);
  border-radius: 4px 12px 12px 12px;
  background: #faf6ec;
}

.diag-ai-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 12px;
  margin-top: 10px;
}

.diag-ai-foot .source-toggle {
  display: inline-flex;
  align-items: center;
  gap: 4px;
}

.diag-ai-fallback {
  padding: 12px 14px;
  border: 1px dashed #d8c8ae;
  border-radius: 8px;
  background: #faf5e8;
}

.diag-ai-fallback p {
  margin: 0 0 9px;
  font-size: 13px;
  line-height: 1.7;
  color: #6a5a3d;
}

.diag-cites {
  margin-top: 0;
}

.diag-footer {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 12px;
  padding: 2px 2px 6px;
  font-size: 12px;
  line-height: 1.65;
  color: var(--kx-ink-soft);
}

.diag-footer-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

/* 输入区 */
.qa-composer {
  flex-shrink: 0;
  padding: 10px 28px 14px;
  border-top: 1px solid var(--kx-line-soft);
  background: linear-gradient(180deg, rgba(251, 248, 240, 0) 0%, rgba(244, 239, 228, 0.55) 100%);
}

.composer-box {
  max-width: 860px;
  margin: 0 auto;
  display: flex;
  align-items: flex-end;
  gap: 10px;
  padding: 8px 8px 8px 12px;
  border: 1px solid var(--kx-line);
  border-radius: 12px;
  background: #fffdf7;
  box-shadow: 0 12px 24px -22px rgba(48, 41, 28, 0.5);
  transition: border-color 0.18s ease, box-shadow 0.18s ease;
}

.composer-box:focus-within {
  border-color: var(--kx-green);
  box-shadow:
    0 0 0 3px rgba(47, 74, 63, 0.12),
    0 12px 24px -22px rgba(48, 41, 28, 0.5);
}

.composer-box.disabled {
  background: #f6f2e8;
}

.composer-box :deep(.el-textarea__inner) {
  padding: 6px 2px;
  border: none;
  box-shadow: none;
  background: transparent;
  color: var(--kx-ink);
  font-size: 14px;
  line-height: 1.7;
}

.composer-box :deep(.el-textarea__inner::placeholder) {
  color: #707064;
}

.composer-box :deep(.el-textarea__inner:disabled) {
  background: transparent;
  color: var(--kx-ink);
  -webkit-text-fill-color: var(--kx-ink);
}

.send-btn {
  flex-shrink: 0;
  height: 36px;
  padding: 0 16px;
}

.stop-btn {
  flex-shrink: 0;
  height: 36px;
  padding: 0 16px;
  border-color: #d9c6b2;
  background: #f8f2e5;
  color: #715228;
}

.stop-btn:hover,
.stop-btn:focus-visible {
  border-color: var(--kx-oxblood);
  background: #f5e9df;
  color: var(--kx-oxblood);
}

.composer-hint {
  max-width: 860px;
  margin: 7px auto 0;
  font-size: 11.5px;
  line-height: 1.55;
  color: #686d63;
}

@media (max-width: 1100px) {
  .qa-shell {
    grid-template-columns: 220px minmax(0, 1fr);
  }

  .qa-rail {
    padding: 16px 12px 12px;
  }

  .qa-head,
  .qa-messages,
  .qa-composer {
    padding-left: 18px;
    padding-right: 18px;
  }

  .ai-body {
    max-width: 88%;
  }
}

@media (prefers-reduced-motion: reduce) {
  .thinking-dots i {
    animation: none;
    opacity: 0.7;
  }

  .stream-caret {
    animation: none;
    opacity: 0.7;
  }

  .suggest-chip:hover:not(:disabled) {
    transform: none;
  }

  .caret {
    transition: none;
  }
}
</style>