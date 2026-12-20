package com.kexiaomiao.exam.dto;

import lombok.Data;

import java.util.List;

/** 新增/编辑题目请求（按 type 落到不同表） */
@Data
public class SubjectSaveRequest {

    /** 0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空 */
    private Integer type;
    private Long categoryId;
    private String subjectName;
    private String answer;
    private Integer score;
    private String analysis;
    private Integer level;
    /** 仅选择题需要 */
    private List<OptionItem> options;

    @Data
    public static class OptionItem {
        private String optionName;
        private String optionContent;
    }
}