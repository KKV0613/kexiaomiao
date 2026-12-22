package com.kexiaomiao.exam.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.exam.dto.PaperBindingVO;
import com.kexiaomiao.exam.dto.PaperSaveRequest;
import com.kexiaomiao.exam.dto.PaperVO;
import com.kexiaomiao.exam.dto.PublishRequest;
import com.kexiaomiao.exam.dto.RecallRequest;
import com.kexiaomiao.exam.entity.ExamExamination;
import com.kexiaomiao.exam.service.PaperService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 试卷：教师只看自己的、学生只看绑定到本班的；管理员不再查看试卷与考试。
 */
@RestController
@RequestMapping("/exam/paper")
@RequiredArgsConstructor
public class PaperController {

    private final PaperService paperService;

    @GetMapping("/page")
    public Result<PageResult<ExamExamination>> page(@RequestParam(defaultValue = "1") long pageNum,
                                                    @RequestParam(defaultValue = "10") long pageSize,
                                                    @RequestParam(required = false) String keyword,
                                                    @RequestParam(required = false) Integer status) {
        forbidAdminOnly();
        return Result.ok(paperService.page(pageNum, pageSize, keyword, status));
    }

    /** 卷面：教师带答案（只能看自己的），学生不带答案 */
    @GetMapping("/{id}")
    public Result<PaperVO> detail(@PathVariable Long id) {
        forbidAdminOnly();
        return Result.ok(paperService.detail(id, isTeacher()));
    }

    @PostMapping
    @RequireRoles({"role_teacher"})
    public Result<Long> create(@Valid @RequestBody PaperSaveRequest request) {
        return Result.ok(paperService.create(request));
    }

    @PutMapping("/{id}")
    @RequireRoles({"role_teacher"})
    public Result<Void> update(@PathVariable Long id, @Valid @RequestBody PaperSaveRequest request) {
        paperService.updateDraft(id, request);
        return Result.ok();
    }

    @PostMapping("/{id}/publish")
    @RequireRoles({"role_teacher"})
    public Result<Map<String, Object>> publish(@PathVariable Long id, @Valid @RequestBody PublishRequest request) {
        return Result.ok(paperService.publish(id, request));
    }

    /** 老师提前收卷：把整张试卷的截止时间设为当前时间，之后不能再开考/作答，进入缺考结算与发布成绩流程 */
    @PostMapping("/{id}/close")
    @RequireRoles({"role_teacher"})
    public Result<Map<String, Object>> closeEarly(@PathVariable Long id) {
        return Result.ok(paperService.closeEarly(id));
    }

    @PostMapping("/{id}/recall")
    @RequireRoles({"role_teacher"})
    public Result<Map<String, Object>> recall(@PathVariable Long id, @Valid @RequestBody RecallRequest request) {
        return Result.ok(paperService.recall(id, request.getClassId()));
    }

    @GetMapping("/{id}/classes")
    public Result<List<PaperBindingVO>> bindings(@PathVariable Long id) {
        forbidAdminOnly();
        return Result.ok(paperService.listBindings(id));
    }

    @DeleteMapping("/{id}")
    @RequireRoles({"role_teacher"})
    public Result<Void> delete(@PathVariable Long id) {
        paperService.delete(id);
        return Result.ok();
    }

    /** 管理员账号（且不同时具备教师/学生身份）不允许访问试卷与考试 */
    private void forbidAdminOnly() {
        var user = UserContext.get();
        if (user == null || user.getRoles() == null) {
            return;
        }
        boolean admin = user.getRoles().stream().anyMatch(r -> r.contains("admin"));
        boolean other = user.getRoles().stream().anyMatch(r -> r.contains("teacher") || r.contains("student"));
        if (admin && !other) {
            throw BizException.forbidden("管理员不查看试卷与考试");
        }
    }

    private boolean isTeacher() {
        var user = UserContext.get();
        if (user == null || user.getRoles() == null) {
            return false;
        }
        return user.getRoles().stream().anyMatch(r -> r.contains("teacher"));
    }
}