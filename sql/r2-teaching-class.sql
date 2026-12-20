-- R2 教学班 & 排课结构化（可重复执行）：课程与教学班重构 + 多时间段排课 + 教师学院字段
-- 1) course_teaching.slots_json：多时间段（JSON 数组 [{"weekday":1,"sections":"1-2","weeks":"1-16","room":"教A301"}]）
SET @db = 'kxm_course';
SET @tbl = 'course_teaching';
SET @col = 'slots_json';
SET @sql = (SELECT IF(COUNT(*) = 0,
    'ALTER TABLE kxm_course.course_teaching ADD COLUMN slots_json MEDIUMTEXT NULL COMMENT ''多时间段JSON（周次/星期/节次/教室）''',
    'SELECT ''skip course_teaching.slots_json''')
  FROM information_schema.columns WHERE table_schema = @db AND table_name = @tbl AND column_name = @col);
PREPARE st FROM @sql; EXECUTE st; DEALLOCATE PREPARE st;

-- 2) course_class：挂到授课任务（teaching_id 唯一归属，一条授课最多 1 个教学班）、行政班、授课教师
SET @col = 'teaching_id';
SET @sql = (SELECT IF(COUNT(*) = 0,
    'ALTER TABLE kxm_course.course_class ADD COLUMN teaching_id BIGINT NULL COMMENT ''来源授课任务 id''',
    'SELECT ''skip course_class.teaching_id''')
  FROM information_schema.columns WHERE table_schema = @db AND table_name = 'course_class' AND column_name = @col);
PREPARE st FROM @sql; EXECUTE st; DEALLOCATE PREPARE st;

SET @col = 'cohort_id';
SET @sql = (SELECT IF(COUNT(*) = 0,
    'ALTER TABLE kxm_course.course_class ADD COLUMN cohort_id BIGINT NULL COMMENT ''所属行政班 id''',
    'SELECT ''skip course_class.cohort_id''')
  FROM information_schema.columns WHERE table_schema = @db AND table_name = 'course_class' AND column_name = @col);
PREPARE st FROM @sql; EXECUTE st; DEALLOCATE PREPARE st;

SET @col = 'cohort_name';
SET @sql = (SELECT IF(COUNT(*) = 0,
    'ALTER TABLE kxm_course.course_class ADD COLUMN cohort_name VARCHAR(64) NULL COMMENT ''行政班名称快照''',
    'SELECT ''skip course_class.cohort_name''')
  FROM information_schema.columns WHERE table_schema = @db AND table_name = 'course_class' AND column_name = @col);
PREPARE st FROM @sql; EXECUTE st; DEALLOCATE PREPARE st;

SET @col = 'teacher_id';
SET @sql = (SELECT IF(COUNT(*) = 0,
    'ALTER TABLE kxm_course.course_class ADD COLUMN teacher_id BIGINT NULL COMMENT ''授课教师 id''',
    'SELECT ''skip course_class.teacher_id''')
  FROM information_schema.columns WHERE table_schema = @db AND table_name = 'course_class' AND column_name = @col);
PREPARE st FROM @sql; EXECUTE st; DEALLOCATE PREPARE st;

SET @sql = (SELECT IF(COUNT(*) = 0,
    'ALTER TABLE kxm_course.course_class ADD INDEX idx_class_teaching (teaching_id)',
    'SELECT ''skip idx_class_teaching''')
  FROM information_schema.statistics WHERE table_schema = @db AND table_name = 'course_class' AND index_name = 'idx_class_teaching');
PREPARE st FROM @sql; EXECUTE st; DEALLOCATE PREPARE st;

-- 3) sys_user.college：教师注册/导入时的学院（学生学院在行政班 sys_cohort.college）
SET @db2 = 'kxm_system';
SET @col = 'college';
SET @sql = (SELECT IF(COUNT(*) = 0,
    'ALTER TABLE kxm_system.sys_user ADD COLUMN college VARCHAR(64) NULL COMMENT ''所属学院（教师）''',
    'SELECT ''skip sys_user.college''')
  FROM information_schema.columns WHERE table_schema = @db2 AND table_name = 'sys_user' AND column_name = @col);
PREPARE st FROM @sql; EXECUTE st; DEALLOCATE PREPARE st;