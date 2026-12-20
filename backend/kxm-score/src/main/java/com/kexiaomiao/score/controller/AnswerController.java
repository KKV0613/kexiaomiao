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

    @GetMapping("/stats")
    public Result<Map<String, Object>> stats() {
        return Result.ok(answerService.stats());
    }

    /** 成绩管理（教师/管理员）：分页查看所有人的交卷记录 */
    @GetMapping("/records")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<PageResult<RecordVO>> allRecords(@RequestParam(defaultValue = "1") long pageNum,
                                                   @RequestParam(defaultValue = "10") long pageSize,
                                                   @RequestParam(required = false) Long examId) {
        return Result.ok(answerService.pageAllRecords(pageNum, pageSize, examId));
    }
}