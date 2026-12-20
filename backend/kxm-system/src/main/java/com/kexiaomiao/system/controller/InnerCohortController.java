package com.kexiaomiao.system.controller;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.system.dto.InnerCohortVO;
import com.kexiaomiao.system.dto.InnerUserInfoVO;
import com.kexiaomiao.system.dto.UserBriefVO;
import com.kexiaomiao.system.service.CohortService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

/**
 * 教务基础内部接口（R1+R2）：只给 kxm-course 等内部服务 Feign 调用，/inner/** 不经网关暴露。
 */
@RestController
@RequestMapping("/inner/cohort")
@RequiredArgsConstructor
public class InnerCohortController {

    private final CohortService cohortService;

    @GetMapping("/{id}")
    public Result<InnerCohortVO> get(@PathVariable Long id) {
        return Result.ok(cohortService.innerGet(id));
    }

    @GetMapping("/user-info")
    public Result<InnerUserInfoVO> userInfo(@RequestParam Long userId) {
        return Result.ok(cohortService.innerUserInfo(userId));
    }

    @GetMapping("/{id}/student-ids")
    public Result<List<Long>> studentIds(@PathVariable Long id) {
        return Result.ok(cohortService.innerStudentIds(id));
    }

    /** R2：全部行政班（排课 Excel 导入按班名匹配） */
    @GetMapping("/list")
    public Result<List<InnerCohortVO>> list() {
        return Result.ok(cohortService.innerList());
    }

    /** R2：全部教师（排课 Excel 导入按姓名/工号匹配，排课表单下拉） */
    @GetMapping("/teacher-list")
    public Result<List<UserBriefVO>> teacherList() {
        return Result.ok(cohortService.teachers());
    }
}