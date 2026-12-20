-- P1-2 并发修复：同一学生同一试卷只允许存在 1 条「未交卷(active)」作答记录
-- 背景：并发 start 同一考试时，AnswerService.start() 先 select 再 insert，无唯一约束 → 会建出多条 active 记录
-- 方案：生成列 active_key：未交卷时 = "user_id:examination_id"，已交卷时为 NULL；
--      唯一索引对 NULL 不生效，因此不影响「同一人多条历史已交卷记录」
-- 幂等：先检查列/索引是否已存在（通过 information_schema），避免重复执行报错
USE kxm_exam;
SET NAMES utf8mb4;
SET @col_exists := (
  SELECT COUNT(*) FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'exam_examination_record' AND COLUMN_NAME = 'active_key'
);
SET @sql := IF(@col_exists = 0,
  'ALTER TABLE exam_examination_record ADD COLUMN active_key VARCHAR(64) GENERATED ALWAYS AS (CASE WHEN submit_status = 0 THEN CONCAT(user_id, '':'', examination_id) ELSE NULL END) STORED COMMENT ''未交卷作答唯一键（已交卷为 NULL）''',
  'SELECT ''column active_key already exists'' AS info');
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @idx_exists := (
  SELECT COUNT(*) FROM information_schema.STATISTICS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'exam_examination_record' AND INDEX_NAME = 'uk_active_user_exam'
);
SET @sql := IF(@idx_exists = 0,
  'ALTER TABLE exam_examination_record ADD UNIQUE KEY uk_active_user_exam (active_key)',
  'SELECT ''index uk_active_user_exam already exists'' AS info');
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;