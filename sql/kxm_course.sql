-- kexiaomiao kxm_course schema (generated from sg-exam init.sql; non-destructive idempotent)
CREATE DATABASE IF NOT EXISTS kxm_course DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE kxm_course;
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- Table structure for exam_course
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_course` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `course_name` varchar(128) NOT NULL DEFAULT '' COMMENT '课程名称',
  `college` varchar(128) DEFAULT NULL COMMENT '学院',
  `major` varchar(128) DEFAULT NULL COMMENT '专业',
  `teacher` varchar(128) DEFAULT NULL COMMENT '老师',
  `course_description` text COMMENT '课程描述',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `image_id` bigint(20) DEFAULT NULL COMMENT '图片 ID',
  `cate_name` varchar(255) DEFAULT NULL COMMENT '类别名称',
  `tags` varchar(255) DEFAULT NULL COMMENT '标签',
  `charge_type` tinyint(1) DEFAULT NULL COMMENT '收费类型：0：免费，1：收费',
  `charge_price` double(10,2) DEFAULT NULL COMMENT '收费价格',
  `level` tinyint(1) DEFAULT '3' COMMENT '难度等级，1~5，默认 3',
  `simple_desc` varchar(255) DEFAULT NULL COMMENT '简短的描述',
  `sort` int(11) NOT NULL DEFAULT '100' COMMENT '排序号',
  `course_status` tinyint(1) NOT NULL DEFAULT '0' COMMENT '课程状态：0：上架，1：下架',
  `attach_id` bigint(20) DEFAULT NULL COMMENT '课件 ID',
  `access_type` tinyint(1) NOT NULL COMMENT '权限控制，0：全部用户，1：指定用户，2：指定部门',
  `image_url` varchar(255) DEFAULT NULL COMMENT '图片 URL',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8 COMMENT='课程信息';

-- ----------------------------
-- Records of exam_course
-- ----------------------------
BEGIN;
INSERT IGNORE INTO `exam_course` (`id`, `course_name`, `college`, `major`, `teacher`, `course_description`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `image_id`, `cate_name`, `tags`, `charge_type`, `charge_price`, `level`, `simple_desc`, `sort`, `course_status`, `attach_id`, `access_type`, `image_url`) VALUES (1, '示例课程', NULL, NULL, NULL, '示例课程', 'admin', '2022-11-26 11:00:04', 'admin', '2024-05-10 13:13:03', 0, 'gitee', 4, NULL, NULL, 0, 0.00, 3, '示例课程', 100, 1, NULL, 0, NULL);
COMMIT;

-- ----------------------------
-- Table structure for exam_course_chapter
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_course_chapter` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `title` varchar(128) NOT NULL DEFAULT '' COMMENT '标题',
  `sort` int(11) DEFAULT NULL COMMENT '序号',
  `course_id` bigint(20) DEFAULT NULL COMMENT '课程 ID',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `chapter_desc` varchar(255) DEFAULT NULL COMMENT '描述',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=7 DEFAULT CHARSET=utf8 COMMENT='课程章表';

-- ----------------------------
-- Records of exam_course_chapter
-- ----------------------------
BEGIN;
INSERT IGNORE INTO `exam_course_chapter` (`id`, `title`, `sort`, `course_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `chapter_desc`) VALUES (1, '单元一 四季美景', 1, 1, 'admin', '2022-11-26 11:00:23', 'admin', '2022-11-26 11:02:24', 0, 'gitee', '单元一 四季美景');
INSERT IGNORE INTO `exam_course_chapter` (`id`, `title`, `sort`, `course_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `chapter_desc`) VALUES (2, '单元二 至情至爱', 2, 1, 'admin', '2022-11-26 11:02:14', 'admin', '2022-11-26 11:02:14', 0, 'gitee', '单元二 至情至爱');
INSERT IGNORE INTO `exam_course_chapter` (`id`, `title`, `sort`, `course_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `chapter_desc`) VALUES (3, '单元三 学习生活', 3, 1, 'admin', '2022-11-26 11:02:37', 'admin', '2022-11-26 11:02:37', 0, 'gitee', '单元三 学习生活');
INSERT IGNORE INTO `exam_course_chapter` (`id`, `title`, `sort`, `course_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `chapter_desc`) VALUES (4, '单元四 人生之舟', 4, 1, 'admin', '2022-11-26 11:02:52', 'admin', '2022-11-26 11:02:52', 0, 'gitee', '单元四 人生之舟');
INSERT IGNORE INTO `exam_course_chapter` (`id`, `title`, `sort`, `course_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `chapter_desc`) VALUES (5, '单元五 动物与人', 5, 1, 'admin', '2022-11-26 11:03:03', 'admin', '2022-11-26 11:03:03', 0, 'gitee', '单元五 动物与人');
INSERT IGNORE INTO `exam_course_chapter` (`id`, `title`, `sort`, `course_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `chapter_desc`) VALUES (6, '单元六 想象之翼', 6, 1, 'admin', '2022-11-26 11:03:17', 'admin', '2022-11-26 11:03:17', 0, 'gitee', '单元六 想象之翼');
COMMIT;

