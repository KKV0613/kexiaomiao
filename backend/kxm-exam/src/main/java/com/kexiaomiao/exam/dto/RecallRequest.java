package com.kexiaomiao.exam.dto;

import jakarta.validation.constraints.NotNull;
import lombok.Data;

/** R3 撤回：把某张试卷从某个班级撤回（仅当该班还没有学生开考） */
@Data
public class RecallRequest {

    @NotNull(message = "请选择要撤回的班级")
    private Long classId;
}