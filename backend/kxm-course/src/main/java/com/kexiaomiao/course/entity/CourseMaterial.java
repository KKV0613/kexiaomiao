package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 课件元数据（F4）。一条记录对应一份课件；替换文件时 version+1、docId 重新生成。
 * 原始文件在 MinIO，切片在 kb_chunk，向量在 Qdrant（doc_id 关联）。
 */
@Data
@TableName("course_material")
public class CourseMaterial {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long courseId;
    private Long chapterId;
    /** 向量库文档 ID（uuid 十六进制），替换时重新生成，旧 docId 的点会被删掉 */
    private String docId;
    private String fileName;
    /** MinIO 对象键：course/{courseId}/{docId}.{ext}，只由服务端生成，绝不用前端文件名 */
    private String objectKey;
    private String ext;
    private String mime;
    private Long sizeBytes;
    private String sha256;
    private Integer version;
    /** QUEUED / PARSING / INDEXING / SUCCESS / FAILED */
    private String status;

    private Long uploadedBy;
    private String uploaderName;

    private String creator;
    private LocalDateTime createTime;
    private String operator;
    private LocalDateTime updateTime;

    @TableLogic
    private Integer isDeleted;
}