-- ----------------------------
-- Table structure for exam_course_evaluate
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_course_evaluate` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `evaluate_content` varchar(512) NOT NULL DEFAULT '' COMMENT '评价内容',
  `user_id` bigint(20) NOT NULL COMMENT '用户 ID',
  `evaluate_level` int(1) unsigned zerofill DEFAULT '0',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `course_id` bigint(20) NOT NULL COMMENT '课程 ID',
  `operator_name` varchar(16) DEFAULT NULL COMMENT '评论人名称',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_course_id` (`course_id`) COMMENT '课程 ID'
) ENGINE=InnoDB AUTO_INCREMENT=7 DEFAULT CHARSET=utf8 COMMENT='课程评价表';

-- ----------------------------
-- Records of exam_course_evaluate
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_course_knowledge_point
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_course_knowledge_point` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `title` varchar(128) NOT NULL DEFAULT '' COMMENT '知识点标题',
  `sort` int(11) NOT NULL COMMENT '序号',
  `section_id` bigint(20) NOT NULL COMMENT '节 ID',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `content` text COMMENT '知识点内容',
  `learn_hour` int(11) DEFAULT NULL COMMENT '学习时长',
  `video_id` bigint(20) DEFAULT NULL COMMENT '视频 ID',
  `video_name` varchar(255) DEFAULT NULL COMMENT '视频名称',
  `content_type` tinyint(1) NOT NULL DEFAULT '0' COMMENT '节内容类型，0：视频，1：图文',
  `video_url` varchar(255) DEFAULT NULL COMMENT '视频 URL',
  `speech_id` bigint(20) DEFAULT NULL COMMENT '音频 ID',
  `speech_url` varchar(255) DEFAULT NULL COMMENT '音频 URL',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=19 DEFAULT CHARSET=utf8 COMMENT='章节知识点';

-- ----------------------------
-- Records of exam_course_knowledge_point
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_course_member
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_course_member` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `course_id` bigint(20) DEFAULT NULL COMMENT '课程 ID',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `user_id` bigint(20) NOT NULL COMMENT '用户 ID',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_course_id` (`course_id`),
  KEY `idx_user_id` (`user_id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=7 DEFAULT CHARSET=utf8 COMMENT='课程学员表';

