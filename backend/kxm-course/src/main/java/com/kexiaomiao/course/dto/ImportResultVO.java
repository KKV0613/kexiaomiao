package com.kexiaomiao.course.dto;

import lombok.Data;
import java.util.List;

/** 排课 Excel 导入结果（R2） */
@Data
public class ImportResultVO {
    private int total;
    private int successCount;
    private int failCount;
    private List<String> errors;
}
