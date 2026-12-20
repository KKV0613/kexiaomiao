package com.kexiaomiao.course.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.dto.TermConfigSaveRequest;
import com.kexiaomiao.course.dto.TermConfigVO;
import com.kexiaomiao.course.service.TermConfigService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

/**
 * 学期起始日配置（R2.6）。
 * - 所有登录用户可读（列表含「今天第几周」，供教务/教师/学生页展示）；
 * - 仅管理员可增改删。
 */
@RestController
@RequestMapping("/course/term-config")
@RequiredArgsConstructor
public class TermConfigController {

    private final TermConfigService termConfigService;

    @GetMapping("/list")
    public Result<List<TermConfigVO>> list() {
        return Result.ok(termConfigService.list());
    }

    /** 按学期 upsert：已存在则更新起始日与备注，不存在则新增 */
    @PutMapping
    @RequireRoles({"role_admin"})
    public Result<TermConfigVO> save(@Valid @RequestBody TermConfigSaveRequest req) {
        return Result.ok(termConfigService.save(req));
    }

    @DeleteMapping("/{id}")
    @RequireRoles({"role_admin"})
    public Result<Void> delete(@PathVariable Long id) {
        termConfigService.delete(id);
        return Result.ok();
    }
}