-- ----------------------------
-- Records of exam_course_member
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_course_section
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_course_section` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `title` varchar(128) NOT NULL DEFAULT '' COMMENT '标题',
  `sort` int(11) DEFAULT NULL COMMENT '序号',
  `chapter_id` bigint(20) DEFAULT NULL COMMENT '章 ID',
  `learn_hour` int(11) DEFAULT NULL COMMENT '时长',
  `video_id` bigint(20) DEFAULT NULL COMMENT '视频 ID',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `section_desc` varchar(255) DEFAULT NULL COMMENT '描述',
  `video_name` varchar(255) DEFAULT NULL COMMENT '视频名称',
  `content_type` tinyint(1) NOT NULL DEFAULT '0' COMMENT '节内容类型，0：视频，1：图文',
  `content` text COMMENT '节内容',
  `video_url` varchar(255) DEFAULT NULL COMMENT '视频 URL',
  `speech_id` bigint(20) DEFAULT NULL COMMENT '音频 ID',
  `speech_url` varchar(255) DEFAULT NULL COMMENT '音频 URL',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=17 DEFAULT CHARSET=utf8 COMMENT='课程节表';

-- ----------------------------
-- Records of exam_course_section
-- ----------------------------
BEGIN;
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (2, '1．春/朱自清', 1, 1, 1, NULL, 'admin', '2022-11-26 11:03:37', 'admin', '2022-11-26 11:04:28', 0, 'gitee', '1．春/朱自清', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (3, '2．济南的冬天/老舍', 2, 1, 1, NULL, 'admin', '2022-11-26 11:03:50', 'admin', '2022-11-26 11:04:37', 0, 'gitee', '2．济南的冬天/老舍', NULL, 1, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (4, '3．雨的四季/刘湛秋', 3, 1, 1, NULL, 'admin', '2022-11-26 11:04:17', 'admin', '2022-11-26 11:04:17', 0, 'gitee', '3．雨的四季/刘湛秋', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (5, '4．古代诗歌 观沧海/曹操', 4, 1, 1, NULL, 'admin', '2022-11-26 11:06:01', 'admin', '2022-11-26 11:06:01', 0, 'gitee', '4．古代诗歌 观沧海/曹操', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (6, '5．秋天的怀念/史铁生', 1, 2, 1, NULL, 'admin', '2022-11-26 11:06:29', 'admin', '2022-11-26 11:06:29', 0, 'gitee', '5．秋天的怀念/史铁生', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (7, '6．散步/莫怀戚', 2, 2, 1, NULL, 'admin', '2022-11-26 11:06:41', 'admin', '2022-11-26 11:06:41', 0, 'gitee', '6．散步/莫怀戚', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (8, '7．散文诗两首金色花/泰戈尔', 100, 2, 1, NULL, 'admin', '2022-11-26 11:06:54', 'admin', '2022-11-26 11:06:54', 0, 'gitee', '7．散文诗两首金色花/泰戈尔', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (9, '8.《世说新语》两则咏雪', 100, 2, 1, NULL, 'admin', '2022-11-26 11:07:05', 'admin', '2022-11-26 11:07:05', 0, 'gitee', '8.《世说新语》两则咏雪', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (10, '9．从百草园到三味书屋/鲁迅', 1, 3, 1, NULL, 'admin', '2022-11-26 11:07:24', 'admin', '2022-11-26 11:07:24', 0, 'gitee', '9．从百草园到三味书屋/鲁迅', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (11, '10．再塑生命的人/海伦•凯勒', 2, 3, 1, NULL, 'admin', '2022-11-26 11:07:40', 'admin', '2022-11-26 11:07:40', 0, 'gitee', '10．再塑生命的人/海伦•凯勒', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (12, '11．窃读记/林海音', 3, 3, 1, NULL, 'admin', '2022-11-26 11:07:58', 'admin', '2022-11-26 11:07:58', 0, 'gitee', '11．窃读记/林海音', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (13, '12．《论语》十二章', 4, 3, 1, NULL, 'admin', '2022-11-26 11:08:12', 'admin', '2022-11-26 11:08:12', 0, 'gitee', '12．《论语》十二章', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (14, '13．纪念白求恩/毛泽东', 1, 4, 1, NULL, 'admin', '2022-11-26 11:08:42', 'admin', '2022-11-26 11:08:42', 0, 'gitee', '13．纪念白求恩/毛泽东', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (15, '17．猫/郑振铎', 1, 5, 1, NULL, 'admin', '2022-11-26 11:09:05', 'admin', '2022-11-26 11:09:05', 0, 'gitee', '17．猫/郑振铎', NULL, 0, '', NULL, NULL, NULL);
INSERT IGNORE INTO `exam_course_section` (`id`, `title`, `sort`, `chapter_id`, `learn_hour`, `video_id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `section_desc`, `video_name`, `content_type`, `content`, `video_url`, `speech_id`, `speech_url`) VALUES (16, '21．皇帝的新装/安徒生', 1, 6, 1, NULL, 'admin', '2022-11-26 11:09:21', 'admin', '2022-11-26 11:09:21', 0, 'gitee', '21．皇帝的新装/安徒生', NULL, 0, '', NULL, NULL, NULL);
COMMIT;

-- ----------------------------
SET FOREIGN_KEY_CHECKS = 1;
