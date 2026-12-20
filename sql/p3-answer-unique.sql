-- 同一道题在一份答卷里只能有一条答案。
-- 起因：原来唯一键是 (exam_record_id, subject_id, type)，前端只要把 type 传错，
-- 就能给同一题插出第二行，交卷时同一题被判定两次（卷面 5 题，库里 6 行）。
-- 题型本来就由卷面决定，不该参与"答案身份"，所以唯一键收敛为 (exam_record_id, subject_id)。
-- 幂等性：去重 DELETE 可重跑；DROP/ADD 索引用 information_schema 守卫，重复执行不报错。
USE kxm_exam;
SET NAMES utf8mb4;

-- 1. 清掉历史重复行，保留 id 最小的那条
DELETE a FROM exam_answer a
JOIN exam_answer b
  ON a.exam_record_id = b.exam_record_id
 AND a.subject_id = b.subject_id
 AND a.id > b.id;

-- 2. 换唯一键：旧键存在才删
SET @old := (
  SELECT COUNT(*) FROM information_schema.STATISTICS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'exam_answer' AND INDEX_NAME = 'uk_record_sub_type'
);
SET @sql := IF(@old > 0,
  'ALTER TABLE exam_answer DROP INDEX uk_record_sub_type',
  'SELECT ''skip: uk_record_sub_type already absent'' AS info');
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 新键不存在才加
SET @new := (
  SELECT COUNT(*) FROM information_schema.STATISTICS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'exam_answer' AND INDEX_NAME = 'uk_record_sub'
);
SET @sql := IF(@new = 0,
  'ALTER TABLE exam_answer ADD UNIQUE KEY uk_record_sub (exam_record_id, subject_id)',
  'SELECT ''skip: uk_record_sub already exists'' AS info');
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 3. 校验（应返回空集）
SELECT exam_record_id, subject_id, COUNT(*) c
FROM exam_answer
GROUP BY exam_record_id, subject_id
HAVING c > 1;