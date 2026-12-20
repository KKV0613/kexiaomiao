package com.kexiaomiao.exam.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/**
 * R3 发布试卷请求（取代旧的全局 publish 与 publish/classes）：
 * - 草稿发布：classIds 必填 + endTime 必填（startTime 不传视为立即开考）；
 * - 已发布卷调整：classIds 传「追加的新班级」（可空）+ endTime 传「新的截止时间」（只能延长，可空）。
 */
@Data
public class PublishRequest {

    private List<Long> classIds;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
}