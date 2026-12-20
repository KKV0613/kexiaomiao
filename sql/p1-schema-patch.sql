-- ============================================================================
-- P1 阶段 schema 补丁（把 sg-exam 底座"MySQL 8 以前 + 雪花 ID"的假设改成微服务版约定）
-- 执行：mysql --default-character-set=utf8mb4 -uroot -p12345 < p1-schema-patch.sql
-- 幂等性：每一条 DDL 都用 information_schema 守卫 + 动态 SQL 判断，可重复执行不报错、不丢数据
-- ============================================================================
SET NAMES utf8mb4;

-- 1) 底座主键统一由应用侧雪花算法生成，库里没有 AUTO_INCREMENT。
--    改为自增（MODIFY 天然幂等），避免 Long 主键超过 2^53 在 JS 端丢精度。
ALTER TABLE kxm_exam.exam_pictures           MODIFY COLUMN id bigint NOT NULL AUTO_INCREMENT;
ALTER TABLE kxm_exam.exam_subject_choices    MODIFY COLUMN id bigint NOT NULL AUTO_INCREMENT;
ALTER TABLE kxm_exam.exam_subject_fill_blank MODIFY COLUMN id bigint NOT NULL AUTO_INCREMENT;
ALTER TABLE kxm_exam.exam_subject_judgement  MODIFY COLUMN id bigint NOT NULL AUTO_INCREMENT;
ALTER TABLE kxm_exam.exam_subject_material   MODIFY COLUMN id bigint NOT NULL AUTO_INCREMENT;
ALTER TABLE kxm_exam.exam_subject_short_answer MODIFY COLUMN id bigint NOT NULL AUTO_INCREMENT;
ALTER TABLE kxm_system.sys_feedback          MODIFY COLUMN id bigint NOT NULL AUTO_INCREMENT;
ALTER TABLE kxm_system.sys_news              MODIFY COLUMN id bigint NOT NULL AUTO_INCREMENT;
ALTER TABLE kxm_system.sys_student           MODIFY COLUMN id bigint NOT NULL AUTO_INCREMENT;

-- 2) 试卷-题目关联表显式存题型（做题型精确匹配）。列不存在才 ADD。
SET @c := (
  SELECT COUNT(*) FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = 'kxm_exam' AND TABLE_NAME = 'exam_examination_subject' AND COLUMN_NAME = 'subject_type'
);
SET @sql := IF(@c = 0,
  'ALTER TABLE kxm_exam.exam_examination_subject ADD COLUMN subject_type tinyint(1) NOT NULL DEFAULT 0 COMMENT ''题型 0单选1简答2判断3多选4填空'' AFTER subject_id',
  'SELECT ''skip: subject_type already exists'' AS info');
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

UPDATE kxm_exam.exam_examination_subject SET subject_type = 0 WHERE subject_type IS NULL;

-- 3) exam_answer 唯一键从 (record_id, subject_id) 改成三元组 (record_id, subject_id, type)。
--    若旧唯一键 idx_record_sub_id 存在则删除；
--    若最终期望的键 uk_record_sub_type / uk_record_sub 都还不存在则补建（已被 p3 换成 uk_record_sub 时保持不动）。
SET @old_idx := (
  SELECT COUNT(*) FROM information_schema.STATISTICS
  WHERE TABLE_SCHEMA = 'kxm_exam' AND TABLE_NAME = 'exam_answer' AND INDEX_NAME = 'idx_record_sub_id'
);
SET @sql := IF(@old_idx > 0,
  'ALTER TABLE kxm_exam.exam_answer DROP INDEX idx_record_sub_id',
  'SELECT ''skip: idx_record_sub_id already absent'' AS info');
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @uk_type := (
  SELECT COUNT(*) FROM information_schema.STATISTICS
  WHERE TABLE_SCHEMA = 'kxm_exam' AND TABLE_NAME = 'exam_answer' AND INDEX_NAME = 'uk_record_sub_type'
);
SET @uk_sub := (
  SELECT COUNT(*) FROM information_schema.STATISTICS
  WHERE TABLE_SCHEMA = 'kxm_exam' AND TABLE_NAME = 'exam_answer' AND INDEX_NAME = 'uk_record_sub'
);
SET @sql := IF(@uk_type = 0 AND @uk_sub = 0,
  'ALTER TABLE kxm_exam.exam_answer ADD UNIQUE KEY uk_record_sub_type (exam_record_id, subject_id, type)',
  'SELECT ''skip: answer unique key already exists'' AS info');
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 4) 审计字段兜底（MODIFY 幂等，保留表内已有数据）
ALTER TABLE kxm_exam.exam_subject_judgement
    MODIFY COLUMN create_time datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
    MODIFY COLUMN update_time datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP;