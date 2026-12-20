-- ============================================================================
-- R5-1：阅卷与成绩发布 schema 补丁（幂等 DDL，在 kxm_exam 库执行）
--   1) exam_answer           加主观题评分字段（AI 建议分/维度/评语/建议、教师终评分/评语、批阅状态），score 列 TINYINT→INT
--   2) exam_examination_record 加整卷批阅状态、客观题/主观题分项合计
--   3) 新表 exam_score_task   主观题 AI 评分任务状态机（一题一条，uk_answer 防重）
-- 说明：R3 已加过 exam_examination.grade_mode 与 exam_paper_class.score_released/score_release_time/class_name，本脚本不重复加
-- 用法：mysql --default-character-set=utf8mb4 -uroot -p kxm_exam -e "source sql/r5-score-schema.sql"
-- 幂等：可重复执行，不丢数据；全是加列/加表/放宽类型，旧代码不认新列也能跑
-- 回滚点：git tag baseline-2026-12-20
-- ============================================================================
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS `kxm_r5_add_col`;
DELIMITER $$
CREATE PROCEDURE `kxm_r5_add_col`(IN tbl VARCHAR(64), IN col VARCHAR(64), IN ddl VARCHAR(2048))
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

-- ----------------------------------------------------------------------------
-- 1) exam_answer：主观题评分字段
--    grade_status：0 待评分 / 1 AI 评分中 / 2 AI 已评待复核 / 3 已批完
--    默认 3，历史数据（客观题与已判题）自动视为已批完
-- ----------------------------------------------------------------------------
CALL `kxm_r5_add_col`('exam_answer', 'ai_score',
  '`ai_score` INT NULL COMMENT ''AI 建议分（主观题）'' AFTER `score`');
CALL `kxm_r5_add_col`('exam_answer', 'ai_dimensions',
  '`ai_dimensions` TEXT NULL COMMENT ''AI 维度分明细 JSON（知识准确/逻辑完整/表达规范）'' AFTER `ai_score`');
CALL `kxm_r5_add_col`('exam_answer', 'ai_comment',
  '`ai_comment` VARCHAR(1000) NULL COMMENT ''AI 评语'' AFTER `ai_dimensions`');
CALL `kxm_r5_add_col`('exam_answer', 'ai_suggestion',
  '`ai_suggestion` VARCHAR(1000) NULL COMMENT ''AI 改进建议'' AFTER `ai_comment`');
CALL `kxm_r5_add_col`('exam_answer', 'teacher_score',
  '`teacher_score` INT NULL COMMENT ''教师终评分（提交终评时同步写回 score）'' AFTER `ai_suggestion`');
CALL `kxm_r5_add_col`('exam_answer', 'teacher_comment',
  '`teacher_comment` VARCHAR(1000) NULL COMMENT ''教师评语'' AFTER `teacher_score`');
CALL `kxm_r5_add_col`('exam_answer', 'grade_status',
  '`grade_status` TINYINT NOT NULL DEFAULT 3 COMMENT ''主观题批阅状态：0 待评分 / 1 AI 评分中 / 2 AI 已评待复核 / 3 已批完'' AFTER `mark_status`');

-- score 列放宽到 INT（原 TINYINT 上限 127；MODIFY 天然幂等，保留数据）
ALTER TABLE `exam_answer`
  MODIFY COLUMN `score` INT NULL COMMENT '实际得分（客观题自动判分 / 主观题终评分）';

-- ----------------------------------------------------------------------------
-- 2) exam_examination_record：整卷批阅状态 + 客观/主观分项
--    grading_status：0 已批完（历史数据默认）/ 1 有主观题待批
-- ----------------------------------------------------------------------------
CALL `kxm_r5_add_col`('exam_examination_record', 'grading_status',
  '`grading_status` TINYINT NOT NULL DEFAULT 0 COMMENT ''整卷批阅状态：0 已批完 / 1 有主观题待批'' AFTER `submit_status`');
CALL `kxm_r5_add_col`('exam_examination_record', 'objective_score',
  '`objective_score` INT NULL COMMENT ''客观题合计分'' AFTER `score`');
CALL `kxm_r5_add_col`('exam_examination_record', 'subjective_score',
  '`subjective_score` INT NULL COMMENT ''主观题合计分（AI/教师终评后回写）'' AFTER `objective_score`');

-- ----------------------------------------------------------------------------
-- 3) exam_score_task：主观题 AI 评分任务状态机
--    status：0 待投递 / 1 评分中 / 2 AI 已评待复核 / 3 已完成 / 4 失败待重试
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `exam_score_task` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `answer_id` bigint NOT NULL COMMENT '答题记录 ID（exam_answer.id），一题一条',
  `exam_record_id` bigint NOT NULL COMMENT '考试记录 ID',
  `exam_id` bigint NOT NULL COMMENT '试卷 ID',
  `subject_id` bigint NOT NULL COMMENT '题目 ID',
  `user_id` bigint NOT NULL COMMENT '学生 ID',
  `status` tinyint NOT NULL DEFAULT '0' COMMENT '状态：0 待投递 / 1 评分中 / 2 AI 已评待复核 / 3 已完成 / 4 失败待重试',
  `msg_id` varchar(64) NULL COMMENT '消息幂等键（重复消费不重复写分）',
  `retry_count` int NOT NULL DEFAULT '0' COMMENT '已重试次数（上限 3，超限转人工复核）',
  `last_error` varchar(500) NULL COMMENT '最近一次失败原因',
  `creator` varchar(128) NOT NULL DEFAULT 'system' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_answer` (`answer_id`),
  KEY `idx_status` (`status`),
  KEY `idx_record` (`exam_record_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='主观题 AI 评分任务（状态机）';

DROP PROCEDURE IF EXISTS `kxm_r5_add_col`;