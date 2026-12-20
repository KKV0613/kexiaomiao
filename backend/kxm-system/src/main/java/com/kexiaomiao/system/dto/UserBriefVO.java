package com.kexiaomiao.system.dto;

import lombok.Data;

/** 用户极简信息（教师下拉、成员 id→姓名） */
@Data
public class UserBriefVO {
    private Long userId;
    private String name;
    private String identifier;
    private String college;
}