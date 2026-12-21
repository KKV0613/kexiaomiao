package com.kexiaomiao.course.controller;

import com.kexiaomiao.api.dto.CourseSaveRequest;
import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.dto.ChapterSaveRequest;
import com.kexiaomiao.course.entity.Course;
import com.kexiaomiao.course.entity.CourseChapter;
import com.kexiaomiao.course.service.CourseService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

/**
 * 课程建设（F8 / A1）：课程列表/详情/章节的读接口支持未登录公开浏览（网关 GET 白名单）；
 * 写接口（建课/编辑/上下架/删除/章节编排）仅管理员与教师，且教师只能动自己的课程（服务层校验归属）。
 */
@RestController
@RequestMapping("/course")
@RequiredArgsConstructor
public class CourseController {

    private final CourseService courseService;

    @GetMapping("/page")
    public Result<PageResult<Course>> page(@RequestParam(defaultValue = "1") long pageNum,
                                           @RequestParam(defaultValue = "10") long pageSize,
                                           @RequestParam(required = false) String courseName,
                                           @RequestParam(required = false) Integer courseStatus,
                                           @RequestParam(required = false) Boolean mine,
                                           @RequestParam(required = false) Boolean joined) {
        return Result.ok(courseService.page(pageNum, pageSize, courseName, courseStatus, mine, joined));
    }

    /** 课程分类目录（公开） */
    @GetMapping("/categories")
    public Result<List<String>> categories() {
        return Result.ok(courseService.categories());
    }

    @GetMapping("/{id}")
    public Result<Course> detail(@PathVariable Long id) {
        return Result.ok(courseService.detail(id));
    }

    @GetMapping("/{id}/chapters")
    public Result<List<CourseChapter>> chapters(@PathVariable Long id) {
        return Result.ok(courseService.chapters(id));
    }

    @PostMapping
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Long> create(@Valid @RequestBody CourseSaveRequest request) {
        return Result.ok(courseService.create(request));
    }

    @PutMapping("/{id}")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Void> update(@PathVariable Long id, @Valid @RequestBody CourseSaveRequest request) {
        courseService.update(id, request);
        return Result.ok();
    }

    @PostMapping("/{id}/publish")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Void> publish(@PathVariable Long id) {
        courseService.publish(id);
        return Result.ok();
    }

    @PostMapping("/{id}/unpublish")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Void> unpublish(@PathVariable Long id) {
        courseService.unpublish(id);
        return Result.ok();
    }

    @DeleteMapping("/{id}")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Void> delete(@PathVariable Long id) {
        courseService.delete(id);
        return Result.ok();
    }

    @PostMapping("/{id}/chapters")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Long> createChapter(@PathVariable Long id, @Valid @RequestBody ChapterSaveRequest request) {
        return Result.ok(courseService.createChapter(id, request));
    }

    @PutMapping("/{id}/chapters/{chapterId}")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Void> updateChapter(@PathVariable Long id, @PathVariable Long chapterId,
                                      @Valid @RequestBody ChapterSaveRequest request) {
        courseService.updateChapter(id, chapterId, request);
        return Result.ok();
    }

    @DeleteMapping("/{id}/chapters/{chapterId}")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Void> deleteChapter(@PathVariable Long id, @PathVariable Long chapterId) {
        courseService.deleteChapter(id, chapterId);
        return Result.ok();
    }
}