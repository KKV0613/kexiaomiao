package com.kexiaomiao.course.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.dto.ReminderResultVO;
import com.kexiaomiao.course.service.CourseReminderService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;

/**
 * 课前提醒（R2.5）。定时任务每分钟自动跑；这里给管理员留一个手动触发入口，便于演示与排查。
 */
@RestController
@RequestMapping("/course/reminder")
@RequiredArgsConstructor
public class ReminderController {

    private final CourseReminderService reminderService;

    /**
     * 立即执行一次提醒扫描。
     * - at：模拟时间（yyyy-MM-dd HH:mm），不传取当前时间；演示时可传今天某个上课时间点
     * - force：true 时忽略「开课前 10 分钟」窗口，把当天该时间段的课都发一次（已发过的不重复）
     */
    @PostMapping("/run")
    @RequireRoles({"role_admin"})
    public Result<ReminderResultVO> run(@RequestParam(required = false) String at,
                                        @RequestParam(defaultValue = "true") boolean force) {
        LocalDateTime when = null;
        if (at != null && !at.isBlank()) {
            when = LocalDateTime.parse(at.trim(), DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm"));
        }
        return Result.ok(reminderService.runNow(when, force));
    }
}