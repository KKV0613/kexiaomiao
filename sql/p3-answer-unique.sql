-- 同一道题（按题型区分）在一份答卷里只能有一条答案。
-- 起因（R5 修复）：五张题库表（单选/简答/判断/多选/填空）的 id 各自自增，
-- 单选 id=1 与简答 id=1 是两道不同的题。早先唯一键收敛为 (exam_record_id, subject_id) 后，
-- 同时选中跨题型同号题的试卷，学生开考预建答案行就会撞唯一键 500，无法考试。
-- 正确身份是 (exam_record_id, subject_id, type)；题型由服务端按卷面强制写入（前端传错 type 会被拒），
-- 所以不会再出现"传错 type 插出同题第二行"的问题。
-- 幂等性：去重 DELETE 可重跑；DROP/ADD 索引用 information_schema 守卫，重复执行不报错。
USE kxm_exam;
SET NAMES utf8mb4;

-- 0. 历史空题型归 0，避免 NULL 破坏唯一性判断
UPDATE exam_answer SET type = 0 WHERE type IS NULL;

-- 1. 清掉历史重复行（同一答卷 + 同题型 + 同题号），保留 id 最小的那条
DELETE a FROM exam_answer a
JOIN exam_answer b
  ON a.exam_record_id = b.exam_record_id
 AND a.subject_id = b.subject_id
 AND IFNULL(a.type, 0) = IFNULL(b.type, 0)
 AND a.id > b.id;

-- 2. 换唯一键：旧的二元键存在才删
SET @old := (
  SELECT COUNT(*) FROM information_schema.STATISTICS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'exam_answer' AND INDEX_NAME = 'uk_record_sub'
);
SET @sql := IF(@old > 0,
  'ALTER TABLE exam_answer DROP INDEX uk_record_sub',
  'SELECT ''skip: uk_record_sub already absent'' AS info');
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 三元唯一键不存在才加
SET @new := (
  SELECT COUNT(*) FROM information_schema.STATISTICS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'exam_answer' AND INDEX_NAME = 'uk_record_sub_type'
);
SET @sql := IF(@new = 0,
  'ALTER TABLE exam_answer ADD UNIQUE KEY uk_record_sub_type (exam_record_id, subject_id, type)',
  'SELECT ''skip: uk_record_sub_type already exists'' AS info');
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 3. 校验（应返回空集）
SELECT exam_record_id, subject_id, type, COUNT(*) c
FROM exam_answer
GROUP BY exam_record_id, subject_id, type
HAVING c > 1;