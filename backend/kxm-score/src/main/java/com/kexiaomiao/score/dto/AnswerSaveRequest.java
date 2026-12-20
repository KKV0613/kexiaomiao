package com.kexiaomiao.score.dto;

import jakarta.validation.constraints.NotNull;
import lombok.Data;

/** 保存单题作答（自动保存，不交卷） */
@Data
public class AnswerSaveRequest {

    @NotNull(message = "recordId 不能为空")
    private Long recordId;

    @NotNull(message = "subjectId 不能为空")
    private Long subjectId;

    /** 题型；自增主键下 (recordId, subjectId) 可能重复，必须带 type 定位 */
    private Integer type;

    private String answer;
}