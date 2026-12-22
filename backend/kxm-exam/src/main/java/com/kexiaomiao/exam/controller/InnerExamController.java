package com.kexiaomiao.exam.controller;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.exam.dto.ExamInnerDTO;
import com.kexiaomiao.exam.entity.ExamExamination;
import com.kexiaomiao.exam.entity.ExamExaminationSubject;
import com.kexiaomiao.exam.mapper.ExamExaminationMapper;
import com.kexiaomiao.exam.mapper.ExamExaminationSubjectMapper;
import com.kexiaomiao.exam.service.PaperService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.ArrayList;
import java.util.List;

/**
 * 服务间内部接口：只给 kxm-score 用（/inner/** 不在网关路由里，不对外暴露）。
 *
 * <p>成绩服务判分需要"试卷名 + 总分 + 卷面题目引用"，但它不持有试卷表，
 * 所以由测验服务在这里按 id 交付，避免两个服务直连同一张表。
 */
@RestController
@RequestMapping("/inner/exam")
@RequiredArgsConstructor
public class InnerExamController {

    private final ExamExaminationMapper examMapper;
    private final ExamExaminationSubjectMapper examSubjectMapper;
    private final PaperService paperService;

    @GetMapping("/{id}")
    public Result<ExamInnerDTO> get(@PathVariable Long id) {
        ExamExamination exam = examMapper.selectById(id);
        return Result.ok(exam == null ? null : toDTO(exam));
    }

    /**
     * 学生能否作答该试卷（按班发布，A2）：已发布 且（未绑定班级 或 学生在本卷绑定的某个班里）。
     * kxm-score 的 start 在「已发布」校验之后调这里，防止学生绕过列表直接按 id 开考别的班的卷。
     */
    @GetMapping("/{id}/allowed")
    public Result<Boolean> allowed(@PathVariable Long id, @RequestParam Long userId) {
        ExamExamination exam = examMapper.selectById(id);
        if (exam == null || exam.getStatus() == null || exam.getStatus() < 1) {
            return Result.ok(false);
        }
        return Result.ok(paperService.isVisibleToStudent(exam, userId));
    }

    /**
     * R5 成绩是否已对该生发布：该生所在班级的绑定里有 score_released=1。
     * kxm-score 的提交响应 / 我的成绩 / 复盘 / 统计用它做脱敏（未发布不返回分数与正确答案）。
     */
    @GetMapping("/{id}/score-released")
    public Result<Boolean> scoreReleased(@PathVariable Long id, @RequestParam Long userId) {
        return Result.ok(paperService.scoreReleasedTo(id, userId));
    }

    /** 批量取（成绩列表要显示每份答卷对应的试卷名，避免 N+1 次 Feign 调用） */
    @PostMapping("/batch")
    public Result<List<ExamInnerDTO>> batch(@RequestBody List<Long> ids) {
        if (ids == null || ids.isEmpty()) {
            return Result.ok(List.of());
        }
        List<ExamInnerDTO> list = new ArrayList<>();
        for (ExamExamination exam : examMapper.selectBatchIds(ids)) {
            list.add(toDTO(exam));
        }
        return Result.ok(list);
    }

    /** R5-3 成绩发布台：教师看自己教的班级绑定，管理员看全部（kxm-score 补交卷数/待批改数） */
    @GetMapping("/score-console")
    public Result<List<com.kexiaomiao.exam.dto.ScoreConsoleBindingVO>> scoreConsole(
            @RequestParam("teacherId") Long teacherId,
            @RequestParam(value = "admin", defaultValue = "false") boolean admin) {
        return Result.ok(paperService.scoreConsole(teacherId, admin));
    }

    /** 学生端：该生所在班级已发布成绩的试卷绑定（kxm-score 用来合成缺考记录） */
    @GetMapping("/student-released")
    public Result<List<com.kexiaomiao.exam.dto.ScoreConsoleBindingVO>> studentReleased(@RequestParam("userId") Long userId) {
        return Result.ok(paperService.studentReleasedBindings(userId));
    }

    /** 题目是否被任意未删除试卷（草稿/已发布）引用：题库服务改/删题目前的保护检查 */
    @GetMapping("/subject-referenced")
    public Result<Boolean> subjectReferenced(@RequestParam int type, @RequestParam Long id) {
        List<ExamExaminationSubject> links = examSubjectMapper.selectList(
                new LambdaQueryWrapper<ExamExaminationSubject>()
                        .eq(ExamExaminationSubject::getSubjectId, id));
        List<Long> examIds = links.stream()
                .filter(l -> (l.getSubjectType() == null ? 0 : l.getSubjectType()) == type)
                .map(ExamExaminationSubject::getExaminationId)
                .distinct()
                .toList();
        if (examIds.isEmpty()) {
            return Result.ok(false);
        }
        Long cnt = examMapper.selectCount(new LambdaQueryWrapper<ExamExamination>()
                .in(ExamExamination::getId, examIds));
        return Result.ok(cnt != null && cnt > 0);
    }

    private ExamInnerDTO toDTO(ExamExamination exam) {
        ExamInnerDTO dto = new ExamInnerDTO();
        dto.setId(exam.getId());
        dto.setExaminationName(exam.getExaminationName());
        dto.setCourseId(exam.getCourseId());
        dto.setType(exam.getType());
        dto.setStatus(exam.getStatus());
        dto.setTotalScore(exam.getTotalScore());
        dto.setDurationMinute(exam.getExamDurationMinute());
        dto.setMaxExamCnt(exam.getMaxExamCnt());
        dto.setStartTime(exam.getStartTime());
        dto.setEndTime(exam.getEndTime());
        dto.setGradeMode(exam.getGradeMode());

        List<ExamInnerDTO.SubjectLink> links = new ArrayList<>();
        for (ExamExaminationSubject link : examSubjectMapper.selectList(
                new LambdaQueryWrapper<ExamExaminationSubject>()
                        .eq(ExamExaminationSubject::getExaminationId, exam.getId())
                        .orderByAsc(ExamExaminationSubject::getSort))) {
            ExamInnerDTO.SubjectLink l = new ExamInnerDTO.SubjectLink();
            l.setType(link.getSubjectType() == null ? 0 : link.getSubjectType());
            l.setId(link.getSubjectId());
            l.setSort(link.getSort());
            links.add(l);
        }
        dto.setSubjects(links);
        return dto;
    }
}