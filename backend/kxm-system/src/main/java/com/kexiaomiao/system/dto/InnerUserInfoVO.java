package com.kexiaomiao.system.dto;

import lombok.Data;

import java.util.List;

/** 服务间内部：用户信息 + 角色列表 + 行政班（供 kxm-course 校验教师/学生与课表用） */
@Data
public class InnerUserInfoVO {
    private Long id;
    private String name;
    private String identifier;
    private String college;
    private List<String> roles;
    private Long cohortId;
    private String cohortName;
}