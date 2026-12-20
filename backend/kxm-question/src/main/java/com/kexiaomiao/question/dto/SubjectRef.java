package com.kexiaomiao.question.dto;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 题目引用（题型 + id）。
 * 自增主键下 id 只在题型表内唯一，所以任何跨表引用都必须带 type。
 */
@Data
@NoArgsConstructor
@AllArgsConstructor
public class SubjectRef {
    /** 0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空 */
    private Integer type;
    private Long id;
}