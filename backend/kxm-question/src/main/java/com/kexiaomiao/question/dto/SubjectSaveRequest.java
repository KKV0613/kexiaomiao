package com.kexiaomiao.question.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.util.List;

/** 新增/编辑题目请求（按 type 落到不同表） */
@Data
public class SubjectSaveRequest {

    /** 0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空 */
    @NotNull(message = "题型不能为空")
    @Min(value = 0, message = "题型不合法")
    @Max(value = 4, message = "题型不合法")
    private Integer type;
    private Long categoryId;
    @NotBlank(message = "题目名称不能为空")
    private String subjectName;
    @NotBlank(message = "答案不能为空")
    private String answer;
    @Min(value = 1, message = "分值必须在 1-100 之间")
    @Max(value = 100, message = "分值必须在 1-100 之间")
    private Integer score;
    private String analysis;
    @Min(value = 1, message = "难度等级必须在 1-5 之间")
    @Max(value = 5, message = "难度等级必须在 1-5 之间")
    private Integer level;
    /** 仅选择题需要 */
    private List<OptionItem> options;

    @Data
    public static class OptionItem {
        private String optionName;
        private String optionContent;
    }
}