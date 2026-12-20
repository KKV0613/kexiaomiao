package com.kexiaomiao.common.web;

import lombok.Data;

import java.io.Serializable;
import java.util.Collections;
import java.util.List;

/**
 * 分页返回体。字段 total / list 与底座 PageHelper 的 PageInfo 对齐，前端无需改字段名。
 */
@Data
public class PageResult<T> implements Serializable {

    private long total;
    private List<T> list;
    private long pageNum;
    private long pageSize;

    public static <T> PageResult<T> of(long total, List<T> list, long pageNum, long pageSize) {
        PageResult<T> p = new PageResult<>();
        p.setTotal(total);
        p.setList(list == null ? Collections.emptyList() : list);
        p.setPageNum(pageNum);
        p.setPageSize(pageSize);
        return p;
    }
}