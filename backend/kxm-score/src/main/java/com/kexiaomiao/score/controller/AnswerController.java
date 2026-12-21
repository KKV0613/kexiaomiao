package com.kexiaomiao.score.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.score.dto.*;
import com.kexiaomiao.score.service.AnswerService;
import com.kexiaomiao.score.service.AutoSubmitJob;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 作答：开始/续答、自动保存、交卷判分、我的成绩、答卷复盘。
 *
 * 权限分工：
 * - 参加考试（start/save/submit）：仅学生；教师与管理员都不参与作答（管理员只做后台监管/成绩查看）
 * - 我的成绩（my-records/stats）：所有登录用户，但只返回自己的
 * - 全量成绩（records）：仅教师 + 管理员
 * - 答卷复盘（record）：学生只能看自己，教师/管理员可看全部（服务层兜底）
 */
@RestController
@RequestMapping("/exam/answer")
@RequiredArgsConstructor
public class AnswerController {

    private final AnswerService answerService;
    private final AutoSubmitJob autoSubmitJob;

    @PostMapping("/start/{examId}")
    @RequireRoles({"role_student"})
    public Result<StartExamVO> start(@PathVariable Long examId) {
        return Result.ok(answerService.start(examId));
    }

    @PostMapping("/save")
    @RequireRoles({"role_student"})
    public Result<Void> save(@Valid @RequestBody AnswerSaveRequest request) {
        answerService.save(request);
        return Result.ok();
    }

    @PostMapping("/submit/{recordId}")
    @RequireRoles({"role_student"})
    public Result<SubmitResultVO> submit(@PathVariable Long recordId) {
        return Result.ok(answerService.submit(recordId));
    }

    /** R3：手动触发一次自动收卷扫描（管理员；演示/测试用，定时任务每 15 秒自动跑一次） */
    @PostMapping("/auto-submit/run")
    @RequireRoles({"role_admin"})
    public Result<Map<String, Object>> runAutoSubmit() {
        return Result.ok(Map.of("processed", autoSubmitJob.scan()));
    }

    @GetMapping("/my-records")
    public Result<List<RecordVO>> myRecords() {
        return Result.ok(answerService.myRecords());
    }

    @GetMapping("/record/{recordId}")
    public Result<RecordDetailVO> recordDetail(@PathVariable Long recordId) {
        return Result.ok(answerService.recordDetail(recordId));
    }

    /**
     * A4 学习诊断事实（仅学生）：只看本人、当前课程、已发布考试。
     * recordId 为空时默认取最近一次已发布考试；传了则诊断指定答卷。
     * withAi=false 时只返回成绩事实与薄弱题（打开学情页首屏用，不调用模型）；默认 true 保持旧口径。
     */
    @GetMapping("/diagnosis")
    @RequireRoles({"role_student"})
    public Result<DiagnosisVO> diagnosis(@RequestParam Long courseId,
                                         @RequestParam(required = false) Long recordId,
                                         @RequestParam(defaultValue = "true") boolean withAi) {
        return Result.ok(answerService.diagnosis(courseId, recordId, withAi));
    }

    /**
     * A4 错题追问 / 整体分析（仅学生）：针对指定已发布考试的第 N 题或整体回答。
     */
    @PostMapping("/diagnosis/ask")
    @RequireRoles({"role_student"})
    public Result<DiagnosisAskVO> askDiagnosis(@RequestBody DiagnosisAskRequest request) {
        return Result.ok(answerService.askDiagnosis(request));
    }

    @GetMapping("/stats")
    @RequireRoles({"role_teacher", "role_student"})
    public Result<Map<String, Object>> stats() {
        return Result.ok(answerService.stats());
    }

    /** 成绩管理（仅教师）：分页查看交卷记录 */
    @GetMapping("/records")
    @RequireRoles({"role_teacher"})
    public Result<PageResult<RecordVO>> allRecords(@RequestParam(defaultValue = "1") long pageNum,
                                                   @RequestParam(defaultValue = "10") long pageSize,
                                                   @RequestParam(required = false) Long examId,
                                                   @RequestParam(required = false) Long classId) {
        return Result.ok(answerService.pageAllRecords(pageNum, pageSize, examId, classId));
    }

    /** R5-3 成绩发布台（教师/管理员）：按试卷×班级列出已交卷数、待复核数、发布状态 */
    @GetMapping("/score-console")
    @RequireRoles({"role_teacher"})
    public Result<List<ScoreConsoleVO>> scoreConsole() {
        return Result.ok(answerService.scoreConsole());
    }

    /** R5-4 班级成绩分析（仅教师）：按试卷×班级，分数段与各题均按得分率口径 */
    @GetMapping("/class-analysis")
    @RequireRoles({"role_teacher"})
    public Result<ClassAnalysisVO> classAnalysis(@RequestParam Long examId, @RequestParam Long classId) {
        return Result.ok(answerService.classAnalysis(examId, classId));
    }

    /** R5-3 教师终评一道主观题（评分 + 教师评语），返回刷新后的答卷详情 */
    @PostMapping("/grade")
    @RequireRoles({"role_teacher"})
    public Result<RecordDetailVO> grade(@RequestBody GradeRequest request) {
        return Result.ok(answerService.grade(request));
    }

    /** R5-3 发布成绩（按试卷×班级；未批完主观题会阻止并提示剩余份数） */
    @PostMapping("/score-release")
    @RequireRoles({"role_teacher"})
    public Result<Void> releaseScore(@RequestBody ScoreReleaseRequest request) {
        answerService.releaseScore(request, true);
        return Result.ok();
    }

    /** R5-3 撤回成绩发布（回到待发布，学生端立即隐藏） */
    @PostMapping("/score-withdraw")
    @RequireRoles({"role_teacher"})
    public Result<Void> withdrawScore(@RequestBody ScoreReleaseRequest request) {
        answerService.releaseScore(request, false);
        return Result.ok();
    }
}