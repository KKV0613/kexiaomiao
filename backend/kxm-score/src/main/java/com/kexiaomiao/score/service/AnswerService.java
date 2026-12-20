package com.kexiaomiao.score.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.score.dto.*;
import com.kexiaomiao.score.entity.ExamAnswer;
import com.kexiaomiao.score.entity.ExamExaminationRecord;
import com.kexiaomiao.score.mapper.ExamAnswerMapper;
import com.kexiaomiao.score.mapper.ExamExaminationRecordMapper;
import com.kexiaomiao.score.support.QuestionType;
import lombok.RequiredArgsConstructor;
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
 * - 简答：markStatus=0 记待判，交卷后进 AI/人工复核队列（F5 接 /v1/score）。
 */
@Service
@RequiredArgsConstructor
public class AnswerService {

    private static final DateTimeFormatter TIME_FMT = DateTimeFormatter.ofPattern("MM-dd HH:mm");

    private final ExamExaminationRecordMapper recordMapper;
    private final ExamAnswerMapper answerMapper;
    private final QuestionGateway questionGateway;
    private final ExamGateway examGateway;
    private final AutoSubmitService autoSubmitService;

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
                    // 并发开考的胜出方已经预建了题行（唯一键 uk_record_sub 兜底），忽略即可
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

