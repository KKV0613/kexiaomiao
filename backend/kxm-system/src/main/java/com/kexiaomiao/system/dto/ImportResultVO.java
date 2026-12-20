package com.kexiaomiao.system.dto;

import lombok.Data;
import java.util.List;

/** Excel 导入结果（学生/教师/排课通用） */
@Data
public class ImportResultVO {
    private int total;
    private int successCount;
    private int failCount;
    private String defaultPassword;
    private List<String> errors;
}
