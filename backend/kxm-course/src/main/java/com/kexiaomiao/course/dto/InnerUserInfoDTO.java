package com.kexiaomiao.course.dto;

import lombok.Data;

import java.util.List;

@Data
public class InnerUserInfoDTO {
    private Long id;
    private String name;
    private String identifier;
    private String college;
    private List<String> roles;
    private Long cohortId;
    private String cohortName;
}