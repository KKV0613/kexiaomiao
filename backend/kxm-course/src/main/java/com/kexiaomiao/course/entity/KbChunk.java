package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 课件切片明细（F4）。由 Python 解析切分后回写，供溯源、统计与重建对照。
 */
@Data
@TableName("kb_chunk")
public class KbChunk {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String docId;
    private Long materialId;
    private Long courseId;
    private Integer chunkIndex;
    private String content;
    /** 字符数近似（中文约 1 字 ≈ 1 token 上界），精确 token 由模型分词决定，不在此处臆造 */
    private Integer tokenCount;
    private String qdrantPointId;

    private LocalDateTime createTime;
}
