package com.kexiaomiao.course.controller;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.service.CourseService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

/**
 * 服务间内部接口：只给 kxm-exam 用（/inner/** 不在网关路由里，不对外暴露）。
 *
 * R3：试卷必须属于「自己的课程」——kxm-exam 不持有课程表，课程归属（owner / 有授课任务）由这里判定。
 */
@RestController
@RequestMapping("/inner/course")
@RequiredArgsConstructor
public class InnerCourseController {

    private final CourseService courseService;

    @GetMapping("/{id}/can-manage")
    public Result<Boolean> canManage(@PathVariable Long id,
                                     @RequestParam Long userId,
                                     @RequestParam(defaultValue = "false") boolean admin) {
        return Result.ok(courseService.canManage(id, userId, admin));
    }

    /** 某教师可管理的课程 id 列表（试卷列表按它过滤：教师只看得到自己课程的卷） */
    @GetMapping("/my-ids")
    public Result<List<Long>> myIds(@RequestParam Long userId) {
        return Result.ok(courseService.manageableCourseIds(userId));
    }
}