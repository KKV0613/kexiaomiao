package com.kexiaomiao.score.dto;

import lombok.Data;

/** 教师主观题终评请求 */
@Data
public class GradeRequest {
    private Long answerId;
    /** 教师终评分（0 ~ 题目满分） */
    private Integer score;
    /** 教师评语（学生发布后可见） */
    private String comment;
}