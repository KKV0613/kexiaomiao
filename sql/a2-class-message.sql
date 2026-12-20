-- ============================================================================
-- A2 F8：班级 / 邀请码 / 按班发布 / 站内消息
-- 1) kxm_course.course_class        班级（含邀请码，唯一）
-- 2) kxm_course.course_class_member 班级成员（物理删除：退班/被移除后可凭码重新入班）
-- 3) kxm_exam.exam_paper_class      试卷按班发布（唯一键防重复发布）
-- 4) 站内消息复用 kxm_system 既有三表 sys_message / sys_message_receiver / sys_message_read，不新建表
-- 可重复执行：全部 CREATE TABLE IF NOT EXISTS
-- ============================================================================
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS `kxm_course`.`course_class` (
  `id` BIGINT NOT NULL AUTO_INCREMENT,
  `course_id` BIGINT NOT NULL COMMENT '所属课程 exam_course.id',
  `class_name` VARCHAR(64) NOT NULL COMMENT '班级名称',
  `invite_code` VARCHAR(16) NOT NULL COMMENT '邀请码（学生凭码入班）',
  `status` TINYINT NOT NULL DEFAULT 0 COMMENT '0 正常 / 1 已关闭',
  `creator` VARCHAR(128) NOT NULL DEFAULT '',
  `create_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `operator` VARCHAR(128) DEFAULT NULL,
  `update_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `is_deleted` TINYINT NOT NULL DEFAULT 0,
  `tenant_code` VARCHAR(16) NOT NULL DEFAULT '',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_class_invite_code` (`invite_code`),
  KEY `idx_class_course` (`course_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='课程班级（F8/A2）';

CREATE TABLE IF NOT EXISTS `kxm_course`.`course_class_member` (
  `id` BIGINT NOT NULL AUTO_INCREMENT,
  `class_id` BIGINT NOT NULL,
  `course_id` BIGINT NOT NULL,
  `user_id` BIGINT NOT NULL COMMENT '学生 sys_user.id',
  `joined_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_class_member` (`class_id`, `user_id`),
  KEY `idx_member_user` (`user_id`),
  KEY `idx_member_course` (`course_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='班级成员（F8/A2，物理删除）';

CREATE TABLE IF NOT EXISTS `kxm_exam`.`exam_paper_class` (
  `id` BIGINT NOT NULL AUTO_INCREMENT,
  `examination_id` BIGINT NOT NULL COMMENT '试卷 exam_examination.id',
  `class_id` BIGINT NOT NULL COMMENT '班级 kxm_course.course_class.id',
  `creator` VARCHAR(128) NOT NULL DEFAULT '',
  `create_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `operator` VARCHAR(128) DEFAULT NULL,
  `update_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `is_deleted` TINYINT NOT NULL DEFAULT 0,
  `tenant_code` VARCHAR(16) NOT NULL DEFAULT '',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_paper_class` (`examination_id`, `class_id`),
  KEY `idx_paper_class_class` (`class_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='试卷按班发布（F8/A2）';