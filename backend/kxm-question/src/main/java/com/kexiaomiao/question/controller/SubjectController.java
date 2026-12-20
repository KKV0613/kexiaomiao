package com.kexiaomiao.question.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.question.dto.QuestionVO;
import com.kexiaomiao.question.dto.SubjectSaveRequest;
import com.kexiaomiao.question.entity.ExamSubjectCategory;
import com.kexiaomiao.question.service.QuestionService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/** 题库：按题型分页、详情、新增、删除、概览（仅管理员与教师可见） */
@RestController
@RequestMapping("/exam/subject")
@RequiredArgsConstructor
@RequireRoles({"role_admin", "role_teacher"})
public class SubjectController {

    private final QuestionService questionService;

    @GetMapping("/page")
    public Result<PageResult<QuestionVO>> page(@RequestParam(defaultValue = "0") int type,
                                               @RequestParam(defaultValue = "1") long pageNum,
                                               @RequestParam(defaultValue = "10") long pageSize,
                                               @RequestParam(required = false) String keyword) {
        return Result.ok(questionService.page(type, pageNum, pageSize, keyword));
    }

    @GetMapping("/stats")
    public Result<Map<String, Object>> stats() {
        return Result.ok(questionService.stats());
    }

    @GetMapping("/categories")
    public Result<List<ExamSubjectCategory>> categories(@RequestParam(defaultValue = "-1") int type) {
        return Result.ok(questionService.categories(type));
    }

    @GetMapping("/{type}/{id}")
    public Result<QuestionVO> detail(@PathVariable int type, @PathVariable Long id) {
        return Result.ok(questionService.require(type, id));
    }

    @PostMapping
    public Result<Long> save(@Valid @RequestBody SubjectSaveRequest request) {
        return Result.ok(questionService.save(request));
    }

    /** 编辑题目：题型不可修改，原地更新并返回最新题目 */
    @PutMapping("/{type}/{id}")
    public Result<QuestionVO> update(@PathVariable int type, @PathVariable Long id,
                                     @Valid @RequestBody SubjectSaveRequest request) {
        return Result.ok(questionService.update(type, id, request));
    }

    @DeleteMapping("/{type}/{id}")
    public Result<Void> delete(@PathVariable int type, @PathVariable Long id) {
        questionService.delete(type, id);
        return Result.ok();
    }
}