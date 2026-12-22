package com.kexiaomiao.exam.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.kexiaomiao.common.config.KxmCommonProperties;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.exam.client.CourseClassClient;
import com.kexiaomiao.exam.client.CourseClient;
import com.kexiaomiao.exam.client.MessageClient;
import com.kexiaomiao.exam.dto.*;
import com.kexiaomiao.exam.support.QuestionType;
import com.kexiaomiao.exam.entity.ExamExamination;
import com.kexiaomiao.exam.entity.ExamExaminationSubject;
import com.kexiaomiao.exam.entity.ExamPaperClass;
import com.kexiaomiao.exam.mapper.ExamExaminationMapper;
import com.kexiaomiao.exam.mapper.ExamExaminationRecordMapper;
import com.kexiaomiao.exam.mapper.ExamExaminationSubjectMapper;
import com.kexiaomiao.exam.mapper.ExamPaperClassMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.*;

/**
 * 试卷服务：组卷、保存草稿、按班发布（R3）、撤回、卷面组装。
 *
 * R3 口径（取代 A2 的「先全局发布、再按班发布」）：
 * - 新建 = 草稿（status=0），必须选所属课程且只能选自己（可管理）的课程；
 * - 发布 = 一次动作：选班级 + 开考时间（默认立即）+ 截止时间（必填且晚于开考）；
 *   每个班级必须是本课程的「本人教学班」，且班级里必须有学生（空班拒绝发布）；管理员不限教学班归属；
 * - 已发布的卷只能：追加新班级 / 延长截止时间（不能缩短）/ 撤回某班（仅当该班还没有人开考）；
 * - 学生可见 = 已发布 + 该卷绑定到了我所在的班级；未绑定任何班级的历史卷学生端不再出现（仅教师/管理员可见）；
 * - 教师列表只看得到自己的卷（自己创建的 或 自己可管理课程下的卷），管理员看全部。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class PaperService {

    private static final DateTimeFormatter MSG_TIME = DateTimeFormatter.ofPattern("MM-dd HH:mm");

    private final ExamExaminationMapper examMapper;
    private final ExamExaminationSubjectMapper examSubjectMapper;
    private final ExamExaminationRecordMapper examRecordMapper;
    private final ExamPaperClassMapper paperClassMapper;
    private final QuestionGateway questionGateway;
    private final CourseClassClient courseClassClient;
    private final CourseClient courseClient;
    private final MessageClient messageClient;
    private final KxmCommonProperties commonProperties;

    // ------------------------------------------------------------ 列表

    public PageResult<ExamExamination> page(long pageNum, long pageSize, String keyword, Integer status) {
        // 分页参数归一：页码 < 1 归 1；每页 < 1 用默认 10；每页超过 Nacos 下发的 page-size-max 则封顶
        long current = Math.max(1, pageNum);
        long max = Math.max(1, commonProperties.getPageSizeMax());
        long size = pageSize < 1 ? 10 : Math.min(pageSize, max);
        Page<ExamExamination> page = new Page<>(current, size);
        LambdaQueryWrapper<ExamExamination> w = new LambdaQueryWrapper<>();
        if (keyword != null && !keyword.isBlank()) {
            w.like(ExamExamination::getExaminationName, keyword);
        }
        if (status != null) {
            w.eq(ExamExamination::getStatus, status);
        }
        LoginUser user = UserContext.get();
        if (user == null || !isStaff(user)) {
            // 学生：只看到「已发布 + 绑定到本班」的卷（无绑定的历史卷不再对任何学生可见）
            w.eq(ExamExamination::getStatus, 1);
            List<Long> myClassIds = user == null ? List.of() : safeMyClassIds(user.getUserId());
            if (myClassIds.isEmpty()) {
                w.eq(ExamExamination::getId, -1L);
            } else {
                w.inSql(ExamExamination::getId,
                        "SELECT examination_id FROM exam_paper_class WHERE is_deleted = 0 AND class_id IN (" + joinIds(myClassIds) + ")");
            }
        } else if (isTeacher(user) && !isAdmin(user)) {
            // 教师：只看得到自己的卷（自己创建的 + 自己可管理课程下的），管理员看全部
            String username = user.getUsername();
            List<Long> courseIds = safeMyCourseIds(user.getUserId());
            w.and(q -> {
                q.eq(ExamExamination::getCreator, username == null ? "" : username);
                if (!courseIds.isEmpty()) {
                    q.or().in(ExamExamination::getCourseId, courseIds);
                }
            });
        }
        w.orderByDesc(ExamExamination::getId);
        Page<ExamExamination> r = examMapper.selectPage(page, w);
        // R5-3：学生端列表回填「我的作答状态」——作答中(1) 可继续答题、已完成(2) 不再出现开始答题
        if (user != null && !isStaff(user) && r.getRecords() != null && !r.getRecords().isEmpty()) {
            annotateStudentState(r.getRecords(), user.getUserId());
        }
        return PageResult.of(r.getTotal(), r.getRecords(), r.getCurrent(), r.getSize());
    }

    /** 给学生端试卷列表回填 myState（0 未开始 / 1 作答中 / 2 已完成）、myRecordId、myScoreReleased */
    private void annotateStudentState(List<ExamExamination> records, Long userId) {
        List<Long> examIds = new ArrayList<>();
        for (ExamExamination e : records) {
            if (e.getId() != null) {
                examIds.add(e.getId());
            }
        }
        if (examIds.isEmpty()) {
            return;
        }
        Map<Long, List<StudentRecordBrief>> byExam = new HashMap<>();
        try {
            for (StudentRecordBrief b : examRecordMapper.listMyRecordBriefs(userId, examIds)) {
                byExam.computeIfAbsent(b.getExamId(), k -> new ArrayList<>()).add(b);
            }
        } catch (Exception e) {
            log.warn("查学生作答状态失败 userId={} : {}", userId, e.getMessage());
        }
        List<Long> myClassIds = safeMyClassIds(userId);
        Set<Long> releasedExamIds = new HashSet<>();
        if (!myClassIds.isEmpty()) {
            try {
                for (ExamPaperClass pc : paperClassMapper.selectList(new LambdaQueryWrapper<ExamPaperClass>()
                        .in(ExamPaperClass::getExaminationId, examIds)
                        .eq(ExamPaperClass::getScoreReleased, 1)
                        .in(ExamPaperClass::getClassId, myClassIds))) {
                    releasedExamIds.add(pc.getExaminationId());
                }
            } catch (Exception e) {
                log.warn("查成绩发布状态失败 userId={} : {}", userId, e.getMessage());
            }
        }
        for (ExamExamination e : records) {
            List<StudentRecordBrief> mine = byExam.getOrDefault(e.getId(), List.of());
            StudentRecordBrief inProgress = mine.stream()
                    .filter(b -> b.getSubmitStatus() != null && b.getSubmitStatus() == 0)
                    .findFirst().orElse(null);
            StudentRecordBrief submitted = mine.stream()
                    .filter(b -> b.getSubmitStatus() != null && b.getSubmitStatus() == 1)
                    .findFirst().orElse(null);
            if (inProgress != null) {
                e.setMyState(1);
                e.setMyRecordId(inProgress.getRecordId());
            } else if (submitted != null) {
                e.setMyState(2);
                e.setMyRecordId(submitted.getRecordId());
            } else {
                e.setMyState(0);
            }
            e.setMyScoreReleased(releasedExamIds.contains(e.getId()));
        }
    }

    /**
     * R5-3 成绩发布台内部数据：已绑定班级的试卷 × 班级（只看已发布试卷）；
     * 教师只返回自己教的班级（class.teacherId = teacherId），管理员返回全部。
     */
    public List<ScoreConsoleBindingVO> scoreConsole(Long teacherId, boolean admin) {
        List<ExamPaperClass> binds = paperClassMapper.selectList(new LambdaQueryWrapper<ExamPaperClass>()
                .orderByAsc(ExamPaperClass::getId));
        if (binds.isEmpty()) {
            return List.of();
        }
        List<Long> examIds = binds.stream().map(ExamPaperClass::getExaminationId).distinct().toList();
        Map<Long, ExamExamination> exams = new HashMap<>();
        for (ExamExamination e : examMapper.selectBatchIds(examIds)) {
            exams.put(e.getId(), e);
        }
        List<ScoreConsoleBindingVO> out = new ArrayList<>();
        for (ExamPaperClass pc : binds) {
            ExamExamination exam = exams.get(pc.getExaminationId());
            if (exam == null || exam.getStatus() == null || exam.getStatus() < 1) {
                continue;
            }
            ClassInnerDTO ci = safeClassGet(pc.getClassId());
            if (!admin) {
                if (ci == null || ci.getTeacherId() == null || !ci.getTeacherId().equals(teacherId)) {
                    continue;
                }
            }
            ScoreConsoleBindingVO vo = new ScoreConsoleBindingVO();
            vo.setBindingId(pc.getId());
            vo.setExamId(exam.getId());
            vo.setExamName(exam.getExaminationName());
            vo.setCourseId(exam.getCourseId());
            vo.setStartTime(exam.getStartTime());
            vo.setEndTime(exam.getEndTime());
            vo.setClassId(pc.getClassId());
            vo.setClassName(pc.getClassName() != null ? pc.getClassName() : (ci == null ? null : ci.getClassName()));
            vo.setScoreReleased(pc.getScoreReleased());
            vo.setScoreReleaseTime(pc.getScoreReleaseTime());
            vo.setMemberUserIds(safeMembers(List.of(pc.getClassId())));
            out.add(vo);
        }
        return out;
    }

    /**
     * 老师提前收卷：把整张试卷的截止时间设为当前时间。
     * 考试时间是整张试卷（全部班级）共享的，因此一次操作影响该卷所有班级；
     * 已到截止时间的幂等返回；操作后未交卷的本班成员会在成绩发布台计为缺考。
     */
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> closeEarly(Long examId) {
        LoginUser user = UserContext.require();
        ExamExamination exam = examMapper.selectById(examId);
        if (exam == null) {
            throw BizException.of("试卷不存在");
        }
        requireExamManage(exam, user);
        if (exam.getStatus() == null || exam.getStatus() < 1) {
            throw BizException.of("试卷尚未发布，不需要结束考试");
        }
        LocalDateTime now = LocalDateTime.now().withNano(0);
        Map<String, Object> out = new LinkedHashMap<>();
        if (exam.getEndTime() != null && !now.isBefore(exam.getEndTime())) {
            out.put("examId", examId);
            out.put("endTime", exam.getEndTime());
            out.put("alreadyClosed", true);
            return out;
        }
        if (exam.getStartTime() != null && exam.getStartTime().isAfter(now)) {
            exam.setStartTime(now);
        }
        exam.setEndTime(now);
        exam.setOperator(user.getUsername());
        exam.setUpdateTime(now);
        examMapper.updateById(exam);
        out.put("examId", examId);
        out.put("endTime", now);
        out.put("alreadyClosed", false);
        return out;
    }

    /**
     * 学生端释放后的考试绑定：该生所在班级已发布成绩的 试卷×班级（供成绩服务合成「缺考」记录）。
     * 只返回该生所在班级的绑定，避免泄露其他班级信息。
     */
    public List<ScoreConsoleBindingVO> studentReleasedBindings(Long userId) {
        if (userId == null) {
            return List.of();
        }
        List<ExamPaperClass> binds = paperClassMapper.selectList(new LambdaQueryWrapper<ExamPaperClass>()
                .eq(ExamPaperClass::getScoreReleased, 1)
                .orderByAsc(ExamPaperClass::getId));
        if (binds.isEmpty()) {
            return List.of();
        }
        Map<Long, ExamExamination> exams = new HashMap<>();
        for (ExamExamination e : examMapper.selectBatchIds(
                binds.stream().map(ExamPaperClass::getExaminationId).distinct().toList())) {
            exams.put(e.getId(), e);
        }
        List<ScoreConsoleBindingVO> out = new ArrayList<>();
        for (ExamPaperClass pc : binds) {
            ExamExamination exam = exams.get(pc.getExaminationId());
            if (exam == null || exam.getStatus() == null || exam.getStatus() < 1) {
                continue;
            }
            List<Long> members = safeMembers(List.of(pc.getClassId()));
            if (!members.contains(userId)) {
                continue;
            }
            ClassInnerDTO ci = safeClassGet(pc.getClassId());
            ScoreConsoleBindingVO vo = new ScoreConsoleBindingVO();
            vo.setBindingId(pc.getId());
            vo.setExamId(exam.getId());
            vo.setExamName(exam.getExaminationName());
            vo.setCourseId(exam.getCourseId());
            vo.setStartTime(exam.getStartTime());
            vo.setEndTime(exam.getEndTime());
            vo.setClassId(pc.getClassId());
            vo.setClassName(pc.getClassName() != null ? pc.getClassName() : (ci == null ? null : ci.getClassName()));
            vo.setScoreReleased(pc.getScoreReleased());
            vo.setScoreReleaseTime(pc.getScoreReleaseTime());
            vo.setMemberUserIds(members);
            out.add(vo);
        }
        return out;
    }

    // ------------------------------------------------------------ 卷面

    /** 卷面：教师/管理员带答案（只能看自己的，管理员不限）；学生端不开放预览（开考后走 startExam 取卷） */
    public PaperVO detail(Long examId, boolean withAnswer) {
        ExamExamination exam = examMapper.selectById(examId);
        if (exam == null) {
            throw BizException.of("试卷不存在");
        }
        LoginUser user = UserContext.get();
        if (withAnswer) {
            if (user == null) {
                throw BizException.forbidden("请先登录");
            }
            requireExamManage(exam, user);
        } else {
            if (exam.getStatus() == null || exam.getStatus() < 1) {
                throw BizException.forbidden("试卷尚未发布");
            }
            if (user == null || !isVisibleToStudent(exam, user.getUserId())) {
                throw BizException.forbidden("该试卷未发布到你的班级");
            }
            LocalDateTime now = LocalDateTime.now();
            if (exam.getStartTime() != null && now.isBefore(exam.getStartTime())) {
                throw BizException.forbidden("测验尚未开始，开考时间 " + exam.getStartTime().format(MSG_TIME));
            }
            if (exam.getEndTime() != null && now.isAfter(exam.getEndTime())) {
                throw BizException.forbidden("测验已截止");
            }
            // R5 修复：学生不能在开考前直接拉卷面预览；必须点「开始答题」走 startExam（建作答记录后才下发题目）
            throw BizException.forbidden("请先开始考试，开考后才能查看卷面");
        }
        List<ExamExaminationSubject> links = examSubjectMapper.selectList(
                new LambdaQueryWrapper<ExamExaminationSubject>()
                        .eq(ExamExaminationSubject::getExaminationId, examId)
                        .orderByAsc(ExamExaminationSubject::getSort));

        List<QuestionVO> questions = assemble(links, withAnswer);

        PaperVO vo = new PaperVO();
        vo.setId(exam.getId());
        vo.setExaminationName(exam.getExaminationName());
        vo.setType(exam.getType());
        vo.setStatus(exam.getStatus());
        vo.setTotalScore(exam.getTotalScore());
        vo.setDurationMinute(exam.getExamDurationMinute());
        vo.setMaxExamCnt(exam.getMaxExamCnt());
        vo.setAttention(exam.getAttention());
        vo.setRemark(exam.getRemark());
        vo.setTags(exam.getTags());
        vo.setCourseId(exam.getCourseId());
        vo.setStartTime(exam.getStartTime());
        vo.setEndTime(exam.getEndTime());
        vo.setGradeMode(exam.getGradeMode());
        vo.setSource(exam.getSource());
        vo.setSourceFile(exam.getSourceFile());
        vo.setQuestionCount(questions.size());
        vo.setQuestions(questions);
        return vo;
    }

    /** 按关联表顺序装出卷面；同题型批量查一次，避免 N+1 */
    public List<QuestionVO> assemble(List<ExamExaminationSubject> links, boolean withAnswer) {
        Map<Integer, List<Long>> byType = new HashMap<>();
        for (ExamExaminationSubject link : links) {
            int type = link.getSubjectType() == null ? 0 : link.getSubjectType();
            byType.computeIfAbsent(type, k -> new ArrayList<>()).add(link.getSubjectId());
        }
        Map<Integer, Map<Long, QuestionVO>> cache = new HashMap<>();
        byType.forEach((type, ids) -> {
            Map<Long, QuestionVO> m = new HashMap<>();
            for (QuestionVO q : questionGateway.loadOfType(type, ids, true)) {
                m.put(q.getId(), q);
            }
            cache.put(type, m);
        });

        List<QuestionVO> questions = new ArrayList<>();
        for (ExamExaminationSubject link : links) {
            int type = link.getSubjectType() == null ? 0 : link.getSubjectType();
            QuestionVO q = cache.getOrDefault(type, Collections.emptyMap()).get(link.getSubjectId());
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

    // ------------------------------------------------------------ 新建（只落草稿）

    @Transactional(rollbackFor = Exception.class)
    public Long create(PaperSaveRequest req) {
        LoginUser user = UserContext.require();
        // 1) 所属课程必填，且只能是「自己的课程」（管理员不限）
        if (req.getCourseId() == null) {
            throw BizException.of("请选择所属课程");
        }
        if (!canManageCourse(req.getCourseId(), user)) {
            throw BizException.forbidden("只能管理自己的课程");
        }
        // 2) 时间边界：起止时间都给时必须 结束 > 开始（发布时还会再校验一次）
        if (req.getStartTime() != null && req.getEndTime() != null
                && !req.getEndTime().isAfter(req.getStartTime())) {
            throw BizException.of("结束时间必须晚于开始时间");
        }
        List<SubjectRef> refs = resolveSubjects(req);
        int totalScore = sumScore(refs);

        String operator = UserContext.get() == null ? "system" : UserContext.get().getUsername();
        String tenant = UserContext.get() == null ? "" : UserContext.tenant();

        ExamExamination exam = new ExamExamination();
        exam.setExaminationName(req.getExaminationName() == null ? "未命名试卷" : req.getExaminationName());
        exam.setType(req.getType() == null ? 0 : req.getType());
        exam.setAttention(req.getAttention());
        exam.setRemark(req.getRemark());
        exam.setTags(req.getTags());
        exam.setCourseId(req.getCourseId());
        // R3：开考/截止时间在发布时设置；创建后一律是草稿（忽略请求里的 status=1）
        exam.setStartTime(null);
        exam.setEndTime(null);
        exam.setTotalScore(totalScore);
        exam.setStatus(0);
        exam.setExamDurationMinute(req.getDurationMinute() == null ? 60 : req.getDurationMinute());
        exam.setGradeMode(req.getGradeMode() == null ? 0 : req.getGradeMode());
        exam.setSource(0);
        exam.setAnswerType(0);
        exam.setAccessType(0);
        exam.setMaxExamCnt(req.getMaxExamCnt() == null ? 1 : req.getMaxExamCnt());
        exam.setShowSubjectType(1);
        exam.setSort(100);
        exam.setCreator(operator);
        exam.setOperator(operator);
        exam.setTenantCode(tenant);
        exam.setIsDeleted(0);
        examMapper.insert(exam);
        insertLinks(exam.getId(), refs, operator, tenant);
        return exam.getId();
    }

    /**
     * 编辑草稿（R5 补）：仅草稿可改；已发布/已有绑定的卷不允许（避免改题影响已发布卷与已作答记录）。
     * 校验口径与新建一致（所属课程、题目合法去重、总分重算、时长/阅卷方式/次数上限），题目关联整组重建。
     */
    @Transactional(rollbackFor = Exception.class)
    public void updateDraft(Long examId, PaperSaveRequest req) {
        LoginUser user = UserContext.require();
        ExamExamination exam = examMapper.selectById(examId);
        if (exam == null) {
            throw BizException.of("试卷不存在");
        }
        requireExamManage(exam, user);
        if (exam.getStatus() != null && exam.getStatus() == 1) {
            throw BizException.of("已发布的试卷不能编辑，请先撤回（或调整发布）");
        }
        // 课程归属校验与新建一致
        if (req.getCourseId() == null) {
            throw BizException.of("请选择所属课程");
        }
        if (!canManageCourse(req.getCourseId(), user)) {
            throw BizException.forbidden("只能管理自己的课程");
        }
        List<SubjectRef> refs = resolveSubjects(req);
        int totalScore = sumScore(refs);

        String operator = UserContext.get() == null ? "system" : UserContext.get().getUsername();
        String tenant = UserContext.get() == null ? "" : UserContext.tenant();

        exam.setExaminationName(req.getExaminationName() == null ? "未命名试卷" : req.getExaminationName());
        exam.setType(req.getType() == null ? 0 : req.getType());
        exam.setAttention(req.getAttention());
        exam.setRemark(req.getRemark());
        exam.setTags(req.getTags());
        exam.setCourseId(req.getCourseId());
        exam.setTotalScore(totalScore);
        exam.setExamDurationMinute(req.getDurationMinute() == null ? 60 : req.getDurationMinute());
        exam.setGradeMode(req.getGradeMode() == null ? 0 : req.getGradeMode());
        exam.setMaxExamCnt(req.getMaxExamCnt() == null ? 1 : req.getMaxExamCnt());
        exam.setOperator(operator);
        exam.setUpdateTime(LocalDateTime.now());
        examMapper.updateById(exam);

        // 题目关联整组重建：草稿没有作答记录，物理删除旧关联避免撞唯一索引 (examination_id, sort)，再按顺序插入新行
        examSubjectMapper.deletePhysicallyByExamId(examId);
        insertLinks(examId, refs, operator, tenant);
    }

    /** 解析请求里的题目引用：显式 subjects / 兼容 subjectIds（按单选）/ 随机抽题；题型合法 + 去重保序 + 至少 1 题 */
    private List<SubjectRef> resolveSubjects(PaperSaveRequest req) {
        List<SubjectRef> raw = new ArrayList<>();
        if (req.getSubjects() != null && !req.getSubjects().isEmpty()) {
            raw.addAll(req.getSubjects());
        } else if (req.getSubjectIds() != null && !req.getSubjectIds().isEmpty()) {
            req.getSubjectIds().forEach(id -> raw.add(new SubjectRef(QuestionType.CHOICE, id)));
        } else if (req.getRandomCount() != null && req.getRandomCount() > 0) {
            raw.addAll(randomPick(req.getRandomCount()));
        }
        // 校验题型合法 + 同一题只保留一次（去重保序），避免同一份卷面出现重复题、总分翻倍
        Map<String, SubjectRef> unique = new LinkedHashMap<>();
        for (SubjectRef ref : raw) {
            int t = ref.getType() == null ? 0 : ref.getType();
            if (t < 0 || t > 4) {
                throw BizException.of("不支持的题型：" + t);
            }
            if (ref.getId() == null) {
                throw BizException.of("题目编号不能为空");
            }
            unique.putIfAbsent(t + "#" + ref.getId(), new SubjectRef(t, ref.getId()));
        }
        List<SubjectRef> refs = new ArrayList<>(unique.values());
        if (refs.isEmpty()) {
            throw BizException.of("试卷至少要有一道题");
        }
        return refs;
    }

    /** 校验每道题都存在并按题库分值重算卷面总分 */
    private int sumScore(List<SubjectRef> refs) {
        int totalScore = 0;
        for (SubjectRef ref : refs) {
            QuestionVO q = questionGateway.get(ref.getType() == null ? 0 : ref.getType(), ref.getId());
            if (q == null) {
                throw BizException.of("题目不存在：" + ref);
            }
            totalScore += q.getScore() == null ? 5 : q.getScore();
        }
        return totalScore;
    }

    private void insertLinks(Long examId, List<SubjectRef> refs, String operator, String tenant) {
        int sort = 0;
        for (SubjectRef ref : refs) {
            ExamExaminationSubject link = new ExamExaminationSubject();
            link.setExaminationId(examId);
            link.setSubjectId(ref.getId());
            link.setSubjectType(ref.getType() == null ? 0 : ref.getType());
            link.setSort(++sort);
            link.setCreator(operator);
            link.setOperator(operator);
            link.setTenantCode(tenant);
            link.setIsDeleted(0);
            examSubjectMapper.insert(link);
        }
    }

    /** 随机抽题：向题库服务要一批单选题 id（题库不在本服务，不能自己 select） */
    private List<SubjectRef> randomPick(int count) {
        List<Long> ids = questionGateway.randomIds(QuestionType.CHOICE, count);
        if (ids.isEmpty()) {
            throw BizException.of("题库里还没有单选题，无法随机组卷");
        }
        if (ids.size() < count) {
            throw BizException.of("题库单选题数量不足：需要 " + count + " 道，当前只有 " + ids.size() + " 道");
        }
        return ids.stream().map(id -> new SubjectRef(QuestionType.CHOICE, id)).toList();
    }

    // ------------------------------------------------------------ 发布（R3 一次动作）

    /**
     * 发布 = 选班级 + 开考/截止时间（草稿首次发布），或 追加班级/延长截止（已发布卷）。
     * 返回：examId / status / classCount（发布后有效绑定数）/ addedCount / receiverCount / startTime / endTime
     */
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> publish(Long examId, PublishRequest req) {
        LoginUser user = UserContext.require();
        ExamExamination exam = examMapper.selectById(examId);
        if (exam == null) {
            throw BizException.of("试卷不存在");
        }
        requireExamManage(exam, user);
        if (exam.getCourseId() == null) {
            throw BizException.of("试卷未关联课程，不能发布");
        }
        boolean admin = isAdmin(user);
        boolean alreadyPublished = exam.getStatus() != null && exam.getStatus() == 1;

        LinkedHashSet<Long> want = new LinkedHashSet<>();
        if (req != null && req.getClassIds() != null) {
            for (Long cid : req.getClassIds()) {
                if (cid != null) {
                    want.add(cid);
                }
            }
        }
        LocalDateTime now = LocalDateTime.now();
        LocalDateTime startTime = req == null ? null : req.getStartTime();
        LocalDateTime endTime = req == null ? null : req.getEndTime();

        // 当前已有效绑定的班级
        Set<Long> bound = new HashSet<>();
        for (ExamPaperClass pc : paperClassMapper.selectList(new LambdaQueryWrapper<ExamPaperClass>()
                .eq(ExamPaperClass::getExaminationId, examId))) {
            bound.add(pc.getClassId());
        }

        if (!alreadyPublished) {
            if (want.isEmpty()) {
                throw BizException.of("请选择至少一个班级");
            }
            if (endTime == null) {
                throw BizException.of("请设置截止时间");
            }
            if (startTime == null) {
                startTime = now;
            }
            if (!endTime.isAfter(startTime)) {
                throw BizException.of("截止时间必须晚于开考时间");
            }
            if (!endTime.isAfter(now)) {
                throw BizException.of("截止时间必须晚于当前时间");
            }
            int duration = exam.getExamDurationMinute() == null ? 0 : exam.getExamDurationMinute();
            if (duration > 0) {
                LocalDateTime earliest = startTime.withSecond(0).withNano(0).plusMinutes(duration);
                if (endTime.isBefore(earliest)) {
                    throw BizException.of("考试时长为 " + duration + " 分钟，截止时间不能早于 "
                            + earliest.format(MSG_TIME) + "；如需提前收卷，请在试卷列表点「结束考试」");
                }
            }
        } else {
            if (want.isEmpty() && endTime == null) {
                throw BizException.of("请选择要追加的班级或设置新的截止时间");
            }
            if (endTime != null) {
                if (exam.getEndTime() != null && endTime.isBefore(exam.getEndTime())) {
                    throw BizException.of("截止时间只能延长，不能缩短");
                }
                if (!endTime.isAfter(now)) {
                    throw BizException.of("截止时间必须晚于当前时间");
                }
                int duration = exam.getExamDurationMinute() == null ? 0 : exam.getExamDurationMinute();
                if (duration > 0 && (exam.getEndTime() == null || endTime.isAfter(exam.getEndTime()))) {
                    LocalDateTime baseStart = exam.getStartTime() != null ? exam.getStartTime() : now;
                    LocalDateTime earliest = baseStart.withSecond(0).withNano(0).plusMinutes(duration);
                    if (endTime.isBefore(earliest)) {
                        throw BizException.of("考试时长为 " + duration + " 分钟，截止时间不能早于 "
                                + earliest.format(MSG_TIME) + "；如需提前收卷，请在试卷列表点「结束考试」");
                    }
                }
            }
        }

        // 校验班级：存在 → 属于本课程 →（本次新增的）必须是本人教学班且不能是空班
        Map<Long, ClassInnerDTO> classInfo = new LinkedHashMap<>();
        for (Long cid : want) {
            ClassInnerDTO cls = safeClassGet(cid);
            if (cls == null) {
                throw BizException.of("班级不存在");
            }
            if (cls.getCourseId() == null || !cls.getCourseId().equals(exam.getCourseId())) {
                throw BizException.of("班级不属于该课程");
            }
            classInfo.put(cid, cls);
        }
        List<Long> newly = new ArrayList<>();
        for (Long cid : want) {
            if (bound.contains(cid)) {
                continue; // 已绑定的班级幂等跳过（不重复校验人数、不重复通知）
            }
            ClassInnerDTO cls = classInfo.get(cid);
            if (!admin) {
                if (cls.getTeacherId() == null || !cls.getTeacherId().equals(user.getUserId())) {
                    throw BizException.forbidden("只能发布到自己的教学班");
                }
            }
            if (cls.getMemberCount() == null || cls.getMemberCount() <= 0) {
                throw BizException.of("班级「" + cls.getClassName() + "」暂无学生，无法发布");
            }
            newly.add(cid);
        }

        String operator = user.getUsername() == null ? "system" : user.getUsername();
        String tenant = UserContext.tenant() == null ? "" : UserContext.tenant();

        if (!alreadyPublished) {
            exam.setStartTime(startTime);
            exam.setEndTime(endTime);
            exam.setStatus(1);
            exam.setOperator(operator);
            exam.setUpdateTime(now);
            examMapper.updateById(exam);
        } else if (endTime != null) {
            exam.setEndTime(endTime);
            exam.setOperator(operator);
            exam.setUpdateTime(now);
            examMapper.updateById(exam);
        }

        // 写绑定（含班级名称快照）
        List<Long> inserted = new ArrayList<>();
        for (Long cid : newly) {
            ExamPaperClass pc = new ExamPaperClass();
            pc.setExaminationId(examId);
            pc.setClassId(cid);
            pc.setClassName(classInfo.get(cid).getClassName());
            pc.setScoreReleased(0);
            pc.setCreator(operator);
            pc.setCreateTime(now);
            pc.setOperator(operator);
            pc.setUpdateTime(now);
            pc.setIsDeleted(0);
            pc.setTenantCode(tenant);
            try {
                paperClassMapper.insert(pc);
                inserted.add(cid);
            } catch (DuplicateKeyException dup) {
                // 唯一键 uk_paper_class(examination_id, class_id) 不区分 is_deleted：
                // 「撤回后再发布同一班级」时 insert 会撞到已逻辑删除的旧行 → 把它复活为有效绑定（否则被静默吞掉、变成 0 班 0 人）。
                // 复活成功 = 本次确实新增了绑定（照常通知）；复活 0 行 = 并发重复发布，按已绑定幂等跳过、不重复通知。
                String className = classInfo.get(cid).getClassName();
                int revived = paperClassMapper.reviveDeleted(examId, cid, className, operator, now);
                if (revived > 0) {
                    inserted.add(cid);
                }
            }
        }
        newly = inserted;

        // 只对「本次新绑定的班级」发站内通知（重复发布/延长截止不重复通知）
        int receiverCount = 0;
        if (!newly.isEmpty()) {
            receiverCount = notifyPublished(exam, newly, classInfo, operator);
        }

        int classCount = bound.size() + newly.size();
        if (classCount <= 0) {
            // 兜底：绝不允许「已发布但 0 个班级」的卷落库（学生看不到、教师以为发成功）
            throw BizException.of("发布失败：未能绑定到任何班级，请重试");
        }
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("examId", examId);
        out.put("status", exam.getStatus());
        out.put("classCount", classCount);
        out.put("addedCount", newly.size());
        out.put("receiverCount", receiverCount);
        out.put("startTime", exam.getStartTime());
        out.put("endTime", exam.getEndTime());
        return out;
    }

    /** 撤回某班：仅当该班还没有人开考；撤回后若一个班都不剩，试卷回到草稿（学生端不再可见） */
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> recall(Long examId, Long classId) {
        LoginUser user = UserContext.require();
        ExamExamination exam = examMapper.selectById(examId);
        if (exam == null) {
            throw BizException.of("试卷不存在");
        }
        requireExamManage(exam, user);
        if (classId == null) {
            throw BizException.of("请选择要撤回的班级");
        }
        ExamPaperClass bind = paperClassMapper.selectOne(new LambdaQueryWrapper<ExamPaperClass>()
                .eq(ExamPaperClass::getExaminationId, examId)
                .eq(ExamPaperClass::getClassId, classId)
                .last("limit 1"));
        if (bind == null) {
            throw BizException.of("该班级未绑定此试卷");
        }
        List<Long> members = safeMembers(List.of(classId));
        if (!members.isEmpty() && examRecordMapper.countByExamAndUsers(examId, members) > 0) {
            throw BizException.of("该班级已有学生开考，不能撤回");
        }
        paperClassMapper.deleteById(bind.getId());
        Long remaining = paperClassMapper.selectCount(new LambdaQueryWrapper<ExamPaperClass>()
                .eq(ExamPaperClass::getExaminationId, examId));
        int left = remaining == null ? 0 : remaining.intValue();
        if (left == 0 && exam.getStatus() != null && exam.getStatus() == 1) {
            exam.setStatus(0);
            exam.setStartTime(null);
            exam.setEndTime(null);
            exam.setOperator(user.getUsername());
            exam.setUpdateTime(LocalDateTime.now());
            examMapper.updateById(exam);
        }
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("classId", classId);
        out.put("remaining", left);
        out.put("status", exam.getStatus());
        return out;
    }

    /** 某张试卷当前的班级绑定（教师发布弹窗展示已发班级 / 撤回用） */
    public List<PaperBindingVO> listBindings(Long examId) {
        ExamExamination exam = examMapper.selectById(examId);
        if (exam == null) {
            throw BizException.of("试卷不存在");
        }
        LoginUser user = UserContext.get();
        if (user != null && isStaff(user) && !isAdmin(user)) {
            requireExamManage(exam, user);
        }
        List<PaperBindingVO> out = new ArrayList<>();
        for (ExamPaperClass pc : paperClassMapper.selectList(new LambdaQueryWrapper<ExamPaperClass>()
                .eq(ExamPaperClass::getExaminationId, examId)
                .orderByAsc(ExamPaperClass::getId))) {
            PaperBindingVO vo = new PaperBindingVO();
            vo.setId(pc.getId());
            vo.setExaminationId(pc.getExaminationId());
            vo.setClassId(pc.getClassId());
            vo.setClassName(pc.getClassName());
            vo.setScoreReleased(pc.getScoreReleased());
            vo.setScoreReleaseTime(pc.getScoreReleaseTime());
            vo.setCreateTime(pc.getCreateTime());
            out.add(vo);
        }
        return out;
    }

    /** 给新绑定班级的成员发站内消息（「新测验发布：《x》（截止 MM-dd HH:mm）」） */
    private int notifyPublished(ExamExamination exam, List<Long> classIds, Map<Long, ClassInnerDTO> classInfo, String sender) {
        List<Long> receivers = safeMembers(classIds);
        if (receivers.isEmpty()) {
            return 0;
        }
        List<String> names = new ArrayList<>();
        for (Long cid : classIds) {
            ClassInnerDTO c = classInfo.get(cid);
            if (c != null && c.getClassName() != null) {
                names.add(c.getClassName());
            }
        }
        String nameText = String.join("、", names);
        if (nameText.length() > 120) {
            nameText = nameText.substring(0, 120) + "…";
        }
        String deadline = exam.getEndTime() == null ? "" : "（截止 " + exam.getEndTime().format(MSG_TIME) + "）";
        MessageSendRequest msg = new MessageSendRequest();
        msg.setTitle("新测验发布：" + exam.getExaminationName());
        msg.setContent("你所在的班级「" + nameText + "」发布了新测验《" + exam.getExaminationName() + "》"
                + deadline + "，请按时登录作答。");
        msg.setType(1);
        msg.setSender(sender == null ? "system" : sender);
        msg.setReceiverIds(receivers);
        try {
            messageClient.send(msg);
        } catch (Exception e) {
            log.warn("发布试卷发站内消息失败 examId={} : {}", exam.getId(), e.getMessage());
        }
        return receivers.size();
    }

    // ------------------------------------------------------------ 可见性

    /**
     * 学生可见性（R3）：必须已发布，且该卷绑定到了我所在的某个班级。
     * 没绑定任何班级的历史卷（示例考试/演示卷）学生端一律不可见（仅教师/管理员可见）。
     */
    public boolean isVisibleToStudent(ExamExamination exam, Long userId) {
        if (exam == null || exam.getStatus() == null || exam.getStatus() < 1) {
            return false;
        }
        if (userId == null) {
            return false;
        }
        List<ExamPaperClass> binds = paperClassMapper.selectList(new LambdaQueryWrapper<ExamPaperClass>()
                .eq(ExamPaperClass::getExaminationId, exam.getId()));
        if (binds.isEmpty()) {
            return false;
        }
        List<Long> my = safeMyClassIds(userId);
        for (ExamPaperClass pc : binds) {
            if (my.contains(pc.getClassId())) {
                return true;
            }
        }
        return false;
    }

    /**
     * R5 成绩可见性：该生所在班级里，本卷是否有「已发布成绩」的绑定（exam_paper_class.score_released=1）。
     * 学生端交卷后/我的成绩/复盘都靠它决定是否展示分数与正确答案；教师/管理员不受此限。
     */
    public boolean scoreReleasedTo(Long examId, Long userId) {
        if (examId == null || userId == null) {
            return false;
        }
        List<Long> my = safeMyClassIds(userId);
        if (my.isEmpty()) {
            return false;
        }
        Long cnt = paperClassMapper.selectCount(new LambdaQueryWrapper<ExamPaperClass>()
                .eq(ExamPaperClass::getExaminationId, examId)
                .eq(ExamPaperClass::getScoreReleased, 1)
                .in(ExamPaperClass::getClassId, my));
        return cnt != null && cnt > 0;
    }

    // ------------------------------------------------------------ 权限辅助

    /** 试卷管理权：管理员不限；否则必须是自己创建的 或 自己可管理课程下的卷 */
    private void requireExamManage(ExamExamination exam, LoginUser user) {
        if (user == null) {
            throw BizException.forbidden("请先登录");
        }
        if (isAdmin(user)) {
            return;
        }
        if (user.getUsername() != null && user.getUsername().equals(exam.getCreator())) {
            return;
        }
        if (exam.getCourseId() != null && canManageCourse(exam.getCourseId(), user)) {
            return;
        }
        throw BizException.forbidden("只能管理自己的试卷");
    }

    private boolean isAdmin(LoginUser user) {
        return user != null && user.getRoles() != null && user.getRoles().contains("role_admin");
    }

    private boolean isTeacher(LoginUser user) {
        return user != null && user.getRoles() != null && user.getRoles().contains("role_teacher");
    }

    private boolean isStaff(LoginUser user) {
        return user != null
                && user.getRoles() != null
                && user.getRoles().stream().anyMatch(r -> r.contains("admin") || r.contains("teacher"));
    }

    private String joinIds(List<Long> ids) {
        StringBuilder sb = new StringBuilder();
        for (Long id : ids) {
            if (id == null) {
                continue;
            }
            if (sb.length() > 0) {
                sb.append(',');
            }
            sb.append(id.longValue());
        }
        return sb.length() == 0 ? "-1" : sb.toString();
    }

    // ------------------------------------------------------------ 远程调用兜底

    private boolean canManageCourse(Long courseId, LoginUser user) {
        if (isAdmin(user)) {
            return true;
        }
        try {
            Result<Boolean> r = courseClient.canManage(courseId, user.getUserId(), false);
            return r != null && Boolean.TRUE.equals(r.getData());
        } catch (Exception e) {
            log.warn("调用课程服务校验课程归属失败 courseId={} : {}", courseId, e.getMessage());
            throw BizException.serviceUnavailable("课程服务暂不可用，请稍后重试");
        }
    }

    private List<Long> safeMyCourseIds(Long userId) {
        try {
            Result<List<Long>> r = courseClient.myCourseIds(userId);
            if (r == null || r.getData() == null) {
                return List.of();
            }
            return r.getData();
        } catch (Exception e) {
            log.warn("调用课程服务取教师课程失败 userId={} : {}", userId, e.getMessage());
            return List.of();
        }
    }

    /** 调课程服务失败降级：拿不到班级列表时按「无班级」处理（学生看不到任何卷，不把 500 抛给前端） */
    private List<Long> safeMyClassIds(Long userId) {
        try {
            Result<List<Long>> r = courseClassClient.myClassIds(userId);
            if (r == null || r.getData() == null) {
                return List.of();
            }
            return r.getData();
        } catch (Exception e) {
            log.warn("调用课程服务取学生班级失败 userId={} : {}", userId, e.getMessage());
            return List.of();
        }
    }

    private ClassInnerDTO safeClassGet(Long classId) {
        try {
            Result<ClassInnerDTO> r = courseClassClient.get(classId);
            return r == null ? null : r.getData();
        } catch (Exception e) {
            log.warn("调用课程服务取班级失败 classId={} : {}", classId, e.getMessage());
            return null;
        }
    }

    private List<Long> safeMembers(List<Long> classIds) {
        try {
            Result<List<Long>> r = courseClassClient.members(classIds);
            if (r == null || r.getData() == null) {
                return List.of();
            }
            return r.getData();
        } catch (Exception e) {
            log.warn("调用课程服务取班级成员失败 classIds={} : {}", classIds, e.getMessage());
            return List.of();
        }
    }

    // ------------------------------------------------------------ 删除

    @Transactional(rollbackFor = Exception.class)
    public void delete(Long examId) {
        ExamExamination exam = examMapper.selectById(examId);
        if (exam == null) {
            throw BizException.of("试卷不存在");
        }
        LoginUser user = UserContext.get();
        if (user != null) {
            requireExamManage(exam, user);
        }
        if (examRecordMapper.countByExamId(examId) > 0) {
            throw BizException.of("该试卷已有作答记录，不能删除");
        }
        // 检查删除影响行数：并发/重复删除时只有一个请求能删到行，其余必须明确报「试卷不存在」，
        // 而不是静默返回成功（旧实现 deleteById 不看影响行数，10 并发删除会多次返回 200）
        int n = examMapper.deleteById(examId);
        if (n == 0) {
            throw BizException.of("试卷不存在");
        }
        examSubjectMapper.delete(new LambdaQueryWrapper<ExamExaminationSubject>()
                .eq(ExamExaminationSubject::getExaminationId, examId));
        paperClassMapper.delete(new LambdaQueryWrapper<ExamPaperClass>()
                .eq(ExamPaperClass::getExaminationId, examId));
    }
}