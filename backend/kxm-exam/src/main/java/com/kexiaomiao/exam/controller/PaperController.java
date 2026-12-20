package com.kexiaomiao.exam.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.context.UserContext;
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
 * 试卷（R3）：列表（教师只看自己的、管理员看全部、学生只看绑定到本班的）、卷面、
 * 新建（必选所属课程，只落草稿）、发布（选班级 + 开考/截止时间，一次动作）、撤回某班、删除。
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
        return Result.ok(paperService.page(pageNum, pageSize, keyword, status));
    }

    /** 卷面：教师/管理员带答案（只能看自己的，管理员不限），学生不带答案 */
    @GetMapping("/{id}")
    public Result<PaperVO> detail(@PathVariable Long id) {
        return Result.ok(paperService.detail(id, isTeacher()));
    }

    @PostMapping
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Long> create(@Valid @RequestBody PaperSaveRequest request) {
        return Result.ok(paperService.create(request));
    }

    /**
     * 发布（R3）：body { classIds, startTime, endTime }
     * - 草稿首次发布：classIds 必填、endTime 必填且晚于开考时间/当前时间；空班拒绝；非本人教学班拒绝；
     * - 已发布卷：classIds 传追加的新班级（可空）、endTime 只能延长；重复发布幂等不重复通知。
     */
    @PostMapping("/{id}/publish")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Map<String, Object>> publish(@PathVariable Long id, @Valid @RequestBody PublishRequest request) {
        return Result.ok(paperService.publish(id, request));
    }

    /** 撤回某班：仅当该班还没有人开考；撤回后无剩余班级 → 试卷回到草稿 */
    @PostMapping("/{id}/recall")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Map<String, Object>> recall(@PathVariable Long id, @Valid @RequestBody RecallRequest request) {
        return Result.ok(paperService.recall(id, request.getClassId()));
    }

    /** 该试卷当前绑定的班级（教师发布弹窗回显已发班级 / 撤回） */
    @GetMapping("/{id}/classes")
    public Result<List<PaperBindingVO>> bindings(@PathVariable Long id) {
        return Result.ok(paperService.listBindings(id));
    }

    @DeleteMapping("/{id}")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<Void> delete(@PathVariable Long id) {
        paperService.delete(id);
        return Result.ok();
    }

    private boolean isTeacher() {
        var user = UserContext.get();
        if (user == null || user.getRoles() == null) {
            return false;
        }
        return user.getRoles().stream().anyMatch(r -> r.contains("admin") || r.contains("teacher"));
    }
}