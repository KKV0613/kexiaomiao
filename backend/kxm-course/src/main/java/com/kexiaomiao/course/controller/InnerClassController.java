package com.kexiaomiao.course.controller;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.dto.ClassInnerDTO;
import com.kexiaomiao.course.service.ClassService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

/**
 * 服务间内部接口：只给 kxm-exam 用（/inner/** 不在网关路由里，不对外暴露）。
 *
 * kxm-exam 不持有班级表：按班发布要校验班级归属、要拿班级成员发通知、
 * 判学生可见试卷要拿学生所在班级 id，全部走这里。
 */
@RestController
@RequestMapping("/inner/class")
@RequiredArgsConstructor
public class InnerClassController {

    private final ClassService classService;

    @GetMapping("/{id}")
    public Result<ClassInnerDTO> get(@PathVariable Long id) {
        return Result.ok(classService.innerGet(id));
    }

    /** 批量取若干班级的学生 userId（去重） */
    @PostMapping("/members")
    public Result<List<Long>> members(@RequestBody List<Long> classIds) {
        return Result.ok(classService.membersOf(classIds));
    }

    /** 某学生所在全部班级 id */
    @GetMapping("/my-class-ids")
    public Result<List<Long>> myClassIds(@RequestParam Long userId) {
        return Result.ok(classService.myClassIds(userId));
    }
}