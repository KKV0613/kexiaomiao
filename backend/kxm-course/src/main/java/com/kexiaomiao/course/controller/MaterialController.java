package com.kexiaomiao.course.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.dto.MaterialView;
import com.kexiaomiao.course.service.MaterialService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.util.Map;

/**
 * 课件与知识库（F4）。写操作只对管理员/教师开放，具体归属在 Service 里按课程校验；
 * 读操作对已入课学生开放（按课程上架状态 + 成员关系）。
 */
@RestController
@RequestMapping("/course/material")
@RequiredArgsConstructor
public class MaterialController {

    private final MaterialService materialService;

    @PostMapping("/upload")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<MaterialView> upload(@RequestParam("file") MultipartFile file,
                                       @RequestParam Long courseId,
                                       @RequestParam(required = false) Long chapterId) {
        return Result.ok(materialService.upload(file, courseId, chapterId));
    }

    /** 替换：任务书「上传、替换及删除课件资源」 */
    @PutMapping("/{id}/file")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<MaterialView> replace(@PathVariable Long id,
                                        @RequestParam("file") MultipartFile file) {
        return Result.ok(materialService.replace(id, file));
    }

    @GetMapping("/page")
    public Result<PageResult<MaterialView>> page(@RequestParam Long courseId,
                                                 @RequestParam(required = false) String status,
                                                 @RequestParam(defaultValue = "1") long pageNum,
                                                 @RequestParam(defaultValue = "10") long pageSize) {
        return Result.ok(materialService.page(courseId, status, pageNum, pageSize));
    }

    /** 建库任务监控：管理员看全量，教师只看自己课程 */
    @GetMapping("/task/page")
    public Result<PageResult<MaterialView>> taskPage(@RequestParam(required = false) Long courseId,
                                                     @RequestParam(required = false) String status,
                                                     @RequestParam(defaultValue = "1") long pageNum,
                                                     @RequestParam(defaultValue = "10") long pageSize) {
        return Result.ok(materialService.taskPage(courseId, status, pageNum, pageSize));
    }

    @GetMapping("/{id}")
    public Result<MaterialView> detail(@PathVariable Long id) {
        return Result.ok(materialService.detail(id));
    }

    /** 预签名下载地址（15 分钟），不把 MinIO 密钥暴露给前端 */
    @GetMapping("/{id}/url")
    public Result<Map<String, Object>> downloadUrl(@PathVariable Long id) {
        return Result.ok(materialService.downloadUrl(id));
    }

    @DeleteMapping("/{id}")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Void> delete(@PathVariable Long id) {
        materialService.delete(id);
        return Result.ok();
    }

    /** 失败重建（任务书「监控知识库构建任务执行状态与失败重试」） */
    @PostMapping("/{id}/reindex")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<MaterialView> reindex(@PathVariable Long id) {
        return Result.ok(materialService.reindex(id));
    }
}
