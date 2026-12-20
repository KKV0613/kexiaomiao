package com.kexiaomiao.score.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

/** 开始作答：返回卷面（不含答案）+ 已保存的作答（断线重连可续答） */
@Data
public class StartExamVO {

    private Long recordId;
    private Long examId;
    private String examName;
    private Integer durationMinute;
    private Integer totalScore;
    private LocalDateTime startTime;
    private LocalDateTime deadline;
    private List<QuestionVO> questions;
    /** "{type}-{subjectId}" -> 已填答案（五张题库表 id 各自自增，必须带题型才不会串题） */
    private Map<String, String> savedAnswers;
}