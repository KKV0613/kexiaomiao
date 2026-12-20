package com.kexiaomiao.course.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.dto.*;
import com.kexiaomiao.course.service.TeachingService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;

/**
 * 排课 / 我的授课 / 学生课表（R1+R2）。
 * - 管理员：GET /course/teaching/page、POST /course/teaching、PUT /course/teaching/{id}、DELETE /course/teaching/{id}
 *            POST /course/teaching/import（Excel 导入）
 * - 教师：GET /course/teaching/mine（只看到自己的排课）、POST /course/teaching/{id}/open-class（开班，出邀请码）
 * - 学生：GET /course/teaching/timetable（本行政班课表 + 是否已加入）、POST /course/teaching/{id}/join（一键加入本班教学班）
 */
@RestController
@RequestMapping("/course/teaching")
@RequiredArgsConstructor
public class TeachingController {

    private final TeachingService teachingService;

    @GetMapping("/page")
    @RequireRoles({"role_admin"})
    public Result<PageResult<TeachingVO>> page(@RequestParam(defaultValue = "1") long pageNum,
                                               @RequestParam(defaultValue = "10") long pageSize,
                                               @RequestParam(required = false) String keyword,
                                               @RequestParam(required = false) String term) {
        return Result.ok(teachingService.page(pageNum, pageSize, keyword, term));
    }

    @PostMapping
    @RequireRoles({"role_admin"})
    public Result<TeachingVO> create(@Valid @RequestBody TeachingSaveRequest req) {
        return Result.ok(teachingService.create(req));
    }

    @PutMapping("/{id}")
    @RequireRoles({"role_admin"})
    public Result<TeachingVO> update(@PathVariable Long id, @Valid @RequestBody TeachingUpdateRequest req) {
        return Result.ok(teachingService.update(id, req));
    }

    @DeleteMapping("/{id}")
    @RequireRoles({"role_admin"})
    public Result<Void> delete(@PathVariable Long id) {
        teachingService.delete(id);
        return Result.ok();
    }

    /** 排课 Excel 导入：学期、课程、教师、行政班、周次、星期、节次、教室 */
    @PostMapping("/import")
    @RequireRoles({"role_admin"})
    public Result<ImportResultVO> importExcel(@RequestParam("file") MultipartFile file) {
        return Result.ok(teachingService.importExcel(file));
    }

    @GetMapping("/mine")
    @RequireRoles({"role_teacher"})
    public Result<List<TeachingVO>> mine() {
        return Result.ok(teachingService.mine());
    }

    /** 教师开班：一条授课最多 1 个教学班，出 8 位邀请码（仅本行政班学生有效） */
    @PostMapping("/{id}/open-class")
    @RequireRoles({"role_teacher", "role_admin"})
    public Result<TeachingVO> openClass(@PathVariable Long id) {
        return Result.ok(teachingService.openClass(id));
    }

    @GetMapping("/timetable")
    @RequireRoles({"role_student"})
    public Result<List<TimetableVO>> timetable() {
        return Result.ok(teachingService.timetable());
    }

    /** 学生从课表一键加入本班教学班 */
    @PostMapping("/{id}/join")
    @RequireRoles({"role_student"})
    public Result<MyClassVO> join(@PathVariable Long id) {
        return Result.ok(teachingService.joinByTeaching(id));
    }
}