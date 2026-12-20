package com.kexiaomiao.exam.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 成绩发布台内部数据（给 kxm-score）：一张试卷 × 一个班级的绑定 + 班级成员。
 * 教师端按 teacherId 过滤，管理员看全部（由 kxm-score 的发布台接口消费并补交卷数/待批改数）。
 */
@Data
public class ScoreConsoleBindingVO {
    private Long bindingId;
    private Long examId;
    private String examName;
    private Long courseId;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    private Long classId;
    private String className;
    private Integer scoreReleased;
    private LocalDateTime scoreReleaseTime;
    private List<Long> memberUserIds;
}