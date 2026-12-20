package com.kexiaomiao.course.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.dto.*;
import com.kexiaomiao.course.service.ClassService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

/**
 * 班级与邀请码（F8 / A2）。
 *
 * - 教师/管理员：建班（自动出 8 位邀请码）、班级列表、重置邀请码、删除班级、成员列表、移除成员
 *   （服务层校验"只能管理自己的课程"，管理员不受限）
 * - 学生：凭邀请码入班 / 退班 / 我的班级
 * - 未登录：401（不在网关公开白名单里）
 */
@RestController
@RequestMapping("/course")
@RequiredArgsConstructor
public class ClassController {

    private final ClassService classService;

    @GetMapping("/{courseId}/classes")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<List<ClassVO>> list(@PathVariable Long courseId) {
        return Result.ok(classService.listByCourse(courseId));
    }

    @PostMapping("/{courseId}/classes")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<ClassVO> create(@PathVariable Long courseId, @Valid @RequestBody ClassSaveRequest request) {
        return Result.ok(classService.create(courseId, request));
    }

    @PostMapping("/{courseId}/classes/{classId}/reset-code")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<ClassVO> resetCode(@PathVariable Long courseId, @PathVariable Long classId) {
        return Result.ok(classService.resetCode(courseId, classId));
    }

    @DeleteMapping("/{courseId}/classes/{classId}")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Void> delete(@PathVariable Long courseId, @PathVariable Long classId) {
        classService.delete(courseId, classId);
        return Result.ok();
    }

    @GetMapping("/class/{classId}/members")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<List<ClassMemberVO>> members(@PathVariable Long classId) {
        return Result.ok(classService.members(classId));
    }

    /** R5-3 班级名单（到课册）：已加入 + 未加入（行政班名单对比） */
    @GetMapping("/class/{classId}/roster")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<ClassRosterVO> roster(@PathVariable Long classId) {
        return Result.ok(classService.roster(classId));
    }

    @DeleteMapping("/class/{classId}/members/{userId}")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Void> removeMember(@PathVariable Long classId, @PathVariable Long userId) {
        classService.removeMember(classId, userId);
        return Result.ok();
    }

    @PostMapping("/class/join")
    @RequireRoles({"role_student"})
    public Result<MyClassVO> join(@Valid @RequestBody ClassJoinRequest request) {
        return Result.ok(classService.join(request));
    }

    @PostMapping("/class/{classId}/quit")
    @RequireRoles({"role_student"})
    public Result<Void> quit(@PathVariable Long classId) {
        classService.quit(classId);
        return Result.ok();
    }

    /** 我的班级（学生端） */
    @GetMapping("/class/my")
    public Result<List<MyClassVO>> my() {
        return Result.ok(classService.my());
    }
}