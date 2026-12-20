package com.kexiaomiao.api.dto;

import lombok.Builder;
import lombok.Data;

import java.util.ArrayList;
import java.util.List;

@Data
@Builder
public class MenuVO {

    private Long id;
    private String name;
    private String permission;
    private String path;
    private String component;
    private Long parentId;
    private String icon;
    private String type;
    private String sort;
    private Boolean hideMenu;

    @Builder.Default
    private List<MenuVO> children = new ArrayList<>();
}