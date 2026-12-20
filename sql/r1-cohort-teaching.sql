-- R1 教务基础（2026-12-18）：
-- 1) 行政班（自然班）表 sys_cohort + sys_user.cohort_id（仅学生归属）
-- 2) 排课/授课任务表 course_teaching（课程 × 教师 × 行政班 × 学期 × 上课时间地点）
-- 可重复执行：CREATE TABLE IF NOT EXISTS + 查 information_schema 再 ALTER

CREATE TABLE IF NOT EXISTS kxm_system.sys_cohort (
  id BIGINT NOT NULL AUTO_INCREMENT,
  cohort_name VARCHAR(64) NOT NULL COMMENT '行政班名称，如 23级计算机软件三班',
  grade VARCHAR(16) DEFAULT NULL COMMENT '年级，如 23级',
  major VARCHAR(64) DEFAULT NULL COMMENT '专业',
  college VARCHAR(64) DEFAULT NULL COMMENT '学院',
  remark VARCHAR(255) DEFAULT NULL,
  status TINYINT NOT NULL DEFAULT 0 COMMENT '0 正常 1 停用',
  creator VARCHAR(128) NOT NULL DEFAULT '',
  create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  operator VARCHAR(128) NOT NULL DEFAULT '',
  update_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  is_deleted TINYINT NOT NULL DEFAULT 0,
  tenant_code VARCHAR(16) NOT NULL DEFAULT 'gitee',
  PRIMARY KEY (id),
  KEY idx_cohort_name (cohort_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='行政班（自然班）';

SET @col := (SELECT COUNT(*) FROM information_schema.columns
             WHERE table_schema = 'kxm_system' AND table_name = 'sys_user' AND column_name = 'cohort_id');
SET @ddl := IF(@col = 0,
  'ALTER TABLE kxm_system.sys_user ADD COLUMN cohort_id BIGINT NULL COMMENT ''行政班 id（仅学生）''',
  'SELECT 1');
PREPARE s FROM @ddl; EXECUTE s; DEALLOCATE PREPARE s;

CREATE TABLE IF NOT EXISTS kxm_course.course_teaching (
  id BIGINT NOT NULL AUTO_INCREMENT,
  course_id BIGINT NOT NULL COMMENT '课程 id',
  course_name VARCHAR(128) NOT NULL DEFAULT '' COMMENT '课程名快照',
  teacher_id BIGINT NOT NULL COMMENT '任课教师 user_id',
  teacher_name VARCHAR(64) NOT NULL DEFAULT '' COMMENT '教师姓名快照',
  cohort_id BIGINT NOT NULL COMMENT '行政班 id',
  cohort_name VARCHAR(64) NOT NULL DEFAULT '' COMMENT '行政班名快照',
  term VARCHAR(32) NOT NULL COMMENT '学期，如 2026-2027-1',
  schedule_desc VARCHAR(128) DEFAULT NULL COMMENT '上课时间地点',
  status TINYINT NOT NULL DEFAULT 0 COMMENT '0 待开课 1 已开教学班',
  class_id BIGINT DEFAULT NULL COMMENT '开出的教学班 id（course_class.id）',
  creator VARCHAR(128) NOT NULL DEFAULT '',
  create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  operator VARCHAR(128) NOT NULL DEFAULT '',
  update_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  is_deleted TINYINT NOT NULL DEFAULT 0,
  tenant_code VARCHAR(16) NOT NULL DEFAULT 'gitee',
  PRIMARY KEY (id),
  KEY idx_teaching_course (course_id),
  KEY idx_teaching_teacher (teacher_id),
  KEY idx_teaching_cohort (cohort_id),
  KEY idx_teaching_term (term)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='排课 / 授课任务';