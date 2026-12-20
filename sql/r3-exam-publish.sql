-- R3：试卷发布重构（幂等 DDL，在 kxm_exam 库执行）
--   1) exam_examination 加：grade_mode（阅卷方式 0 人工 / 1 AI 辅助）、source（0 手动 / 1 文件导入）、source_file
--   2) exam_paper_class 加：score_released / score_release_time / class_name（冗余展示，R5 成绩发布用）
-- 用法：mysql --default-character-set=utf8mb4 kxm_exam -e "source sql/r3-exam-publish.sql"

DROP PROCEDURE IF EXISTS `kxm_r3_add_col`;
DELIMITER $$
CREATE PROCEDURE `kxm_r3_add_col`(IN tbl VARCHAR(64), IN col VARCHAR(64), IN ddl VARCHAR(1024))
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.COLUMNS
                 WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = tbl AND COLUMN_NAME = col) THEN
    SET @s = CONCAT('ALTER TABLE `', tbl, '` ADD COLUMN ', ddl);
    PREPARE st FROM @s;
    EXECUTE st;
    DEALLOCATE PREPARE st;
  END IF;
END$$
DELIMITER ;

CALL `kxm_r3_add_col`('exam_examination', 'grade_mode',
  '`grade_mode` TINYINT NOT NULL DEFAULT 0 COMMENT ''阅卷方式：0 主观题人工阅 / 1 主观题 AI 辅助评分'' AFTER `exam_duration_minute`');
CALL `kxm_r3_add_col`('exam_examination', 'source',
  '`source` TINYINT NOT NULL DEFAULT 0 COMMENT ''组卷来源：0 手动组卷 / 1 文件导入'' AFTER `grade_mode`');
CALL `kxm_r3_add_col`('exam_examination', 'source_file',
  '`source_file` VARCHAR(255) NULL COMMENT ''文件导入时的来源文件名'' AFTER `source`');

CALL `kxm_r3_add_col`('exam_paper_class', 'score_released',
  '`score_released` TINYINT NOT NULL DEFAULT 0 COMMENT ''成绩是否已对该班发布：0 未发布 / 1 已发布'' AFTER `class_id`');
CALL `kxm_r3_add_col`('exam_paper_class', 'score_release_time',
  '`score_release_time` DATETIME NULL COMMENT ''成绩发布时间'' AFTER `score_released`');
CALL `kxm_r3_add_col`('exam_paper_class', 'class_name',
  '`class_name` VARCHAR(128) NULL COMMENT ''班级名称快照（冗余展示）'' AFTER `score_release_time`');

DROP PROCEDURE IF EXISTS `kxm_r3_add_col`;

-- 历史数据回填：已有绑定的班级名称快照
UPDATE `exam_paper_class` pc
  JOIN `kxm_course`.`course_class` cc ON cc.id = pc.class_id
   SET pc.class_name = cc.class_name
 WHERE (pc.class_name IS NULL OR pc.class_name = '')
   AND pc.is_deleted = 0;