package com.kexiaomiao.score.dto;

import lombok.Data;

import java.util.List;

/**
 * A4 错题追问 / 整体分析请求（学生端「问小喵 · 我的学情」）。
 *
 * <p>身份只从 token/网关上下文取，不接受前端传 studentId；后端仍按本人最近一次已发布考试
 * 重新计算成绩事实，再针对 questionNo 对应的题目（或整体）让模型解释。
 */
@Data
public class DiagnosisAskRequest {

    private Long courseId;
    /** 可选：要分析的已发布考试答卷 id；为空默认最近一次 */
    private Long recordId;
    /** 为空表示整体分析；非空表示针对这次考试的第 N 题追问 */
    private Integer questionNo;
    private String question;
    /** 最近几轮追问上下文，只允许 user / assistant */
    private List<HistoryMessage> history;
    /** 可选：本次追问参考的已解析课件 docId 范围；为空表示整门课程 */
    private List<String> docIds;

    @Data
    public static class HistoryMessage {
        private String role;
        private String content;
    }
}