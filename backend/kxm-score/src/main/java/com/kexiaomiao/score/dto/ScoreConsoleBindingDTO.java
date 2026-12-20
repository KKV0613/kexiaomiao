package com.kexiaomiao.score.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/** 成绩发布台内部传输（与 kxm-exam /inner/exam/score-console 对齐） */
@Data
public class ScoreConsoleBindingDTO {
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