package com.kexiaomiao.score.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.fasterxml.jackson.databind.JsonNode;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.score.client.MessageClient;
import com.kexiaomiao.score.config.ScoreAiClient;
import com.kexiaomiao.score.dto.*;
import com.kexiaomiao.score.entity.ExamAnswer;
import com.kexiaomiao.score.entity.ExamExaminationRecord;
import com.kexiaomiao.score.entity.ExamScoreTask;
import com.kexiaomiao.score.mapper.ExamAnswerMapper;
import com.kexiaomiao.score.mapper.ExamExaminationRecordMapper;
import com.kexiaomiao.score.mapper.ExamScoreTaskMapper;
import com.kexiaomiao.score.mapper.ScoreConsoleMapper;
import com.kexiaomiao.score.support.QuestionType;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.*;

/**
 * 作答与判分（成绩域）。
 *
 * 拆分后没有任何"别人的表"：试卷名/总分/卷面引用来自 kxm-exam 的 /inner/exam/**，
 * 题干与标准答案来自 kxm-question 的 /inner/question/**。
 *
 * 判分策略（对应开题报告"客观题自动判 + 主观题 AI 辅助 + 教师复核"）：
 * - 单选/多选/判断/填空：规则判分，立即出分；
 * - 简答：交卷后进批阅队列（R5-2：grade_mode=1 时建 exam_score_task 发 MQ score_ai 异步评分，
 *   交卷立即返回"评分中"；grade_mode=0 时留待教师人工评分）。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class AnswerService {

    /** 主观题批阅状态：0 待评分 / 1 AI 评分中 / 2 AI 已评待复核 / 3 已批完 */
    public static final int GRADE_PENDING = 0;
    public static final int GRADE_AI_RUNNING = 1;
    public static final int GRADE_AI_DONE = 2;
    public static final int GRADE_FINAL = 3;

    private static final DateTimeFormatter TIME_FMT = DateTimeFormatter.ofPattern("MM-dd HH:mm");

    private final ExamExaminationRecordMapper recordMapper;
    private final ExamAnswerMapper answerMapper;
    private final QuestionGateway questionGateway;
    private final ExamGateway examGateway;
    private final AutoSubmitService autoSubmitService;
    private final ExamScoreTaskMapper scoreTaskMapper;
    private final ScoreAiService scoreAiService;
    private final ScoreConsoleMapper scoreConsoleMapper;
    private final MessageClient messageClient;
    private final ScoreAiClient scoreAiClient;

    /** A4 学情：薄弱题判定线（得分率 < 60%），取失分最多 Top3 */
    private static final int WEAK_RATE_THRESHOLD = 60;
    private static final int WEAK_TOP_N = 3;

    /**
     * R3：一次作答的有效截止时间 = min(开考时间 + 考试时长（>0 时）, 试卷截止时间)；都为 null 表示不限时。
     * 作答中到达其中任意一个 → 后端按截止时间自动收卷。
     */
    public static LocalDateTime effectiveDeadline(ExamExaminationRecord record, ExamInnerDTO exam) {
        LocalDateTime deadline = null;
        if (record != null && record.getStartTime() != null && exam != null
                && exam.getDurationMinute() != null && exam.getDurationMinute() > 0) {
            deadline = record.getStartTime().plusMinutes(exam.getDurationMinute());
        }
        if (exam != null && exam.getEndTime() != null && (deadline == null || exam.getEndTime().isBefore(deadline))) {
            deadline = exam.getEndTime();
        }
        return deadline;
    }

    public static boolean isExpired(ExamExaminationRecord record, ExamInnerDTO exam, LocalDateTime now) {
        LocalDateTime deadline = effectiveDeadline(record, exam);
        return deadline != null && now.isAfter(deadline);
    }

    /** 开始作答：已有未交卷记录则续答（断线重连不丢答案） */
    @Transactional(rollbackFor = Exception.class)
    public StartExamVO start(Long examId) {
        Long userId = UserContext.userId();
        ExamInnerDTO exam = examGateway.get(examId);
        if (exam == null) {
            throw BizException.of("试卷不存在");
        }
        if (exam.getStatus() == null || exam.getStatus() < 1) {
            throw BizException.of("试卷尚未发布，不能作答");
        }
        // A2/R3 按班发布：按班绑定的试卷只允许本班学生开考（不能绕过列表直接按 id 开考别的班的卷）
        if (!examGateway.allowed(examId, userId)) {
            throw BizException.forbidden("该试卷未发布到你的班级，不能作答");
        }
        // R3 时间窗：未到开考时间 / 已过截止时间都不允许开考
        LocalDateTime now = LocalDateTime.now();
        if (exam.getStartTime() != null && now.isBefore(exam.getStartTime())) {
            throw BizException.of("测验尚未开始，开考时间 " + exam.getStartTime().format(TIME_FMT));
        }
        if (exam.getEndTime() != null && now.isAfter(exam.getEndTime())) {
            throw BizException.of("测验已截止，不能作答");
        }

        // R3：上次作答已超时未交卷 → 先自动收卷（独立事务提交，后面就算因次数上限被拒也不会回滚收卷）
        ExamExaminationRecord record = recordMapper.selectOne(new LambdaQueryWrapper<ExamExaminationRecord>()
                .eq(ExamExaminationRecord::getUserId, userId)
                .eq(ExamExaminationRecord::getExaminationId, examId)
                .eq(ExamExaminationRecord::getSubmitStatus, 0)
                .last("limit 1"));
        if (record != null && isExpired(record, exam, now)) {
            autoSubmitService.submitOne(record.getId());
            record = null;
        }

        // 作答次数上限：0 = 不限次。边界：已交卷次数 >= maxExamCnt 时直接拒绝
        int maxCnt = exam.getMaxExamCnt() == null ? 0 : exam.getMaxExamCnt();
        if (maxCnt > 0) {
            Long submitted = recordMapper.selectCount(new LambdaQueryWrapper<ExamExaminationRecord>()
                    .eq(ExamExaminationRecord::getUserId, userId)
                    .eq(ExamExaminationRecord::getExaminationId, examId)
                    .eq(ExamExaminationRecord::getSubmitStatus, 1));
            if (submitted != null && submitted >= maxCnt) {
                throw BizException.of("该试卷最多作答 " + maxCnt + " 次，你已使用完");
            }
        }

        List<ExamInnerDTO.SubjectLink> links = exam.getSubjects() == null ? List.of() : exam.getSubjects();
        if (links.isEmpty()) {
            throw BizException.of("试卷里还没有题目");
        }

        boolean fresh = false;
        boolean raced = false;
        if (record == null) {
            record = new ExamExaminationRecord();
            record.setUserId(userId);
            record.setType(exam.getType() == null ? 0 : exam.getType());
            record.setExaminationId(examId);
            record.setStartTime(LocalDateTime.now());
            record.setScore(0);
            record.setCorrectNumber(0);
            record.setInCorrectNumber(0);
            record.setSubmitStatus(0);
            fillAudit(record);
            try {
                recordMapper.insert(record);
                fresh = true;
            } catch (DuplicateKeyException e) {
                // 并发开考：另一请求先建了未交卷记录（唯一键 uk_active_user_exam 兜底）。
                // RR 隔离级别下本事务普通 SELECT 仍是旧快照，必须用当前读(FOR UPDATE)拿到刚提交的那条记录，续答幂等。
                record = recordMapper.selectOne(new LambdaQueryWrapper<ExamExaminationRecord>()
                        .eq(ExamExaminationRecord::getUserId, userId)
                        .eq(ExamExaminationRecord::getExaminationId, examId)
                        .eq(ExamExaminationRecord::getSubmitStatus, 0)
                        .last("limit 1 for update"));
                if (record == null) {
                    throw BizException.of("开考冲突，请稍后重试");
                }
                raced = true;
            }
        }

        List<ExamAnswer> answers = answerMapper.selectList(new LambdaQueryWrapper<ExamAnswer>()
                .eq(ExamAnswer::getExamRecordId, record.getId()));
        if (fresh || answers.isEmpty()) {
            for (ExamInnerDTO.SubjectLink link : links) {
                ExamAnswer a = new ExamAnswer();
                a.setExamRecordId(record.getId());
                a.setSubjectId(link.getId());
                a.setType(link.getType() == null ? 0 : link.getType());
                a.setAnswerType(0);
                a.setScore(0);
                a.setMarkStatus(0);
                a.setStartTime(LocalDateTime.now());
                fillAudit(a);
                try {
                    answerMapper.insert(a);
                } catch (DuplicateKeyException dup) {
                    // 并发开考的胜出方已经预建了题行（唯一键 uk_record_sub_type 兜底），忽略即可
                    if (!raced) {
                        throw dup;
                    }
                }
            }
            LambdaQueryWrapper<ExamAnswer> again = new LambdaQueryWrapper<ExamAnswer>()
                    .eq(ExamAnswer::getExamRecordId, record.getId());
            if (raced) {
                again.last("for update"); // 同上：当前读才能看到胜出方刚提交的答案行
            }
            answers = answerMapper.selectList(again);
        }

        Map<String, String> saved = new LinkedHashMap<>();
        for (ExamAnswer a : answers) {
            if (a.getAnswer() != null && !a.getAnswer().isBlank()) {
                saved.put(answerKey(a.getType(), a.getSubjectId()), a.getAnswer());
            }
        }

        StartExamVO vo = new StartExamVO();
        vo.setRecordId(record.getId());
        vo.setExamId(examId);
        vo.setExamName(exam.getExaminationName());
        vo.setDurationMinute(exam.getDurationMinute());
        vo.setTotalScore(exam.getTotalScore());
        vo.setStartTime(record.getStartTime());
        // R3：有效截止 = min(开始 + 时长, 试卷截止时间)；前端倒计时到这个时间自动交卷
        vo.setDeadline(effectiveDeadline(record, exam));
        vo.setQuestions(assemble(links, false));
        vo.setSavedAnswers(saved);
        return vo;
    }

    /** 按关联顺序装卷面；同题型只调一次题库服务（避免 N+1 次 HTTP） */
    private List<QuestionVO> assemble(List<ExamInnerDTO.SubjectLink> links, boolean withAnswer) {
        Map<Integer, List<Long>> byType = new HashMap<>();
        for (ExamInnerDTO.SubjectLink link : links) {
            int type = link.getType() == null ? 0 : link.getType();
            byType.computeIfAbsent(type, k -> new ArrayList<>()).add(link.getId());
        }
        Map<Integer, Map<Long, QuestionVO>> cache = new HashMap<>();
        byType.forEach((type, ids) -> cache.put(type, questionGateway.loadByType(type, ids, withAnswer)));

        List<QuestionVO> questions = new ArrayList<>();
        for (ExamInnerDTO.SubjectLink link : links) {
            int type = link.getType() == null ? 0 : link.getType();
            QuestionVO q = cache.getOrDefault(type, Collections.emptyMap()).get(link.getId());
            if (q == null) {
                continue;
            }
            if (!withAnswer) {
                q.setAnswer(null);
                q.setAnalysis(null);
            }
            questions.add(q);
        }
        return questions;
    }

    /** 自动保存单题答案 */
    public void save(AnswerSaveRequest req) {
        ExamExaminationRecord record = requireOwnRecord(req.getRecordId());
        if (record.getSubmitStatus() != null && record.getSubmitStatus() == 1) {
            throw BizException.of("已交卷，不能再修改答案");
        }

        // 越卷防护：题目身份是 (type, subjectId)——五张题库表 id 各自自增，单选 id=1 与简答 id=1 是两道不同的题
        ExamInnerDTO exam = examGateway.get(record.getExaminationId());
        List<ExamInnerDTO.SubjectLink> candidates = exam == null || exam.getSubjects() == null ? List.of()
                : exam.getSubjects().stream()
                        .filter(s -> Objects.equals(s.getId(), req.getSubjectId()))
                        .toList();
        if (candidates.isEmpty()) {
            throw BizException.of("该题目不属于本试卷");
        }
        ExamInnerDTO.SubjectLink link;
        if (req.getType() != null) {
            link = candidates.stream()
                    .filter(s -> Objects.equals(s.getType() == null ? 0 : s.getType(), req.getType()))
                    .findFirst().orElse(null);
            if (link == null) {
                int expectType = candidates.get(0).getType() == null ? 0 : candidates.get(0).getType();
                throw BizException.of("题型与卷面不一致（本题应为 " + QuestionVO.typeName(expectType) + "）");
            }
        } else if (candidates.size() == 1) {
            link = candidates.get(0);
        } else {
            throw BizException.of("请传入题型 type（本卷存在不同题型同号题目）");
        }
        // 题型以卷面为准：前端传错 type 不能另开一行，否则同一题会被判两次
        int canonicalType = link.getType() == null ? 0 : link.getType();
        // R3 超时/到截止防护：一旦超过「考试时长」或「试卷截止时间」，立即自动收卷并拒绝继续改答案
        if (isExpired(record, exam, LocalDateTime.now())) {
            autoSubmitService.submitOne(record.getId());
            throw BizException.of("已超过考试时长或截止时间，系统已自动交卷，不能再修改答案");
        }
        // 答案的身份是 (答卷, 题型, 题目)
        ExamAnswer answer = answerMapper.selectOne(new LambdaQueryWrapper<ExamAnswer>()
                .eq(ExamAnswer::getExamRecordId, req.getRecordId())
                .eq(ExamAnswer::getSubjectId, req.getSubjectId())
                .eq(ExamAnswer::getType, canonicalType)
                .orderByAsc(ExamAnswer::getId)
                .last("limit 1"));
        if (answer == null) {
            answer = new ExamAnswer();
            answer.setExamRecordId(req.getRecordId());
            answer.setSubjectId(req.getSubjectId());
            answer.setType(canonicalType);
            answer.setAnswerType(0);
            answer.setScore(0);
            answer.setMarkStatus(0);
            answer.setStartTime(LocalDateTime.now());
            fillAudit(answer);
            answer.setAnswer(req.getAnswer());
            boolean inserted = false;
            try {
                answerMapper.insert(answer);
                inserted = true;
            } catch (DuplicateKeyException e) {
                // 并发首写：另一请求先插了同一 (答卷, 题型, 题目) 行（唯一键 uk_record_sub_type 兜底）→ 重查后走更新（最后写入者赢）
                answer = answerMapper.selectOne(new LambdaQueryWrapper<ExamAnswer>()
                        .eq(ExamAnswer::getExamRecordId, req.getRecordId())
                        .eq(ExamAnswer::getSubjectId, req.getSubjectId())
                        .eq(ExamAnswer::getType, canonicalType)
                        .orderByAsc(ExamAnswer::getId)
                        .last("limit 1"));
                if (answer == null) {
                    throw BizException.of("保存冲突，请稍后重试");
                }
            }
            if (inserted) {
                return;
            }
        }
        answer.setType(canonicalType);
        answer.setAnswer(req.getAnswer());
        answer.setEndTime(LocalDateTime.now());
        answerMapper.updateById(answer);
    }

    /** 交卷判分（学生主动交卷） */
    @Transactional(rollbackFor = Exception.class)
    public SubmitResultVO submit(Long recordId) {
        ExamExaminationRecord record = requireOwnRecord(recordId);

        // 幂等守卫：用"条件更新"抢交卷权。并发两个请求只有一个能把 submit_status 从 0 改成 1，
        // 另一个更新到 0 行、直接被拒，避免同一份卷子被判两次（以后接 MQ 写错题本时这点尤其重要）。
        if (!grabbedSubmit(recordId)) {
            throw BizException.of("该答卷已交卷");
        }
        record.setSubmitStatus(1);
        SubmitResultVO vo = gradeAndFinalize(recordId, record);
        // R5：成绩按「试卷×班级」发布，学生交卷时成绩尚未发布 → 交卷响应不回传分数、对错数、逐题得分与正确答案
        // （只保留 recordId / totalScore / pendingManual；成绩与复盘由 R5-3 教师「发布成绩」后再开放）
        if (vo != null) {
            vo.setScore(null);
            vo.setCorrectNumber(null);
            vo.setInCorrectNumber(null);
            vo.setDetails(List.of());
        }
        return vo;
    }

    /**
     * R3 自动收卷（系统，按截止时间）：不校验归属；已交卷返回 false（幂等）。
     * 事务由调用方 AutoSubmitService（REQUIRES_NEW）开启，保证"因次数上限被拒"时收卷结果不回滚。
     */
    public boolean submitBySystem(Long recordId) {
        if (recordId == null) {
            return false;
        }
        if (!grabbedSubmit(recordId)) {
            return false;
        }
        gradeAndFinalize(recordId, null);
        return true;
    }

    /** 抢交卷权：submit_status 0 → 1 的条件更新，只有一个请求能拿到 */
    private boolean grabbedSubmit(Long recordId) {
        int grabbed = recordMapper.update(null, new LambdaUpdateWrapper<ExamExaminationRecord>()
                .eq(ExamExaminationRecord::getId, recordId)
                .eq(ExamExaminationRecord::getSubmitStatus, 0)
                .set(ExamExaminationRecord::getSubmitStatus, 1));
        return grabbed > 0;
    }

    /** 判分并落库（调用前 submit_status 已被置 1） */
    private SubmitResultVO gradeAndFinalize(Long recordId, ExamExaminationRecord recordOrNull) {
        ExamExaminationRecord record = recordOrNull != null ? recordOrNull : recordMapper.selectById(recordId);
        if (record == null) {
            return null;
        }
        record.setSubmitStatus(1);

        ExamInnerDTO exam = examGateway.get(record.getExaminationId());

        // 防御性去重：同一 (题型, 题目) 只认第一行（历史脏数据里可能存在重复行）
        List<ExamAnswer> raw = answerMapper.selectList(new LambdaQueryWrapper<ExamAnswer>()
                .eq(ExamAnswer::getExamRecordId, recordId));
        Map<String, ExamAnswer> bySubject = new LinkedHashMap<>();
        for (ExamAnswer a : raw) {
            bySubject.putIfAbsent(answerKey(a.getType(), a.getSubjectId()), a);
        }
        List<ExamAnswer> answers = new ArrayList<>(bySubject.values());

        // 题型以卷面为准，不信任答案行里存的 type
        Map<String, Integer> typeOf = new HashMap<>();
        if (exam != null && exam.getSubjects() != null) {
            for (ExamInnerDTO.SubjectLink l : exam.getSubjects()) {
                int t = l.getType() == null ? 0 : l.getType();
                typeOf.put(answerKey(t, l.getId()), t);
            }
        }

        int totalScore = 0;
        int objectiveScore = 0;
        int correct = 0;
        int incorrect = 0;
        int pending = 0;
        // R5-2：grade_mode=1（AI 辅助）时主观题交卷后走异步 AI 评分
        boolean aiEnabled = exam != null && exam.getGradeMode() != null && exam.getGradeMode() == 1;
        List<Long> aiTaskIds = new ArrayList<>();
        List<SubmitResultVO.Detail> details = new ArrayList<>();

        for (ExamAnswer a : answers) {
            int typeOfAnswer = a.getType() == null ? 0 : a.getType();
            int type = typeOf.getOrDefault(answerKey(typeOfAnswer, a.getSubjectId()), typeOfAnswer);
            a.setType(type);
            QuestionVO q = questionGateway.get(type, a.getSubjectId());
            int fullScore = q == null || q.getScore() == null ? 5 : q.getScore();
            SubmitResultVO.Detail d = new SubmitResultVO.Detail();
            d.setSubjectId(a.getSubjectId());
            d.setType(type);
            d.setTypeName(QuestionVO.typeName(type));
            d.setSubjectName(q == null ? null : q.getSubjectName());
            d.setAnswer(a.getAnswer());
            d.setRightAnswer(q == null ? null : q.getAnswer());
            d.setFullScore(fullScore);

            if (type == QuestionType.SHORT_ANSWER) {
                boolean blank = a.getAnswer() == null || a.getAnswer().isBlank();
                a.setScore(0);
                if (blank) {
                    // 未作答直接 0 分，不进批阅队列
                    a.setMarkStatus(1);
                    a.setGradeStatus(GRADE_FINAL);
                    d.setScore(0);
                    d.setMarkStatus(1);
                    d.setCorrect(false);
                } else {
                    // 主观题进批阅队列，暂不计分
                    a.setMarkStatus(0);
                    pending++;
                    // R5-2：AI 辅助 → 评分中（建任务发 MQ）；人工阅 → 待评分（等教师 R5-3）
                    a.setGradeStatus(aiEnabled ? GRADE_AI_RUNNING : GRADE_PENDING);
                    d.setScore(0);
                    d.setMarkStatus(0);
                    d.setCorrect(null);
                    if (aiEnabled) {
                        Long taskId = createScoreTask(a, record);
                        if (taskId != null) {
                            aiTaskIds.add(taskId);
                        }
                    }
                }
            } else {
                boolean ok = isCorrect(type, a.getAnswer(), q == null ? null : q.getAnswer());
                a.setScore(ok ? fullScore : 0);
                a.setMarkStatus(1);
                a.setGradeStatus(GRADE_FINAL);
                totalScore += ok ? fullScore : 0;
                objectiveScore += ok ? fullScore : 0;
                if (ok) {
                    correct++;
                } else {
                    incorrect++;
                }
                d.setScore(ok ? fullScore : 0);
                d.setMarkStatus(1);
                d.setCorrect(ok);
            }
            a.setEndTime(LocalDateTime.now());
            answerMapper.updateById(a);
            details.add(d);
        }

        record.setScore(totalScore);
        record.setObjectiveScore(objectiveScore);
        record.setSubjectiveScore(0);
        record.setGradingStatus(pending > 0 ? 1 : 0);
        record.setCorrectNumber(correct);
        record.setInCorrectNumber(incorrect);
        record.setSubmitStatus(1);
        record.setEndTime(LocalDateTime.now());
        recordMapper.updateById(record);

        // R5-2：事务提交后再投递 AI 评分消息（MQ 挂了也不影响交卷，任务留在待投递由补偿任务重发）
        scoreAiService.dispatchAfterCommit(aiTaskIds);

        SubmitResultVO vo = new SubmitResultVO();
        vo.setRecordId(recordId);
        vo.setScore(totalScore);
        vo.setTotalScore(exam == null || exam.getTotalScore() == null ? totalScore : exam.getTotalScore());
        vo.setCorrectNumber(correct);
        vo.setInCorrectNumber(incorrect);
        vo.setPendingManual(pending);
        vo.setDetails(details);
        return vo;
    }

    public List<RecordVO> myRecords() {
        Long userId = UserContext.userId();
        List<ExamExaminationRecord> records = recordMapper.selectList(
                new LambdaQueryWrapper<ExamExaminationRecord>()
                        .eq(ExamExaminationRecord::getUserId, userId)
                        .orderByDesc(ExamExaminationRecord::getId));
        List<RecordVO> out = new ArrayList<>(myRecordsWithRelease(records));
        // 缺考合成：所在班级已发布成绩 + 考试已截止 + 自己没有任何已交卷记录 → 补一条「缺考」占位
        Set<Long> submittedExamIds = records.stream()
                .filter(r -> r.getSubmitStatus() != null && r.getSubmitStatus() == 1)
                .map(ExamExaminationRecord::getExaminationId)
                .collect(java.util.stream.Collectors.toSet());
        LocalDateTime now = LocalDateTime.now();
        Set<Long> added = new HashSet<>();
        for (ScoreConsoleBindingDTO b : examGateway.studentReleased(userId)) {
            if (b.getExamId() == null || submittedExamIds.contains(b.getExamId()) || added.contains(b.getExamId())) {
                continue;
            }
            if (b.getEndTime() == null || now.isBefore(b.getEndTime())) {
                continue;
            }
            RecordVO vo = new RecordVO();
            vo.setUserId(userId);
            vo.setExamId(b.getExamId());
            vo.setCourseId(b.getCourseId());
            vo.setExamName(b.getExamName());
            vo.setSubmitStatus(0);
            vo.setScoreReleased(true);
            vo.setAbsent(true);
            vo.setEndTime(b.getEndTime());
            out.add(vo);
            added.add(b.getExamId());
        }
        return out;
    }

    /**
     * R5-3：我的成绩列表只返回「已发布」的答卷 —— 未发布的卷整条不出现（不再返回待发布占位）。
     * 已发布的保留完整分数与对错数。
     */
    private List<RecordVO> myRecordsWithRelease(List<ExamExaminationRecord> records) {
        List<RecordVO> vos = toRecordVOs(records);
        Long userId = UserContext.userId();
        Map<Long, Boolean> releasedCache = new HashMap<>();
        List<RecordVO> out = new ArrayList<>();
        for (RecordVO vo : vos) {
            boolean released = releasedCache.computeIfAbsent(vo.getExamId(),
                    id -> examGateway.scoreReleased(id, userId));
            if (!released) {
                continue;
            }
            vo.setScoreReleased(true);
            out.add(vo);
        }
        return out;
    }

    /** 记录列表 → 视图（补试卷名与总分）；试卷信息由 kxm-exam 批量提供，避免 N+1 */
    private List<RecordVO> toRecordVOs(List<ExamExaminationRecord> records) {
        if (records == null || records.isEmpty()) {
            return List.of();
        }
        Map<Long, ExamInnerDTO> exams = examGateway.batch(
                records.stream().map(ExamExaminationRecord::getExaminationId).toList());
        List<RecordVO> list = new ArrayList<>();
        for (ExamExaminationRecord r : records) {
            ExamInnerDTO e = exams.get(r.getExaminationId());
            RecordVO vo = new RecordVO();
            vo.setRecordId(r.getId());
            vo.setUserId(r.getUserId());
            vo.setExamId(r.getExaminationId());
            vo.setCourseId(e == null ? null : e.getCourseId());
            vo.setExamName(e == null ? "已删除的试卷" : e.getExaminationName());
            vo.setScore(r.getScore());
            vo.setTotalScore(e == null ? null : e.getTotalScore());
            vo.setCorrectNumber(r.getCorrectNumber());
            vo.setInCorrectNumber(r.getInCorrectNumber());
            vo.setSubmitStatus(r.getSubmitStatus());
            vo.setStartTime(r.getStartTime());
            vo.setEndTime(r.getEndTime());
            list.add(vo);
        }
        return list;
    }

    /** 成绩管理：教师/管理员分页查看全部交卷记录（可按试卷 + 班级过滤） */
    public PageResult<RecordVO> pageAllRecords(long pageNum, long pageSize, Long examId, Long classId) {
        // 队列只列已交卷的答卷；截止后仍未交卷的成员统一在缺考名单里展示，避免同一个人既「作答中」又「缺考」
        LambdaQueryWrapper<ExamExaminationRecord> w = new LambdaQueryWrapper<>();
        w.eq(ExamExaminationRecord::getSubmitStatus, 1);
        if (examId != null) {
            w.eq(ExamExaminationRecord::getExaminationId, examId);
        }
        if (classId != null) {
            LoginUser user = UserContext.require();
            List<ScoreConsoleBindingDTO> binds = examGateway.scoreConsole(user.getUserId(), isAdmin(user));
            ScoreConsoleBindingDTO binding = binds == null ? null : binds.stream()
                    .filter(b -> Objects.equals(b.getClassId(), classId)
                            && (examId == null || Objects.equals(b.getExamId(), examId)))
                    .findFirst().orElse(null);
            if (binding == null) {
                return PageResult.of(0, List.of(), pageNum, pageSize);
            }
            List<Long> members = binding.getMemberUserIds() == null ? List.of() : binding.getMemberUserIds();
            if (members.isEmpty()) {
                return PageResult.of(0, List.of(), pageNum, pageSize);
            }
            w.in(ExamExaminationRecord::getUserId, members);
        }
        Page<ExamExaminationRecord> page = new Page<>(pageNum, pageSize);
        w.orderByDesc(ExamExaminationRecord::getId);
        Page<ExamExaminationRecord> r = recordMapper.selectPage(page, w);
        List<RecordVO> vos = toRecordVOs(r.getRecords());
        if (!vos.isEmpty()) {
            List<Long> recordIds = r.getRecords().stream().map(ExamExaminationRecord::getId).toList();
            List<ExamAnswer> pending = answerMapper.selectList(new LambdaQueryWrapper<ExamAnswer>()
                    .in(ExamAnswer::getExamRecordId, recordIds)
                    .eq(ExamAnswer::getType, 1)
                    .and(q -> q.isNull(ExamAnswer::getGradeStatus).or().ne(ExamAnswer::getGradeStatus, 3)));
            Map<Long, Integer> pendingMap = new HashMap<>();
            for (ExamAnswer a : pending) {
                if (a.getAnswer() != null && !a.getAnswer().trim().isEmpty()) {
                    pendingMap.merge(a.getExamRecordId(), 1, Integer::sum);
                }
            }
            for (RecordVO vo : vos) {
                vo.setPendingReviewCount(pendingMap.getOrDefault(vo.getRecordId(), 0));
            }
        }
        return PageResult.of(r.getTotal(), vos, r.getCurrent(), r.getSize());
    }

    /** 答卷复盘：学生看自己的；教师可看任意（服务层兜底，防止绕过 controller 注解） */
    public RecordDetailVO recordDetail(Long recordId) {
        ExamExaminationRecord record = recordMapper.selectById(recordId);
        if (record == null) {
            throw BizException.of("答卷不存在");
        }
        boolean isTeacher = UserContext.require().getRoles() != null
                && UserContext.require().getRoles().stream().anyMatch(r -> r.contains("teacher") || r.contains("admin"));
        if (!isTeacher && !Objects.equals(record.getUserId(), UserContext.userId())) {
            throw BizException.forbidden("只能查看自己的答卷");
        }

        ExamInnerDTO exam = examGateway.get(record.getExaminationId());
        List<ExamAnswer> answers = answerMapper.selectList(new LambdaQueryWrapper<ExamAnswer>()
                .eq(ExamAnswer::getExamRecordId, recordId));

        List<SubmitResultVO.Detail> details = new ArrayList<>();
        for (ExamAnswer a : answers) {
            QuestionVO q = questionGateway.get(a.getType() == null ? 0 : a.getType(), a.getSubjectId());
            SubmitResultVO.Detail d = new SubmitResultVO.Detail();
            d.setAnswerId(a.getId());
            d.setSubjectId(a.getSubjectId());
            d.setType(a.getType());
            d.setTypeName(QuestionVO.typeName(a.getType()));
            d.setSubjectName(q == null ? null : q.getSubjectName());
            d.setAnswer(a.getAnswer());
            d.setRightAnswer(q == null ? null : q.getAnswer());
            d.setScore(a.getScore());
            d.setFullScore(q == null || q.getScore() == null ? 5 : q.getScore());
            d.setMarkStatus(a.getMarkStatus());
            d.setCorrect(a.getMarkStatus() != null && a.getMarkStatus() == 1
                    ? Objects.equals(a.getScore(), d.getFullScore()) : null);
            // R5-3：AI 建议分/评语仅教师可见；教师评语学生发布后可见
            if (isTeacher) {
                d.setAiScore(a.getAiScore());
                d.setAiDimensions(a.getAiDimensions());
                d.setAiComment(a.getAiComment());
                d.setAiSuggestion(a.getAiSuggestion());
                d.setGradeStatus(a.getGradeStatus());
            }
            d.setTeacherScore(a.getTeacherScore());
            d.setTeacherComment(a.getTeacherComment());
            details.add(d);
        }

        RecordDetailVO vo = new RecordDetailVO();
        vo.setRecordId(recordId);
        vo.setExamId(record.getExaminationId());
        vo.setCourseId(exam == null ? null : exam.getCourseId());
        vo.setExamName(exam == null ? "" : exam.getExaminationName());
        vo.setScore(record.getScore());
        vo.setTotalScore(exam == null ? null : exam.getTotalScore());
        vo.setCorrectNumber(record.getCorrectNumber());
        vo.setInCorrectNumber(record.getInCorrectNumber());
        vo.setSubmitStatus(record.getSubmitStatus());
        vo.setStartTime(record.getStartTime());
        vo.setEndTime(record.getEndTime());
        vo.setAnswers(details);

        // R5：学生看自己的答卷且成绩未发布 → 隐藏分数、正确答案与对错（自己的作答内容保留）
        if (!isTeacher) {
            boolean released = examGateway.scoreReleased(record.getExaminationId(), record.getUserId());
            vo.setScoreReleased(released);
            if (!released) {
                vo.setScore(null);
                vo.setCorrectNumber(null);
                vo.setInCorrectNumber(null);
                for (SubmitResultVO.Detail d : details) {
                    d.setRightAnswer(null);
                    d.setScore(null);
                    d.setCorrect(null);
                    d.setMarkStatus(null);
                    d.setAiScore(null);
                    d.setAiDimensions(null);
                    d.setAiComment(null);
                    d.setAiSuggestion(null);
                    d.setGradeStatus(null);
                    d.setTeacherScore(null);
                    d.setTeacherComment(null);
                }
            }
            // 学生端任何时候都看不到 AI 建议分/评语（仅教师可见）
            for (SubmitResultVO.Detail d : details) {
                d.setAiScore(null);
                d.setAiDimensions(null);
                d.setAiComment(null);
                d.setAiSuggestion(null);
                d.setGradeStatus(null);
            }
        }
        return vo;
    }

    // ------------------------------------------------------------ A4 学情诊断

    /**
     * 学习诊断：当前课程最近一次已发布考试 → 后端算事实 → 调 AI 解释。
     * 只读本人已发布数据：myRecords() 已过滤未发布，recordDetail 内也会校验本人；
     * 身份从 token/网关头取，不接受前端传 studentId。
     */
    public DiagnosisVO diagnosis(Long courseId) {
        return diagnosis(courseId, null, true);
    }

    /**
     * A4 学情诊断入口。
     * withAi=false 时只返回后端算好的成绩事实与薄弱题（打开学情页首屏用，毫秒级、不占本机模型）；
     * withAi=true 保持旧口径：顺带让模型生成整体解释（兼容验收脚本/旧调用方）。
     */
    public DiagnosisVO diagnosis(Long courseId, boolean withAi) {
        return diagnosis(courseId, null, withAi);
    }

    /** 指定 recordId 时诊断该份已发布答卷；为空默认最近一次。 */
    public DiagnosisVO diagnosis(Long courseId, Long recordId, boolean withAi) {
        DiagnosisContext ctx = buildDiagnosisContext(courseId, recordId);
        DiagnosisVO vo = ctx.vo;
        if (!Boolean.TRUE.equals(vo.getHasData())) {
            return vo;
        }
        if (!withAi) {
            return vo;
        }
        Map<String, Object> facts = buildDiagnosisFacts(ctx, null);
        try {
            JsonNode resp = scoreAiClient.diagnose(Map.of(
                    "course_id", courseId, "question", "", "facts", facts));
            if (resp.path("code").asInt(-1) != 200) {
                log.warn("A4 学情诊断 AI 返回非 200 courseId={} recordId={} resp={}",
                        courseId, ctx.detail.getRecordId(), resp.path("msg").asText(""));
                vo.setAiMessage("AI 分析暂时不可用，先按上面的成绩依据复习，稍后可点「重新分析」再试。");
                return vo;
            }
            JsonNode data = resp.path("data");
            vo.setAiAvailable(true);
            vo.setAiSummary(data.path("summary").asText(""));
            vo.setProvider(textOrNull(data, "provider"));
            vo.setModel(textOrNull(data, "model"));
            vo.setDegraded(data.hasNonNull("degraded") ? data.path("degraded").asBoolean(false) : null);
            vo.setFallbackTo(textOrNull(data, "fallback_to"));
            vo.setCourseCitations(parseCourseCitations(data));
        } catch (Exception e) {
            // 模型挂了不拖垮成绩事实：学生仍能看到分数与薄弱题
            log.warn("A4 学情诊断 AI 调用失败 courseId={} recordId={}：{}",
                    courseId, ctx.detail.getRecordId(), e.getMessage());
            vo.setAiMessage("AI 分析暂时不可用，先按上面的成绩依据复习，稍后可点「重新分析」再试。");
        }
        return vo;
    }

    /**
     * A4 错题追问 / 整体分析：只读本人最近一次已发布考试成绩事实，针对某道题或整体回答。
     * questionNo 为空表示整体分析；非空时把这道题的题干、你的答案、正确答案、得分、老师评语作为事实交给模型。
     */
    public DiagnosisAskVO askDiagnosis(DiagnosisAskRequest req) {
        if (req == null || req.getCourseId() == null) {
            throw BizException.badRequest("缺少课程 id");
        }
        String question = req.getQuestion() == null ? "" : req.getQuestion().trim();
        if (question.length() > 500) {
            throw BizException.badRequest("一次最多问 500 字，请精简一下问题");
        }
        DiagnosisContext ctx = buildDiagnosisContext(req.getCourseId(), req.getRecordId());
        if (!Boolean.TRUE.equals(ctx.vo.getHasData())) {
            throw BizException.badRequest(ctx.vo.getMessage() == null
                    ? "这门课还没有可分析的已发布考试成绩" : ctx.vo.getMessage());
        }
        DiagnosisVO.WeakQuestion focus = null;
        if (req.getQuestionNo() != null) {
            for (DiagnosisVO.WeakQuestion w : ctx.allQuestions) {
                if (Objects.equals(w.getQuestionNo(), req.getQuestionNo())) {
                    focus = w;
                    break;
                }
            }
            if (focus == null) {
                throw BizException.badRequest("这次考试里找不到这道题");
            }
        }
        if (question.isEmpty()) {
            question = focus != null
                    ? "这道题为什么错？帮我分析一下。"
                    : "请整体分析我这次已发布考试：先概述整体表现，再指出最需要补的薄弱点，并给出 2-3 条复习建议。";
        }
        Map<String, Object> facts = buildDiagnosisFacts(ctx, focus);
        List<Map<String, String>> history = new ArrayList<>();
        if (req.getHistory() != null) {
            for (DiagnosisAskRequest.HistoryMessage h : req.getHistory()) {
                if (h == null) continue;
                String role = h.getRole() == null ? "" : h.getRole().trim();
                String content = h.getContent() == null ? "" : h.getContent().trim();
                if (("user".equals(role) || "assistant".equals(role)) && !content.isEmpty()) {
                    history.add(Map.of("role", role, "content", truncateText(content, 1500)));
                }
            }
            if (history.size() > 8) {
                history = new ArrayList<>(history.subList(history.size() - 8, history.size()));
            }
        }
        List<String> docIds = new ArrayList<>();
        if (req.getDocIds() != null) {
            for (String d : req.getDocIds()) {
                if (d != null && !d.isBlank() && !docIds.contains(d.trim())) {
                    docIds.add(d.trim());
                }
            }
        }
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("course_id", req.getCourseId());
        body.put("question", question);
        body.put("facts", facts);
        body.put("history", history);
        body.put("doc_ids", docIds);
        try {
            JsonNode resp = scoreAiClient.diagnose(body);
            if (resp.path("code").asInt(-1) != 200) {
                log.warn("A4 学情追问 AI 返回非 200 courseId={} questionNo={} resp={}",
                        req.getCourseId(), req.getQuestionNo(), resp.path("msg").asText(""));
                throw BizException.of("小喵暂时没能分析这道题，请稍后再试。");
            }
            JsonNode data = resp.path("data");
            DiagnosisAskVO out = new DiagnosisAskVO();
            out.setAnswer(data.path("summary").asText(""));
            out.setCourseCitations(parseCourseCitations(data));
            out.setProvider(textOrNull(data, "provider"));
            out.setModel(textOrNull(data, "model"));
            out.setDegraded(data.hasNonNull("degraded") ? data.path("degraded").asBoolean(false) : null);
            out.setFallbackTo(textOrNull(data, "fallback_to"));
            return out;
        } catch (BizException e) {
            throw e;
        } catch (Exception e) {
            log.warn("A4 学情追问 AI 调用失败 courseId={} questionNo={}：{}",
                    req.getCourseId(), req.getQuestionNo(), e.getMessage());
            throw BizException.of("小喵暂时没能回答，请稍后再试。");
        }
    }

    private static class DiagnosisContext {
        DiagnosisVO vo;
        RecordDetailVO detail;
        List<DiagnosisVO.WeakQuestion> allQuestions;
    }

    private DiagnosisContext buildDiagnosisContext(Long courseId) {
        return buildDiagnosisContext(courseId, null);
    }

    private DiagnosisContext buildDiagnosisContext(Long courseId, Long recordId) {
        if (courseId == null) {
            throw BizException.badRequest("缺少课程 id");
        }
        DiagnosisVO vo = new DiagnosisVO();
        vo.setCourseId(courseId);
        vo.setWeakTop3(new ArrayList<>());
        vo.setCourseCitations(new ArrayList<>());
        vo.setAiAvailable(false);
        vo.setAvailableExams(new ArrayList<>());
        DiagnosisContext ctx = new DiagnosisContext();
        ctx.vo = vo;
        ctx.allQuestions = new ArrayList<>();

        // myRecords 只含本人且成绩已发布，按答卷 id 倒序；先列出本课程所有可选考试
        List<RecordVO> released = myRecords().stream()
                .filter(r -> Objects.equals(r.getCourseId(), courseId))
                .toList();
        List<DiagnosisExamVO> exams = new ArrayList<>();
        for (RecordVO r : released) {
            DiagnosisExamVO e = new DiagnosisExamVO();
            e.setRecordId(r.getRecordId());
            e.setExamId(r.getExamId());
            e.setExamName(r.getExamName());
            e.setScore(r.getScore());
            e.setTotalScore(r.getTotalScore());
            e.setSubmittedAt(r.getEndTime() != null ? r.getEndTime() : r.getStartTime());
            exams.add(e);
        }
        vo.setAvailableExams(exams);
        if (released.isEmpty()) {
            vo.setHasData(false);
            vo.setMessage("这门课还没有已发布的考试成绩，先完成一次考试并等老师发布成绩，再来做学习诊断。");
            return ctx;
        }

        RecordVO chosen = null;
        if (recordId == null) {
            chosen = released.get(0);
        } else {
            for (RecordVO r : released) {
                if (Objects.equals(r.getRecordId(), recordId)) {
                    chosen = r;
                    break;
                }
            }
            if (chosen == null) {
                throw BizException.badRequest("找不到这次已发布的考试记录，可能成绩尚未发布或不是本人的答卷");
            }
        }
        RecordDetailVO detail = recordDetail(chosen.getRecordId());
        if (Boolean.FALSE.equals(detail.getScoreReleased())) {
            vo.setHasData(false);
            vo.setMessage("这次考试的成绩还没有发布，发布后再来看学习诊断。");
            return ctx;
        }
        ctx.detail = detail;

        vo.setHasData(true);
        vo.setRecordId(detail.getRecordId());
        vo.setExamId(detail.getExamId());
        vo.setExamName(detail.getExamName());
        vo.setScore(detail.getScore());
        vo.setTotalScore(detail.getTotalScore());
        vo.setSubmittedAt(detail.getEndTime());
        int total = detail.getTotalScore() == null ? 0 : detail.getTotalScore();
        int got = detail.getScore() == null ? 0 : detail.getScore();
        vo.setScoreRate(total > 0 ? (int) Math.round(got * 100.0 / total) : 0);

        List<SubmitResultVO.Detail> answers = new ArrayList<>(detail.getAnswers() == null ? List.of() : detail.getAnswers());
        // 按卷面题目顺序编号（recordDetail 按答案行 id 返回，主观题可能排在前面，不能直接当题号）
        ExamInnerDTO exam = examGateway.get(detail.getExamId());
        if (exam != null && exam.getSubjects() != null && !exam.getSubjects().isEmpty()) {
            Map<String, Integer> order = new HashMap<>();
            for (int i = 0; i < exam.getSubjects().size(); i++) {
                ExamInnerDTO.SubjectLink link = exam.getSubjects().get(i);
                order.put(questionKey(link.getType(), link.getId()), i);
            }
            answers.sort(Comparator.comparingInt(d -> order.getOrDefault(questionKey(d.getType(), d.getSubjectId()), Integer.MAX_VALUE)));
        }
        List<DiagnosisVO.WeakQuestion> allWeak = new ArrayList<>();
        int fullCount = 0;
        int lostCount = 0;
        for (int i = 0; i < answers.size(); i++) {
            SubmitResultVO.Detail d = answers.get(i);
            int full = d.getFullScore() == null || d.getFullScore() <= 0 ? 0 : d.getFullScore();
            int rawScore = d.getScore() == null ? 0 : d.getScore();
            int score = full > 0 ? Math.max(0, Math.min(full, rawScore)) : rawScore;
            int rate = full > 0 ? (int) Math.round(score * 100.0 / full) : 0;
            int lost = Math.max(0, full - score);

            DiagnosisVO.WeakQuestion w = new DiagnosisVO.WeakQuestion();
            w.setQuestionNo(i + 1);
            w.setSubjectId(d.getSubjectId());
            w.setType(d.getType());
            w.setTypeName(d.getTypeName());
            // 题干在题库里是富文本（<p>…</p>），诊断卡按纯文本展示，避免把 HTML 标签露给学生
            w.setSubjectName(cleanPlain(d.getSubjectName()));
            w.setStudentAnswer(d.getAnswer());
            w.setRightAnswer(d.getRightAnswer());
            w.setScore(d.getScore());
            w.setFullScore(d.getFullScore());
            w.setScoreRate(rate);
            w.setLostScore(lost);
            w.setTeacherComment(d.getTeacherComment());
            ctx.allQuestions.add(w);
            if (full > 0) {
                if (score >= full) {
                    fullCount++;
                } else {
                    lostCount++;
                }
            }
            if (full > 0 && rate < WEAK_RATE_THRESHOLD && lost > 0) {
                allWeak.add(w);
            }
        }
        // 学情口径按答卷逐题统计：满分题算答对，未满分题（含主观题部分得分）算失分题，
        // 避免沿用只统计客观题的 correctNumber/inCorrectNumber 出现「91 分但失分题 0 道」。
        vo.setCorrectNumber(fullCount);
        vo.setInCorrectNumber(lostCount);
        // 薄弱题：得分率 < 60%，按失分从高到低，其次得分率更低者优先，取 Top3
        allWeak.sort((a, b) -> {
            int c = Integer.compare(b.getLostScore() == null ? 0 : b.getLostScore(),
                    a.getLostScore() == null ? 0 : a.getLostScore());
            if (c != 0) {
                return c;
            }
            return Integer.compare(a.getScoreRate() == null ? 100 : a.getScoreRate(),
                    b.getScoreRate() == null ? 100 : b.getScoreRate());
        });
        List<DiagnosisVO.WeakQuestion> top = allWeak.size() <= WEAK_TOP_N ? allWeak : allWeak.subList(0, WEAK_TOP_N);
        vo.setWeakTop3(new ArrayList<>(top));
        return ctx;
    }

    private Map<String, Object> buildDiagnosisFacts(DiagnosisContext ctx, DiagnosisVO.WeakQuestion focus) {
        DiagnosisVO vo = ctx.vo;
        RecordDetailVO detail = ctx.detail;
        int total = vo.getTotalScore() == null ? 0 : vo.getTotalScore();
        int got = vo.getScore() == null ? 0 : vo.getScore();
        Map<String, Object> facts = new LinkedHashMap<>();
        facts.put("exam_name", detail.getExamName());
        facts.put("score", got);
        facts.put("total_score", total);
        facts.put("score_rate_pct", vo.getScoreRate());
        facts.put("correct_number", vo.getCorrectNumber());
        facts.put("incorrect_number", vo.getInCorrectNumber());
        facts.put("question_count", ctx.allQuestions.size());
        facts.put("submitted_at", detail.getEndTime() == null ? null : detail.getEndTime().toString());
        List<Map<String, Object>> weakFacts = new ArrayList<>();
        for (DiagnosisVO.WeakQuestion w : vo.getWeakTop3()) {
            Map<String, Object> wf = new LinkedHashMap<>();
            wf.put("question_no", w.getQuestionNo());
            wf.put("type", w.getTypeName());
            // 只给模型做题所需的最小事实：题干与评语截断，避免长 prompt 拖慢本机模型
            wf.put("subject_name", truncateText(w.getSubjectName(), 160));
            wf.put("score", w.getScore());
            wf.put("full_score", w.getFullScore());
            wf.put("score_rate_pct", w.getScoreRate());
            wf.put("lost_score", w.getLostScore());
            wf.put("teacher_comment", truncateText(cleanPlain(w.getTeacherComment()), 120));
            weakFacts.add(wf);
        }
        facts.put("weak_top3", weakFacts);
        if (focus != null) {
            Map<String, Object> fq = new LinkedHashMap<>();
            fq.put("question_no", focus.getQuestionNo());
            fq.put("type", focus.getTypeName());
            fq.put("subject_name", truncateText(focus.getSubjectName(), 500));
            fq.put("student_answer", truncateText(cleanPlain(focus.getStudentAnswer()), 500));
            fq.put("right_answer", truncateText(cleanPlain(focus.getRightAnswer()), 500));
            String optionsText = loadQuestionOptionsText(focus);
            if (!optionsText.isEmpty()) {
                fq.put("options", truncateText(optionsText, 600));
            }
            fq.put("score", focus.getScore());
            fq.put("full_score", focus.getFullScore());
            fq.put("score_rate_pct", focus.getScoreRate());
            fq.put("lost_score", focus.getLostScore());
            fq.put("teacher_comment", truncateText(cleanPlain(focus.getTeacherComment()), 300));
            facts.put("focus_question", fq);
        }
        return facts;
    }

    /** 追问时把题目选项（如 A. 冒泡排序；B. 快速排序）一并交给模型，避免模型猜错选项内容。 */
    private String loadQuestionOptionsText(DiagnosisVO.WeakQuestion focus) {
        if (focus == null || focus.getSubjectId() == null) {
            return "";
        }
        try {
            QuestionVO q = questionGateway.get(focus.getType() == null ? 0 : focus.getType(), focus.getSubjectId());
            if (q == null || q.getOptions() == null || q.getOptions().isEmpty()) {
                return "";
            }
            StringBuilder sb = new StringBuilder();
            for (QuestionVO.OptionVO opt : q.getOptions()) {
                if (opt == null) {
                    continue;
                }
                String name = cleanPlain(opt.getOptionName());
                String content = cleanPlain(opt.getOptionContent());
                if (name.isEmpty() && content.isEmpty()) {
                    continue;
                }
                if (sb.length() > 0) {
                    sb.append("；");
                }
                sb.append(name).append(". ").append(content);
            }
            return sb.toString();
        } catch (Exception ignored) {
            return "";
        }
    }

    private static List<DiagnosisVO.CourseCitation> parseCourseCitations(JsonNode data) {
        List<DiagnosisVO.CourseCitation> cits = new ArrayList<>();
        JsonNode arr = data.path("course_citations");
        if (arr.isArray()) {
            for (JsonNode c : arr) {
                DiagnosisVO.CourseCitation cc = new DiagnosisVO.CourseCitation();
                cc.setIndex(c.path("index").asInt(0));
                cc.setTitle(c.path("title").asText("课件"));
                cc.setChunkIndex(c.hasNonNull("chunk_index") ? c.path("chunk_index").asInt() : null);
                cc.setScore(c.hasNonNull("score") ? c.path("score").asDouble() : null);
                cc.setText(c.path("text").asText(""));
                cits.add(cc);
            }
        }
        return cits;
    }

    private static String questionKey(Integer type, Long id) {
        return (type == null ? 0 : type) + ":" + id;
    }

    private static String cleanPlain(String s) {
        if (s == null) {
            return null;
        }
        String t = s.replaceAll("<[^>]+>", " ")
                .replace("&nbsp;", " ")
                .replace("&lt;", "<")
                .replace("&gt;", ">")
                .replace("&quot;", "\"")
                .replace("&#39;", "'")
                .replace("&amp;", "&");
        return t.replaceAll("\\s+", " ").trim();
    }

    private static String truncateText(String s, int max) {
        if (s == null) {
            return null;
        }
        String t = s.trim();
        return t.length() <= max ? t : t.substring(0, max);
    }

    private static String textOrNull(JsonNode node, String field) {
        if (node == null || !node.hasNonNull(field)) {
            return null;
        }
        String s = node.path(field).asText("");
        return s.isEmpty() ? null : s;
    }

    // ------------------------------------------------------------ R5-3 阅卷与发布成绩

    /** 教师终评/改分一道题（主观题可终评，客观题也可人工修正分数）：写教师评分/评语并重算整卷得分；返回刷新后的答卷详情 */
    @Transactional(rollbackFor = Exception.class)
    public RecordDetailVO grade(GradeRequest req) {
        if (req == null || req.getAnswerId() == null) {
            throw BizException.badRequest("缺少答案 id");
        }
        ExamAnswer a = answerMapper.selectById(req.getAnswerId());
        if (a == null) {
            throw BizException.of("答案记录不存在");
        }
        int type = a.getType() == null ? 0 : a.getType();
        ExamExaminationRecord record = recordMapper.selectById(a.getExamRecordId());
        if (record == null) {
            throw BizException.of("答卷不存在");
        }
        if (record.getSubmitStatus() == null || record.getSubmitStatus() != 1) {
            throw BizException.of("学生尚未交卷，不能批改");
        }
        if (req.getScore() == null) {
            throw BizException.badRequest("请填写终评分");
        }
        QuestionVO q = questionGateway.get(type, a.getSubjectId());
        int full = q == null || q.getScore() == null ? 5 : q.getScore();
        if (req.getScore() < 0 || req.getScore() > full) {
            throw BizException.of("评分需在 0 ~ " + full + " 分之间");
        }
        String comment = req.getComment() == null ? null : req.getComment().trim();
        if (comment != null && comment.length() > 500) {
            throw BizException.badRequest("教师评语最多 500 字");
        }
        a.setTeacherScore(req.getScore());
        a.setTeacherComment(comment == null || comment.isEmpty() ? null : comment);
        a.setScore(req.getScore());
        a.setMarkStatus(1);
        a.setGradeStatus(GRADE_FINAL);
        a.setEndTime(LocalDateTime.now());
        answerMapper.updateById(a);

        recomputeRecord(record);
        return recordDetail(record.getId());
    }

    /** 按全部答案行重算整卷：总分 / 客观分 / 主观分 / 待批状态 / 对错数（不信任增量，避免重复批改叠加） */
    private void recomputeRecord(ExamExaminationRecord record) {
        ExamInnerDTO exam = examGateway.get(record.getExaminationId());
        Map<String, Integer> typeOf = new HashMap<>();
        if (exam != null && exam.getSubjects() != null) {
            for (ExamInnerDTO.SubjectLink l : exam.getSubjects()) {
                int t = l.getType() == null ? 0 : l.getType();
                typeOf.put(answerKey(t, l.getId()), t);
            }
        }
        Map<String, ExamAnswer> bySubject = new LinkedHashMap<>();
        for (ExamAnswer a : answerMapper.selectList(new LambdaQueryWrapper<ExamAnswer>()
                .eq(ExamAnswer::getExamRecordId, record.getId()))) {
            bySubject.putIfAbsent(answerKey(a.getType(), a.getSubjectId()), a);
        }
        int total = 0;
        int objective = 0;
        int subjective = 0;
        int correct = 0;
        int incorrect = 0;
        int pending = 0;
        for (ExamAnswer a : bySubject.values()) {
            int storedType = a.getType() == null ? 0 : a.getType();
            int type = typeOf.getOrDefault(answerKey(storedType, a.getSubjectId()), storedType);
            QuestionVO q = questionGateway.get(type, a.getSubjectId());
            int full = q == null || q.getScore() == null ? 5 : q.getScore();
            int sc = a.getScore() == null ? 0 : a.getScore();
            total += sc;
            if (type == QuestionType.SHORT_ANSWER) {
                subjective += sc;
                if (a.getGradeStatus() == null || a.getGradeStatus() != GRADE_FINAL) {
                    pending++;
                }
            } else {
                objective += sc;
                boolean judged = a.getMarkStatus() != null && a.getMarkStatus() == 1;
                if (judged && sc == full) {
                    correct++;
                } else if (judged) {
                    incorrect++;
                }
            }
        }
        record.setScore(total);
        record.setObjectiveScore(objective);
        record.setSubjectiveScore(subjective);
        record.setGradingStatus(pending > 0 ? 1 : 0);
        record.setCorrectNumber(correct);
        record.setInCorrectNumber(incorrect);
        recordMapper.updateById(record);
    }

    /** 统计一批答卷里还没终评的主观题数（grade_status != 3） */
    private long countPendingSubjective(List<Long> recordIds) {
        if (recordIds == null || recordIds.isEmpty()) {
            return 0;
        }
        Long cnt = answerMapper.selectCount(new LambdaQueryWrapper<ExamAnswer>()
                .in(ExamAnswer::getExamRecordId, recordIds)
                .eq(ExamAnswer::getType, QuestionType.SHORT_ANSWER)
                .and(w -> w.ne(ExamAnswer::getGradeStatus, GRADE_FINAL).or().isNull(ExamAnswer::getGradeStatus)));
        return cnt == null ? 0 : cnt;
    }

    /** R5-3 成绩发布台：教师所教班级的 试卷×班级 列表 + 已交卷数 + 待复核数 + 发布状态 */
    public List<ScoreConsoleVO> scoreConsole() {
        LoginUser user = UserContext.require();
        boolean admin = isAdmin(user);
        List<ScoreConsoleBindingDTO> binds = examGateway.scoreConsole(user.getUserId(), admin);
        if (binds == null || binds.isEmpty()) {
            return List.of();
        }
        List<Long> examIds = binds.stream().map(ScoreConsoleBindingDTO::getExamId).distinct().toList();
        List<ExamExaminationRecord> submitted = recordMapper.selectList(new LambdaQueryWrapper<ExamExaminationRecord>()
                .in(ExamExaminationRecord::getExaminationId, examIds)
                .eq(ExamExaminationRecord::getSubmitStatus, 1));
        List<ScoreConsoleVO> out = new ArrayList<>();
        LocalDateTime now = LocalDateTime.now();
        for (ScoreConsoleBindingDTO b : binds) {
            List<Long> members = b.getMemberUserIds() == null ? List.of() : b.getMemberUserIds();
            Set<Long> memberSet = new HashSet<>(members);
            List<ExamExaminationRecord> bindingRecords = submitted.stream()
                    .filter(r -> Objects.equals(r.getExaminationId(), b.getExamId()) && memberSet.contains(r.getUserId()))
                    .toList();
            List<Long> recordIds = bindingRecords.stream().map(ExamExaminationRecord::getId).toList();
            boolean ended = b.getEndTime() != null && !now.isBefore(b.getEndTime());
            List<Long> absentUserIds = new ArrayList<>();
            if (ended) {
                Set<Long> submittedUsers = new HashSet<>();
                for (ExamExaminationRecord r : bindingRecords) {
                    submittedUsers.add(r.getUserId());
                }
                for (Long uid : members) {
                    if (uid != null && !submittedUsers.contains(uid)) {
                        absentUserIds.add(uid);
                    }
                }
            }
            ScoreConsoleVO vo = new ScoreConsoleVO();
            vo.setBindingId(b.getBindingId());
            vo.setExamId(b.getExamId());
            vo.setExamName(b.getExamName());
            vo.setCourseId(b.getCourseId());
            vo.setClassId(b.getClassId());
            vo.setClassName(b.getClassName());
            vo.setMemberCount(members.size());
            vo.setSubmittedCount(bindingRecords.size());
            vo.setPendingReviewCount((int) countPendingSubjective(recordIds));
            vo.setScoreReleased(b.getScoreReleased() == null ? 0 : b.getScoreReleased());
            vo.setScoreReleaseTime(b.getScoreReleaseTime());
            vo.setStartTime(b.getStartTime());
            vo.setEndTime(b.getEndTime());
            vo.setEnded(ended);
            vo.setAbsentUserIds(absentUserIds);
            vo.setAbsentCount(absentUserIds.size());
            out.add(vo);
        }
        out.sort(Comparator.comparing(ScoreConsoleVO::getExamId, Comparator.reverseOrder())
                .thenComparing(ScoreConsoleVO::getClassId, Comparator.nullsLast(Comparator.naturalOrder())));
        return out;
    }

    /** R5-4 班级成绩分析：按「试卷 × 班级」，分数段/各题均按得分率口径 */
    public ClassAnalysisVO classAnalysis(Long examId, Long classId) {
        if (examId == null || classId == null) {
            throw BizException.badRequest("缺少试卷或班级");
        }
        LoginUser user = UserContext.require();
        List<ScoreConsoleBindingDTO> binds = examGateway.scoreConsole(user.getUserId(), isAdmin(user));
        ScoreConsoleBindingDTO binding = binds == null ? null : binds.stream()
                .filter(b -> Objects.equals(b.getExamId(), examId) && Objects.equals(b.getClassId(), classId))
                .findFirst().orElse(null);
        if (binding == null) {
            throw BizException.forbidden("只能查看自己所教班级的成绩分析");
        }
        ExamInnerDTO exam = examGateway.get(examId);
        List<Long> members = binding.getMemberUserIds() == null ? List.of() : binding.getMemberUserIds();
        Set<Long> memberSet = new HashSet<>(members);
        List<ExamExaminationRecord> submitted = recordMapper.selectList(new LambdaQueryWrapper<ExamExaminationRecord>()
                        .eq(ExamExaminationRecord::getExaminationId, examId)
                        .eq(ExamExaminationRecord::getSubmitStatus, 1)).stream()
                .filter(r -> memberSet.contains(r.getUserId()))
                .toList();

        // 卷面题目与满分（按 sort 顺序）
        List<ExamInnerDTO.SubjectLink> links = exam == null || exam.getSubjects() == null ? List.of() : exam.getSubjects();
        List<ExamInnerDTO.SubjectLink> sorted = new ArrayList<>(links);
        sorted.sort(Comparator.comparing(l -> l.getSort() == null ? 0 : l.getSort()));
        int totalScore = exam != null && exam.getTotalScore() != null && exam.getTotalScore() > 0 ? exam.getTotalScore() : 0;
        Map<String, QuestionVO> qMap = new LinkedHashMap<>();
        if (totalScore <= 0) {
            for (ExamInnerDTO.SubjectLink l : sorted) {
                QuestionVO q = questionGateway.get(l.getType() == null ? 0 : l.getType(), l.getId());
                if (q != null && q.getScore() != null) {
                    totalScore += q.getScore();
                }
            }
        }
        if (totalScore <= 0) {
            totalScore = 100;
        }

        ClassAnalysisVO vo = new ClassAnalysisVO();
        vo.setExamId(examId);
        vo.setExamName(binding.getExamName());
        vo.setClassId(classId);
        vo.setClassName(binding.getClassName());
        vo.setScoreReleased(binding.getScoreReleased() == null ? 0 : binding.getScoreReleased());
        vo.setTotalScore(totalScore);
        vo.setMemberCount(members.size());
        vo.setSubmittedCount(submitted.size());
        boolean analysisEnded = (exam != null && exam.getEndTime() != null && !LocalDateTime.now().isBefore(exam.getEndTime()))
                || (binding.getEndTime() != null && !LocalDateTime.now().isBefore(binding.getEndTime()));
        int absentCount = 0;
        if (analysisEnded) {
            Set<Long> submittedUsers = new HashSet<>();
            for (ExamExaminationRecord r : submitted) {
                submittedUsers.add(r.getUserId());
            }
            for (Long uid : members) {
                if (uid != null && !submittedUsers.contains(uid)) {
                    absentCount++;
                }
            }
        }
        vo.setAbsentCount(absentCount);

        List<Long> recordIds = submitted.stream().map(ExamExaminationRecord::getId).toList();
        List<ExamAnswer> answers = recordIds.isEmpty() ? List.of()
                : answerMapper.selectList(new LambdaQueryWrapper<ExamAnswer>().in(ExamAnswer::getExamRecordId, recordIds));
        Map<String, List<ExamAnswer>> ansBySubject = new HashMap<>();
        for (ExamAnswer a : answers) {
            ansBySubject.computeIfAbsent(answerKey(a.getType() == null ? 0 : a.getType(), a.getSubjectId()), k -> new ArrayList<>()).add(a);
        }

        int[] bucketCounts = new int[5];
        int passCnt = 0;
        int excellentCnt = 0;
        int scoreSum = 0;
        int maxScore = 0;
        int minScore = Integer.MAX_VALUE;
        for (ExamExaminationRecord r : submitted) {
            int sc = r.getScore() == null ? 0 : r.getScore();
            scoreSum += sc;
            maxScore = Math.max(maxScore, sc);
            minScore = Math.min(minScore, sc);
            double pct = sc * 100.0 / totalScore;
            int idx = pct < 60 ? 0 : pct < 70 ? 1 : pct < 80 ? 2 : pct < 90 ? 3 : 4;
            bucketCounts[idx]++;
            if (pct >= 60) passCnt++;
            if (pct >= 90) excellentCnt++;
        }
        int n = submitted.size();
        vo.setSubmitRate(members.isEmpty() ? 0.0 : round1(n * 100.0 / members.size()));
        vo.setAvgScore(n == 0 ? 0.0 : round1(scoreSum * 1.0 / n));
        vo.setAvgRate(n == 0 ? 0.0 : round1(scoreSum * 100.0 / (totalScore * n)));
        vo.setMaxScore(n == 0 ? 0 : maxScore);
        vo.setMaxRate(n == 0 ? 0.0 : round1(maxScore * 100.0 / totalScore));
        vo.setMinScore(n == 0 ? 0 : minScore);
        vo.setMinRate(n == 0 ? 0.0 : round1(minScore * 100.0 / totalScore));
        vo.setPassRate(n == 0 ? 0.0 : round1(passCnt * 100.0 / n));
        vo.setExcellentRate(n == 0 ? 0.0 : round1(excellentCnt * 100.0 / n));
        String[] labels = {"不及格", "60-69", "70-79", "80-89", "90-100"};
        String[] ranges = {"< 60%", "60% - 69%", "70% - 79%", "80% - 89%", "90% - 100%"};
        for (int i = 0; i < 5; i++) {
            vo.getBuckets().add(new ClassAnalysisVO.Bucket(labels[i], ranges[i], bucketCounts[i]));
        }

        int no = 1;
        for (ExamInnerDTO.SubjectLink l : sorted) {
            int type = l.getType() == null ? 0 : l.getType();
            QuestionVO q = questionGateway.get(type, l.getId());
            int full = q != null && q.getScore() != null && q.getScore() > 0 ? q.getScore() : 5;
            List<ExamAnswer> list = ansBySubject.getOrDefault(answerKey(type, l.getId()), List.of());
            int sum = 0;
            int fullCnt = 0;
            for (ExamAnswer a : list) {
                int sc = a.getScore() == null ? 0 : a.getScore();
                sum += sc;
                if (type != QuestionType.SHORT_ANSWER && sc >= full) {
                    fullCnt++;
                }
            }
            ClassAnalysisVO.QuestionStat qs = new ClassAnalysisVO.QuestionStat();
            qs.setNo(no++);
            qs.setSubjectId(l.getId());
            qs.setType(type);
            qs.setTypeName(QuestionVO.typeName(type));
            String title = q == null || q.getSubjectName() == null ? ("题目 #" + l.getId()) : q.getSubjectName().replaceAll("<[^>]+>", " ").replaceAll("\\s+", " ").trim();
            qs.setTitle(title.length() > 60 ? title.substring(0, 60) + "…" : title);
            qs.setFullScore(full);
            qs.setAvgScore(n == 0 ? 0.0 : round1(sum * 1.0 / n));
            qs.setAvgRate(n == 0 ? 0.0 : round1(sum * 100.0 / (full * n)));
            if (type != QuestionType.SHORT_ANSWER) {
                qs.setCorrectRate(n == 0 ? 0.0 : round1(fullCnt * 100.0 / n));
            }
            vo.getQuestions().add(qs);
        }
        return vo;
    }

    private double round1(double v) {
        return Math.round(v * 10.0) / 10.0;
    }

    /**
     * R5-3 发布 / 撤回成绩（按「试卷 × 班级」）：
     * - 发布前校验：所有已交卷的主观题必须已终评（grade_status=3），否则阻止并提示还剩几份待复核；
     * - 发布后写 score_released=1 + 发布时间，并给该班已交卷学生发站内消息；
     * - 撤回只把 score_released 还原为 0（学生端成绩立即隐藏）。
     * 权限：管理员任意；教师只能操作自己教的班级（以 kxm-exam 返回的绑定为准）。
     */
    @Transactional(rollbackFor = Exception.class)
    public void releaseScore(ScoreReleaseRequest req, boolean release) {
        if (req == null || req.getExamId() == null || req.getClassId() == null) {
            throw BizException.badRequest("缺少试卷或班级");
        }
        LoginUser user = UserContext.require();
        ScoreConsoleBindingDTO binding = examGateway.scoreConsole(user.getUserId(), isAdmin(user)).stream()
                .filter(b -> Objects.equals(b.getExamId(), req.getExamId()) && Objects.equals(b.getClassId(), req.getClassId()))
                .findFirst().orElse(null);
        if (binding == null) {
            throw BizException.forbidden("只能发布自己所教班级的成绩");
        }
        if (!release) {
            scoreConsoleMapper.updateRelease(req.getExamId(), req.getClassId(), 0, null);
            return;
        }
        if (binding.getScoreReleased() != null && binding.getScoreReleased() == 1) {
            return;
        }
        // 发布门槛：必须先进入「已截止」（到点自动截止，或无截止时间/提前收卷由老师点结束考试），
        // 截止后未交卷的成员自动按缺考处理，不阻塞发布；已交卷的主观题必须全部批改完。
        LocalDateTime now = LocalDateTime.now();
        if (binding.getEndTime() == null) {
            throw BizException.of("这张试卷还没有截止时间，请先点「结束考试」收卷，再发布成绩");
        }
        if (now.isBefore(binding.getEndTime())) {
            throw BizException.of("考试还没到截止时间（" + binding.getEndTime().format(TIME_FMT)
                    + "），到点自动截止后才能发布成绩；如需提前收卷请点「结束考试」");
        }
        List<Long> members = binding.getMemberUserIds() == null ? List.of() : binding.getMemberUserIds();
        if (members.isEmpty()) {
            throw BizException.of("这个班还没有加入学生，暂时不用发布成绩");
        }
        Set<Long> memberSet = new HashSet<>(members);
        List<ExamExaminationRecord> submitted = recordMapper.selectList(new LambdaQueryWrapper<ExamExaminationRecord>()
                .eq(ExamExaminationRecord::getExaminationId, req.getExamId())
                .eq(ExamExaminationRecord::getSubmitStatus, 1)).stream()
                .filter(r -> memberSet.contains(r.getUserId()))
                .toList();
        if (submitted.isEmpty()) {
            throw BizException.of("这个班还没有学生交卷，全部缺考，暂时不能发布成绩");
        }
        List<Long> recordIds = submitted.stream().map(ExamExaminationRecord::getId).toList();
        long pending = countPendingSubjective(recordIds);
        if (pending > 0) {
            throw BizException.of("还有 " + pending + " 道主观题待复核，批改完才能发布成绩");
        }
        int n = scoreConsoleMapper.updateRelease(req.getExamId(), req.getClassId(), 1, LocalDateTime.now());
        if (n <= 0) {
            throw BizException.of("该班级没有绑定这张试卷");
        }
        List<Long> receivers = submitted.stream().map(ExamExaminationRecord::getUserId).distinct().toList();
        if (!receivers.isEmpty()) {
            MessageSendRequest msg = new MessageSendRequest();
            msg.setTitle("成绩发布：" + binding.getExamName());
            msg.setContent("「" + (binding.getClassName() == null ? "你的班级" : binding.getClassName()) + "」的《"
                    + binding.getExamName() + "》成绩已发布，快去看看分数和老师评语吧。");
            msg.setType(0);
            msg.setSender("system");
            msg.setReceiverIds(receivers);
            try {
                messageClient.send(msg);
            } catch (Exception e) {
                log.warn("发布成绩发站内消息失败 examId={} classId={} : {}", req.getExamId(), req.getClassId(), e.getMessage());
            }
        }
    }

    private boolean isAdmin(LoginUser user) {
        return user != null && user.getRoles() != null && user.getRoles().contains("role_admin");
    }

    public Map<String, Object> stats() {
        Long userId = UserContext.userId();
        List<ExamExaminationRecord> mine = recordMapper.selectList(
                new LambdaQueryWrapper<ExamExaminationRecord>()
                        .eq(ExamExaminationRecord::getUserId, userId)
                        .eq(ExamExaminationRecord::getSubmitStatus, 1));
        // R5：最高分/平均分只统计「成绩已发布」的卷，否则等于绕过发布提前露分
        Map<Long, Boolean> releasedCache = new HashMap<>();
        int best = 0;
        double avg = 0;
        int scoredCnt = 0;
        int sum = 0;
        for (ExamExaminationRecord r : mine) {
            boolean released = releasedCache.computeIfAbsent(r.getExaminationId(),
                    id -> examGateway.scoreReleased(id, userId));
            if (!released) {
                continue;
            }
            int sc = r.getScore() == null ? 0 : r.getScore();
            sum += sc;
            scoredCnt++;
            if (sc > best) {
                best = sc;
            }
        }
        avg = scoredCnt == 0 ? 0 : (double) sum / scoredCnt;
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("submitted", mine.size());
        map.put("bestScore", best);
        map.put("avgScore", Math.round(avg * 10) / 10.0);
        return map;
    }

    // ------------------------------------------------------------ 判分规则

    boolean isCorrect(Integer type, String studentAnswer, String rightAnswer) {
        if (rightAnswer == null || rightAnswer.isBlank()) {
            return false;
        }
        if (studentAnswer == null || studentAnswer.isBlank()) {
            return false;
        }
        if (type == null) {
            return false;
        }
        return switch (type) {
            case QuestionType.CHOICE, QuestionType.MULTI_CHOICE ->
                    normalizeChoice(studentAnswer).equals(normalizeChoice(rightAnswer));
            case QuestionType.JUDGEMENT -> {
                // 非法答案词（maybe/2 等）必须判错，不能"学生原样输入就判对"
                String right = normalizeBool(rightAnswer);
                String got = normalizeBool(studentAnswer);
                yield right != null && got != null && right.equals(got);
            }
            case QuestionType.FILL_BLANK -> {
                // 填空的 "|" 是"第几个空"的分隔符，不是"多个可接受答案"。
                // 必须逐空对齐比对：空数不一致即错；每空 trim + 忽略大小写，并容忍全角竖线。
                String[] rights = rightAnswer.replace('｜', '|').split("\\|", -1);
                String[] gots = studentAnswer.replace('｜', '|').split("\\|", -1);
                if (rights.length != gots.length) {
                    yield false;
                }
                boolean all = true;
                for (int i = 0; i < rights.length; i++) {
                    // 标准答案某个空为空（如 "|"）视为无效题，不能判对
                    if (rights[i].trim().isEmpty() || !rights[i].trim().equalsIgnoreCase(gots[i].trim())) {
                        all = false;
                        break;
                    }
                }
                yield all;
            }
            default -> false;
        };
    }

    private String normalizeChoice(String s) {
        char[] chars = s.replaceAll("[\\s,，;；、]", "").toUpperCase().toCharArray();
        Arrays.sort(chars);
        return new String(chars);
    }

    private String normalizeBool(String s) {
        String t = s.trim().toLowerCase();
        return switch (t) {
            case "1", "true", "对", "正确", "t", "yes", "是" -> "1";
            case "0", "false", "错", "错误", "f", "no", "否" -> "0";
            // 未知词返回 null，调用方按"判错"处理
            default -> null;
        };
    }

    // ------------------------------------------------------------ 内部

    private ExamExaminationRecord requireOwnRecord(Long recordId) {
        ExamExaminationRecord record = recordMapper.selectById(recordId);
        if (record == null) {
            throw BizException.of("答卷不存在");
        }
        if (!Objects.equals(record.getUserId(), UserContext.userId())) {
            throw BizException.forbidden("不能操作他人的答卷");
        }
        return record;
    }

    /** R5-2：为主观题建一条 AI 评分任务（一题一条，uk_answer 防重）；返回任务 id，重复则返回 null */
    private Long createScoreTask(ExamAnswer a, ExamExaminationRecord record) {
        ExamScoreTask task = new ExamScoreTask();
        task.setAnswerId(a.getId());
        task.setExamRecordId(record.getId());
        task.setExamId(record.getExaminationId());
        task.setSubjectId(a.getSubjectId());
        task.setUserId(record.getUserId());
        task.setStatus(0); // 待投递
        task.setMsgId(UUID.randomUUID().toString().replace("-", ""));
        task.setRetryCount(0);
        fillAudit(task);
        try {
            scoreTaskMapper.insert(task);
            return task.getId();
        } catch (DuplicateKeyException dup) {
            log.warn("评分任务已存在，跳过重复建任务 answerId={}", a.getId());
            return null;
        }
    }

    private void fillAudit(com.kexiaomiao.score.entity.BaseAudit entity) {
        String operator = UserContext.get() == null ? "system" : UserContext.get().getUsername();
        String tenant = UserContext.get() == null ? "" : UserContext.tenant();
        entity.setCreator(operator);
        entity.setOperator(operator);
        entity.setTenantCode(tenant);
        entity.setIsDeleted(0);
    }

    /** 答案唯一身份：题型 + 题目 id（五张题库表 id 各自自增，跨题型会撞号） */
    private String answerKey(Integer type, Long subjectId) {
        return (type == null ? 0 : type) + "-" + subjectId;
    }
}