-- R2.5：课前 10 分钟提醒去重表（幂等 DDL）
-- 说明：同一「授课 × 星期+节次 × 日期」只提醒一次，靠唯一键兜底（重复插入直接忽略）
CREATE TABLE IF NOT EXISTS `course_reminder_log` (
  `id`            BIGINT       NOT NULL AUTO_INCREMENT COMMENT '主键',
  `teaching_id`   BIGINT       NOT NULL COMMENT '授课 id（course_teaching.id）',
  `slot_key`      VARCHAR(32)  NOT NULL COMMENT '时间段标识：星期-节次，如 3-1-2',
  `remind_date`   DATE         NOT NULL COMMENT '提醒日期',
  `course_name`   VARCHAR(128)          DEFAULT NULL COMMENT '课程名（留档）',
  `cohort_name`   VARCHAR(128)          DEFAULT NULL COMMENT '行政班名（留档）',
  `receiver_count` INT         NOT NULL DEFAULT 0 COMMENT '实际收到提醒的人数',
  `create_time`   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发送时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_reminder_once` (`teaching_id`, `slot_key`, `remind_date`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='课前提醒发送记录（去重）';