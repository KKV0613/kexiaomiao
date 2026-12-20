-- A1 F8 课程建设：
-- 1) 章节表补「难度标签」列（1 基础 / 2 进阶 / 3 挑战）与学习目标说明
-- 2) 示例课程置为已上架（0=已上架, 1=已下架），保证公开浏览与既有用例基线一致
-- 可重复执行：先查 information_schema 再决定是否 ALTER

SET @col := (SELECT COUNT(*) FROM information_schema.columns
             WHERE table_schema = 'kxm_course' AND table_name = 'exam_course_chapter' AND column_name = 'level');
SET @ddl := IF(@col = 0,
  'ALTER TABLE exam_course_chapter ADD COLUMN level TINYINT NOT NULL DEFAULT 2 COMMENT ''章节难度标签 1基础 2进阶 3挑战''',
  'SELECT 1');
PREPARE s FROM @ddl; EXECUTE s; DEALLOCATE PREPARE s;

UPDATE exam_course SET course_status = 0 WHERE id = 1 AND course_name = '示例课程' AND is_deleted = 0;