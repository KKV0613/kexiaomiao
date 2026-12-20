package com.kexiaomiao.question.dto;

import lombok.Data;

import java.util.List;

/** 统一题目视图：五种题型归一成一个结构给前端，避免前端按 type 拼五套逻辑 */
@Data
public class QuestionVO {

    private Long id;
    /** 0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空 */
    private Integer type;
    private String typeName;
    private Long categoryId;
    private String subjectName;
    private Integer score;
    private Integer level;
    private List<OptionVO> options;
    /** 学生作答时不返回，教师查看/交卷复盘时才返回 */
    private String answer;
    private String analysis;

    @Data
    public static class OptionVO {
        private Long id;
        private String optionName;
        private String optionContent;
    }

    public static String typeName(Integer type) {
        if (type == null) {
            return "未知";
        }
        return switch (type) {
            case 0 -> "单选题";
            case 1 -> "简答题";
            case 2 -> "判断题";
            case 3 -> "多选题";
            case 4 -> "填空题";
            case 5 -> "材料题";
            default -> "未知";
        };
    }
}