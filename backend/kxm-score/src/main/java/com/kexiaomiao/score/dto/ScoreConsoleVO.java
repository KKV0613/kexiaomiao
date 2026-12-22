package com.kexiaomiao.score.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

/** 教师「成绩发布台」一行：一张试卷 × 一个班级 */
@Data
public class ScoreConsoleVO {
    private Long bindingId;
    private Long examId;
    private String examName;
    private Long courseId;
    private Long classId;
    private String className;
    private Integer memberCount;
    private Integer submittedCount;
    /** 待教师复核的主观题数（grade_status != 3） */
    private Integer pendingReviewCount;
    private Integer scoreReleased;
    private LocalDateTime scoreReleaseTime;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    /** 是否已截止（有截止时间且当前时间已过） */
    private Boolean ended;
    /** 已截止后仍未交卷的班级成员数（缺考，不计入平均分/及格率/优秀率/分数段） */
    private Integer absentCount;
    /** 缺考成员 userId 列表（仅已截止且有缺考时有值） */
    private List<Long> absentUserIds = new ArrayList<>();
}