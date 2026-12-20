package com.kexiaomiao.score.support;

/**
 * 题型常量。题库服务与测验/成绩服务共享同一套编码，
 * 放在各自模块里（而不是共享 DTO）是为了让服务之间只有 HTTP 契约，没有代码耦合。
 */
public final class QuestionType {

    /** 单选题 */
    public static final int CHOICE = 0;
    /** 简答题（主观题，进 AI/人工复核） */
    public static final int SHORT_ANSWER = 1;
    /** 判断题 */
    public static final int JUDGEMENT = 2;
    /** 多选题 */
    public static final int MULTI_CHOICE = 3;
    /** 填空题 */
    public static final int FILL_BLANK = 4;

    private QuestionType() {
    }

    public static String name(Integer type) {
        if (type == null) {
            return "未知";
        }
        return switch (type) {
            case CHOICE -> "单选题";
            case SHORT_ANSWER -> "简答题";
            case JUDGEMENT -> "判断题";
            case MULTI_CHOICE -> "多选题";
            case FILL_BLANK -> "填空题";
            default -> "未知";
        };
    }
}