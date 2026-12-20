package com.kexiaomiao.system.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.system.dto.*;
import com.kexiaomiao.system.service.CohortService;
import com.kexiaomiao.system.service.EduImportService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;
import java.util.Map;

/**
 * 教务基础（R1+R2）：行政班管理 + 学生管理（Excel 导入/换班/重置密码/禁用/搜索）+ 教师 Excel 导入 + 排课模板。
 * 仅管理员可用（/system/** 非公开）。
 */
@RestController
@RequestMapping("/system/cohort")
@RequiredArgsConstructor
@RequireRoles({"role_admin"})
public class CohortController {

    private final CohortService cohortService;
    private final EduImportService eduImportService;

    @GetMapping("/page")
    public Result<PageResult<CohortVO>> page(@RequestParam(defaultValue = "1") long pageNum,
                                             @RequestParam(defaultValue = "10") long pageSize,
                                             @RequestParam(required = false) String keyword) {
        return Result.ok(cohortService.page(pageNum, pageSize, keyword));
    }

    @GetMapping("/list")
    public Result<List<CohortVO>> list() {
        return Result.ok(cohortService.list());
    }

    @PostMapping
    public Result<CohortVO> create(@Valid @RequestBody CohortSaveRequest req) {
        return Result.ok(cohortService.create(req));
    }

    @PutMapping("/{id}")
    public Result<CohortVO> update(@PathVariable Long id, @Valid @RequestBody CohortSaveRequest req) {
        return Result.ok(cohortService.update(id, req));
    }

    @DeleteMapping("/{id}")
    public Result<Void> delete(@PathVariable Long id) {
        cohortService.delete(id);
        return Result.ok();
    }

    @GetMapping("/{id}/students")
    public Result<List<StudentVO>> students(@PathVariable Long id) {
        return Result.ok(cohortService.students(id));
    }

    @GetMapping("/student/page")
    public Result<PageResult<StudentVO>> studentPage(@RequestParam(defaultValue = "1") long pageNum,
                                                     @RequestParam(defaultValue = "10") long pageSize,
                                                     @RequestParam(required = false) String keyword,
                                                     @RequestParam(required = false) Long cohortId) {
        return Result.ok(cohortService.studentPage(pageNum, pageSize, keyword, cohortId));
    }

    @PutMapping("/assign")
    public Result<Void> assign(@RequestBody AssignCohortRequest req) {
        cohortService.assign(req);
        return Result.ok();
    }

    @GetMapping("/teachers")
    public Result<List<UserBriefVO>> teachers() {
        return Result.ok(cohortService.teachers());
    }

    // ================= R2：Excel 导入 / 学生管理 =================

    @PostMapping("/student/import")
    public Result<ImportResultVO> importStudents(@RequestParam("file") MultipartFile file) {
        return Result.ok(eduImportService.importStudents(file));
    }

    @PostMapping("/teacher/import")
    public Result<ImportResultVO> importTeachers(@RequestParam("file") MultipartFile file) {
        return Result.ok(eduImportService.importTeachers(file));
    }

    @PostMapping("/student/{userId}/reset-password")
    public Result<String> resetStudentPassword(@PathVariable Long userId) {
        eduImportService.resetStudentPassword(userId);
        return Result.ok(EduImportService.DEFAULT_PASSWORD);
    }

    @PutMapping("/student/{userId}/status")
    public Result<Void> setStudentStatus(@PathVariable Long userId, @RequestBody Map<String, Integer> body) {
        eduImportService.setStudentStatus(userId, body == null ? 0 : body.get("status"));
        return Result.ok();
    }

    /** 下载导入模板：type=student|teacher|teaching，example=true 带示例行 */
    @GetMapping("/template")
    public ResponseEntity<byte[]> template(@RequestParam(defaultValue = "student") String type,
                                           @RequestParam(defaultValue = "true") boolean example) {
        byte[] bytes = eduImportService.template(type, example);
        String fn = switch (type) {
            case "teacher" -> "教师导入模板.xlsx";
            case "teaching" -> "排课导入模板.xlsx";
            default -> "学生导入模板.xlsx";
        };
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename*=UTF-8''" + fn)
                .contentType(MediaType.APPLICATION_OCTET_STREAM)
                .body(bytes);
    }
}