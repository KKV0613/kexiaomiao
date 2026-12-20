-- R2.6：学期起始日配置（幂等 DDL）
-- 说明：把「第几周」的推算从写死的启发式改成可配置。
--   start_date 填第 1 周的任意一天即可，系统按「该日期所在周的周一」作为第 1 周开始；
--   没配置的学期，提醒服务仍回退到默认启发式（第一学期 9/1，第二学期次年 2/23）。
CREATE TABLE IF NOT EXISTS `course_term_config` (
  `id`          BIGINT       NOT NULL AUTO_INCREMENT COMMENT '主键',
  `term`        VARCHAR(32)  NOT NULL COMMENT '学期，如 2026-2027-1',
  `start_date`  DATE         NOT NULL COMMENT '学期第 1 周起始日（第 1 周内任意一天，按该周周一算第 1 周）',
  `remark`      VARCHAR(255)          DEFAULT NULL COMMENT '备注，如「2026 秋季学期」',
  `create_time` DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_term` (`term`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='学期起始日配置（用于第几周推算 / 单双周 / 课前提醒）';

INSERT IGNORE INTO `course_term_config` (`term`, `start_date`, `remark`) VALUES
  ('2026-2027-1', '2026-09-01', '2026 秋季学期（默认 9 月 1 日开学）'),
  ('2026-2027-2', '2027-02-23', '2027 春季学期（默认次年 2 月 23 日开学）');