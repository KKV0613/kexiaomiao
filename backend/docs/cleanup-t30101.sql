USE kxm_exam;
-- 1) 清理 T30101 可见的垃圾试卷（含已软删的历史冒烟卷）及其子表
SET @junk = '3303,3304,3305,3286,3287,3288,3080';
DELETE FROM exam_examination_subject  WHERE examination_id IN (SELECT id FROM exam_examination WHERE id IN (3303,3304,3305,3286,3287,3288,3080) OR is_deleted=1);
DELETE FROM exam_paper_class          WHERE examination_id IN (SELECT id FROM exam_examination WHERE id IN (3303,3304,3305,3286,3287,3288,3080) OR is_deleted=1);
-- 2) 清空所有测试答卷/作答明细/AI评分任务
DELETE FROM exam_score_task;
DELETE FROM exam_answer;
DELETE FROM exam_examination_record;
-- 3) 删除垃圾试卷本体
DELETE FROM exam_examination WHERE id IN (3303,3304,3305,3286,3287,3288,3080) OR is_deleted=1;

USE kxm_course;
-- 4) 移除测试加入的 463（45/46/47 班的成员关系与对应课程成员关系）
DELETE FROM course_class_member WHERE user_id=463 AND class_id IN (45,46,47);
DELETE FROM exam_course_member WHERE user_id=463 AND course_id IN (2717,2898,2900);

USE kxm_system;
-- 5) 清空旧测试站内消息
DELETE FROM sys_message_read;
DELETE FROM sys_message_receiver;
DELETE FROM sys_message;