        Map<Long, String> saved = new LinkedHashMap<>();
        for (ExamAnswer a : answers) {
            if (a.getAnswer() != null && !a.getAnswer().isBlank()) {
                saved.put(a.getSubjectId(), a.getAnswer());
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

        // 越卷防护：subjectId 必须在本卷卷面里，否则会往别人的卷子塞脏答案（判分时会串题）
        ExamInnerDTO exam = examGateway.get(record.getExaminationId());
        ExamInnerDTO.SubjectLink link = exam == null || exam.getSubjects() == null ? null
                : exam.getSubjects().stream()
                        .filter(s -> Objects.equals(s.getId(), req.getSubjectId()))
                        .findFirst().orElse(null);
        if (link == null) {
            throw BizException.of("该题目不属于本试卷");
        }
        // 题型以卷面为准：前端传错 type 不能另开一行，否则同一题会被判两次
        int canonicalType = link.getType() == null ? 0 : link.getType();
        if (req.getType() != null && req.getType() != canonicalType) {
            throw BizException.of("题型与卷面不一致（本题应为 " + QuestionVO.typeName(canonicalType) + "）");
        }
        // R3 超时/到截止防护：一旦超过「考试时长」或「试卷截止时间」，立即自动收卷并拒绝继续改答案
        if (isExpired(record, exam, LocalDateTime.now())) {
            autoSubmitService.submitOne(record.getId());
            throw BizException.of("已超过考试时长或截止时间，系统已自动交卷，不能再修改答案");
        }
        // 答案的身份是 (答卷, 题目)：type 不参与匹配，只用来校验，避免"同题多行"
        ExamAnswer answer = answerMapper.selectOne(new LambdaQueryWrapper<ExamAnswer>()
                .eq(ExamAnswer::getExamRecordId, req.getRecordId())
                .eq(ExamAnswer::getSubjectId, req.getSubjectId())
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
                // 并发首写：另一请求先插了同一 (答卷, 题目) 行（唯一键 uk_record_sub 兜底）→ 重查后走更新（最后写入者赢）
                answer = answerMapper.selectOne(new LambdaQueryWrapper<ExamAnswer>()
                        .eq(ExamAnswer::getExamRecordId, req.getRecordId())
                        .eq(ExamAnswer::getSubjectId, req.getSubjectId())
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
        return gradeAndFinalize(recordId, record);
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

        // 防御性去重：同一题只认第一行（历史脏数据里可能存在 type 不同的重复行）
        List<ExamAnswer> raw = answerMapper.selectList(new LambdaQueryWrapper<ExamAnswer>()
                .eq(ExamAnswer::getExamRecordId, recordId));
        Map<Long, ExamAnswer> bySubject = new LinkedHashMap<>();
        for (ExamAnswer a : raw) {
            bySubject.putIfAbsent(a.getSubjectId(), a);
        }
        List<ExamAnswer> answers = new ArrayList<>(bySubject.values());

        // 题型以卷面为准，不信任答案行里存的 type
        Map<Long, Integer> typeOf = new HashMap<>();
        if (exam != null && exam.getSubjects() != null) {
            for (ExamInnerDTO.SubjectLink l : exam.getSubjects()) {
                typeOf.put(l.getId(), l.getType() == null ? 0 : l.getType());
            }
        }

        int totalScore = 0;
        int correct = 0;
        int incorrect = 0;
        int pending = 0;
        List<SubmitResultVO.Detail> details = new ArrayList<>();

        for (ExamAnswer a : answers) {
            int type = typeOf.getOrDefault(a.getSubjectId(), a.getType() == null ? 0 : a.getType());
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
                // 主观题进复核队列，暂不计分
                a.setScore(0);
                a.setMarkStatus(0);
                pending++;
                d.setScore(0);
                d.setMarkStatus(0);
                d.setCorrect(null);
            } else {
                boolean ok = isCorrect(type, a.getAnswer(), q == null ? null : q.getAnswer());
                a.setScore(ok ? fullScore : 0);
                a.setMarkStatus(1);
                totalScore += ok ? fullScore : 0;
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
        record.setCorrectNumber(correct);
        record.setInCorrectNumber(incorrect);
        record.setSubmitStatus(1);
        record.setEndTime(LocalDateTime.now());
        recordMapper.updateById(record);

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
        return toRecordVOs(records);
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

    /** 成绩管理：教师/管理员分页查看全部交卷记录 */
    public PageResult<RecordVO> pageAllRecords(long pageNum, long pageSize, Long examId) {
        Page<ExamExaminationRecord> page = new Page<>(pageNum, pageSize);
        LambdaQueryWrapper<ExamExaminationRecord> w = new LambdaQueryWrapper<>();
        if (examId != null) {
            w.eq(ExamExaminationRecord::getExaminationId, examId);
        }
        w.orderByDesc(ExamExaminationRecord::getId);
        Page<ExamExaminationRecord> r = recordMapper.selectPage(page, w);
        return PageResult.of(r.getTotal(), toRecordVOs(r.getRecords()), r.getCurrent(), r.getSize());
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
            details.add(d);
        }

        RecordDetailVO vo = new RecordDetailVO();
        vo.setRecordId(recordId);
        vo.setExamName(exam == null ? "" : exam.getExaminationName());
        vo.setScore(record.getScore());
        vo.setTotalScore(exam == null ? null : exam.getTotalScore());
        vo.setCorrectNumber(record.getCorrectNumber());
        vo.setInCorrectNumber(record.getInCorrectNumber());
        vo.setSubmitStatus(record.getSubmitStatus());
        vo.setStartTime(record.getStartTime());
        vo.setEndTime(record.getEndTime());
        vo.setAnswers(details);
        return vo;
    }

    public Map<String, Object> stats() {
        Long userId = UserContext.userId();
        List<ExamExaminationRecord> mine = recordMapper.selectList(
                new LambdaQueryWrapper<ExamExaminationRecord>()
                        .eq(ExamExaminationRecord::getUserId, userId)
                        .eq(ExamExaminationRecord::getSubmitStatus, 1));
        int best = mine.stream().mapToInt(r -> r.getScore() == null ? 0 : r.getScore()).max().orElse(0);
        double avg = mine.stream().mapToInt(r -> r.getScore() == null ? 0 : r.getScore()).average().orElse(0);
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

    private void fillAudit(com.kexiaomiao.score.entity.BaseAudit entity) {
        String operator = UserContext.get() == null ? "system" : UserContext.get().getUsername();
        String tenant = UserContext.get() == null ? "" : UserContext.tenant();
        entity.setCreator(operator);
        entity.setOperator(operator);
        entity.setTenantCode(tenant);
        entity.setIsDeleted(0);
    }
}