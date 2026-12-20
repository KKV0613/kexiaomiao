-- ============================================================
-- F4 课件与知识库管理 · 表结构（幂等，可重复执行）
-- 依据：任务书「知识库管理：上传 PDF/Word/PPT → AI 服务解析、清洗、切分、向量化；
--       管理 Qdrant 向量集合版本与增量更新；监控建库任务状态与失败重试」
--       开题「课件上传通过 RocketMQ 异步解耦，由 AI 服务完成向量入库」
-- 库：kxm_course（课件属于课程域，向量在 Qdrant，对象在 MinIO）
-- ============================================================
USE kxm_course;

-- 1. 课程归属人：teacher 是显示姓名（可空），不能作为权限依据；owner_id 才是用户 ID
SET @col := (SELECT COUNT(*) FROM information_schema.columns
             WHERE table_schema = 'kxm_course' AND table_name = 'exam_course' AND column_name = 'owner_id');
SET @sql := IF(@col = 0,
  'ALTER TABLE exam_course ADD COLUMN owner_id BIGINT NULL COMMENT ''课程归属教师用户ID，NULL 时回退 creator''',
  'SELECT 1');
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 2. 课件元数据（一条记录 = 一份课件；替换文件时 version+1、doc_id 重新生成）
CREATE TABLE IF NOT EXISTS course_material (
  id            BIGINT       NOT NULL AUTO_INCREMENT,
  course_id     BIGINT       NOT NULL,
  chapter_id    BIGINT       NULL,
  doc_id        VARCHAR(64)  NOT NULL COMMENT '向量库文档 ID（uuid5 十六进制），替换时重新生成',
  file_name     VARCHAR(255) NOT NULL,
  object_key    VARCHAR(512) NOT NULL COMMENT 'MinIO 对象键：course/{courseId}/{docId}.{ext}',
  ext           VARCHAR(16)  NOT NULL,
  mime          VARCHAR(128) NULL,
  size_bytes    BIGINT       NOT NULL DEFAULT 0,
  sha256        CHAR(64)     NULL,
  version       INT          NOT NULL DEFAULT 1,
  status        VARCHAR(16)  NOT NULL DEFAULT 'QUEUED' COMMENT 'QUEUED/PARSING/INDEXING/SUCCESS/FAILED',
  uploaded_by   BIGINT       NOT NULL,
  uploader_name VARCHAR(128) NULL,
  creator       VARCHAR(128) NOT NULL,
  create_time   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  operator      VARCHAR(128) NULL,
  update_time   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  is_deleted    TINYINT(1)   NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uk_material_doc (doc_id),
  KEY idx_material_course (course_id, is_deleted, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='课件元数据（F4）';

-- 3. 建库任务（一次上传/重建 = 一条任务；失败可重试，retry_count 累加）
CREATE TABLE IF NOT EXISTS kb_task (
  id          BIGINT       NOT NULL AUTO_INCREMENT,
  material_id BIGINT       NOT NULL,
  doc_id      VARCHAR(64)  NOT NULL,
  course_id   BIGINT       NOT NULL,
  status      VARCHAR(16)  NOT NULL DEFAULT 'QUEUED' COMMENT 'QUEUED/PARSING/INDEXING/SUCCESS/FAILED',
  retry_count INT          NOT NULL DEFAULT 0,
  chunk_count INT          NOT NULL DEFAULT 0,
  error_msg   VARCHAR(512) NULL,
  create_time DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  started_at  DATETIME     NULL,
  finished_at DATETIME     NULL,
  update_time DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_task_material (material_id, id),
  KEY idx_task_status (status, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='知识库构建任务（F4）';

-- 4. 切片明细（Python 切分后回写，供溯源、统计与重建对照）
CREATE TABLE IF NOT EXISTS kb_chunk (
  id              BIGINT      NOT NULL AUTO_INCREMENT,
  doc_id          VARCHAR(64) NOT NULL,
  material_id     BIGINT      NOT NULL,
  course_id       BIGINT      NOT NULL,
  chunk_index     INT         NOT NULL,
  content         MEDIUMTEXT  NOT NULL,
  token_count     INT         NOT NULL DEFAULT 0,
  qdrant_point_id VARCHAR(64) NULL,
  create_time     DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_chunk_doc (doc_id, chunk_index),
  KEY idx_chunk_material (material_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='课件切片明细（F4）';
