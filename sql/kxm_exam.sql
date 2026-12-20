-- kexiaomiao kxm_exam schema (generated from sg-exam init.sql; non-destructive idempotent)
CREATE DATABASE IF NOT EXISTS kxm_exam DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE kxm_exam;
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- Table structure for exam_answer
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_answer` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `exam_record_id` bigint(20) NOT NULL COMMENT '考试记录 id',
  `subject_id` bigint(20) NOT NULL COMMENT '题目 ID',
  `type` tinyint(1) DEFAULT NULL,
  `answer` varchar(255) DEFAULT NULL COMMENT '答案',
  `answer_type` tinyint(1) NOT NULL DEFAULT '1' COMMENT '答题类型，0：正确，1：错误',
  `score` tinyint(4) DEFAULT NULL COMMENT '实际得分',
  `mark_status` tinyint(1) DEFAULT NULL,
  `start_time` datetime DEFAULT NULL COMMENT '开始时间',
  `end_time` datetime DEFAULT NULL COMMENT '结束时间',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '',
  `mark_operator` varchar(16) DEFAULT '' COMMENT '批改人',
  `speech_play_cnt` bigint(20) DEFAULT NULL COMMENT '语音播放次数',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `idx_record_sub_id` (`exam_record_id`,`subject_id`) USING BTREE,
  KEY `idx_record_id` (`exam_record_id`),
  KEY `idx_answer_type` (`answer_type`),
  KEY `idx_subject_id` (`subject_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='答题表';

-- ----------------------------
-- Records of exam_answer
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_exam_evaluate
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_exam_evaluate` (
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
  `exam_id` bigint(20) NOT NULL COMMENT '考试 ID',
  `operator_name` varchar(16) DEFAULT NULL COMMENT '评论人名称',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_exam_id` (`exam_id`) COMMENT '考试 ID'
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='考试评价表';

-- ----------------------------
-- Records of exam_exam_evaluate
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_examination
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_examination` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `examination_name` varchar(255) DEFAULT NULL COMMENT '考试名称',
  `type` tinyint(1) DEFAULT NULL COMMENT '考试类型',
  `attention` varchar(3000) DEFAULT NULL COMMENT '考试注意事项',
  `start_time` datetime DEFAULT NULL COMMENT '考试开始时间',
  `end_time` datetime DEFAULT NULL COMMENT '考试结束时间',
  `total_score` int(11) NOT NULL COMMENT '总分',
  `status` tinyint(1) DEFAULT NULL COMMENT '考试状态',
  `image_id` bigint(20) DEFAULT NULL COMMENT '图片 ID',
  `course_id` bigint(20) DEFAULT NULL COMMENT '课程',
  `remark` varchar(255) DEFAULT NULL COMMENT '备注',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `sort` int(10) unsigned zerofill NOT NULL COMMENT '排序',
  `tags` varchar(255) DEFAULT '' COMMENT '标签，多个逗号分隔',
  `answer_type` tinyint(1) unsigned zerofill NOT NULL DEFAULT '0' COMMENT '答题模式，0：展示全部题目，1：上一题、下一题模式',
  `access_type` tinyint(1) NOT NULL COMMENT '权限控制，0：全部用户，1：指定用户，2：指定部门',
  `max_exam_cnt` int(10) NOT NULL DEFAULT '0' COMMENT '最大考试次数，默认 0 不限制',
  `image_url` varchar(255) DEFAULT NULL COMMENT '图片 URL',
  `show_subject_type` tinyint(1) NOT NULL DEFAULT '0' COMMENT '出题模式，0：顺序出题，1：随机出题',
  `exam_duration_minute` int(10) NOT NULL DEFAULT '0' COMMENT '考试时长，单位：分钟',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_exam_id` (`examination_name`) COMMENT '考试名称',
  KEY `idx_type` (`type`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8 COMMENT='考试信息表';

-- ----------------------------
-- Records of exam_examination
-- ----------------------------
BEGIN;
INSERT IGNORE INTO `exam_examination` (`id`, `examination_name`, `type`, `attention`, `start_time`, `end_time`, `total_score`, `status`, `image_id`, `course_id`, `remark`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`, `tags`, `answer_type`, `access_type`, `max_exam_cnt`, `image_url`, `show_subject_type`, `exam_duration_minute`) VALUES (1, '示例考试', 0, '示例考试', '2023-11-13 14:22:02', '2025-11-20 14:22:02', 25, 1, 3, 1, '示例考试', 'admin', '2022-11-13 14:22:55', 'admin', '2024-05-10 13:12:44', 0, 'gitee', 0000000001, '语文', 0, 0, 0, NULL, 0, 0);
COMMIT;

-- ----------------------------
-- Table structure for exam_examination_favorites
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_examination_favorites` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `examination_id` bigint(20) NOT NULL COMMENT '考试 ID',
  `user_id` bigint(20) NOT NULL COMMENT '用户 ID',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='用户收藏考试表';

-- ----------------------------
-- Records of exam_examination_favorites
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_examination_member
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_examination_member` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `exam_type` tinyint(1) unsigned zerofill NOT NULL DEFAULT '0' COMMENT '类型，0：课程，1：考试',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `member_type` tinyint(1) NOT NULL COMMENT '成员类型，0：全部用户，1：用户 ID，2：部门',
  `member_id` bigint(20) NOT NULL COMMENT '成员 ID',
  `exam_id` bigint(20) NOT NULL COMMENT '考试/课程 ID',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_type` (`exam_type`),
  KEY `idx_member_id` (`member_id`),
  KEY `idx_member_type` (`member_type`),
  KEY `idx_exam_type` (`exam_type`),
  KEY `idx_exam_id` (`exam_id`)
) ENGINE=InnoDB AUTO_INCREMENT=31 DEFAULT CHARSET=utf8 COMMENT='考试成员表';

-- ----------------------------
-- Records of exam_examination_member
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_examination_record
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_examination_record` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id` bigint(20) NOT NULL COMMENT '用户 id',
  `type` tinyint(1) unsigned zerofill NOT NULL COMMENT '类型',
  `examination_id` bigint(20) NOT NULL COMMENT '考试 ID',
  `start_time` datetime DEFAULT NULL COMMENT '开始时间',
  `end_time` datetime DEFAULT NULL COMMENT '结束时间',
  `score` int(11) DEFAULT NULL COMMENT '成绩',
  `correct_number` int(11) DEFAULT NULL COMMENT '正确题目数量',
  `in_correct_number` int(11) DEFAULT NULL COMMENT '错误题目数量',
  `submit_status` tinyint(1) DEFAULT NULL,
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_user_id` (`user_id`),
  KEY `idx_exam_id` (`examination_id`),
  KEY `idx_type` (`type`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='考试记录表';

-- ----------------------------
-- Records of exam_examination_record
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_examination_subject
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_examination_subject` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `examination_id` bigint(20) DEFAULT NULL COMMENT '考试 ID',
  `subject_id` bigint(20) NOT NULL COMMENT '题目 ID',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `sort` int(2) unsigned zerofill NOT NULL COMMENT '排序',
  `creator` varchar(16) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) unsigned zerofill NOT NULL COMMENT '删除标记 0:正常;1:删除',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `idx_examination_id_sort` (`examination_id`,`sort`) USING BTREE COMMENT '考试 ID+序号',
  KEY `idx_subject_id` (`subject_id`)
) ENGINE=InnoDB AUTO_INCREMENT=6 DEFAULT CHARSET=utf8 COMMENT='考试题目表';

-- ----------------------------
-- Records of exam_examination_subject
-- ----------------------------
BEGIN;
INSERT IGNORE INTO `exam_examination_subject` (`id`, `examination_id`, `subject_id`, `tenant_code`, `sort`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`) VALUES (1, 1, 1, 'gitee', 01, 'admin', '2022-11-13 14:41:41', 'admin', '2022-11-13 14:41:41', 0);
INSERT IGNORE INTO `exam_examination_subject` (`id`, `examination_id`, `subject_id`, `tenant_code`, `sort`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`) VALUES (2, 1, 2, 'gitee', 02, 'admin', '2022-11-13 14:42:34', 'admin', '2022-11-13 14:42:34', 0);
INSERT IGNORE INTO `exam_examination_subject` (`id`, `examination_id`, `subject_id`, `tenant_code`, `sort`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`) VALUES (3, 1, 3, 'gitee', 03, 'admin', '2022-11-13 14:43:14', 'admin', '2022-11-13 14:43:14', 0);
INSERT IGNORE INTO `exam_examination_subject` (`id`, `examination_id`, `subject_id`, `tenant_code`, `sort`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`) VALUES (4, 1, 4, 'gitee', 04, 'admin', '2022-11-13 14:43:47', 'admin', '2022-11-13 14:43:47', 0);
INSERT IGNORE INTO `exam_examination_subject` (`id`, `examination_id`, `subject_id`, `tenant_code`, `sort`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`) VALUES (5, 1, 5, 'gitee', 05, 'admin', '2022-11-13 14:44:29', 'admin', '2022-11-13 14:44:29', 0);
COMMIT;

-- ----------------------------
-- Table structure for exam_fav_start_count
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_fav_start_count` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `target_id` bigint(20) NOT NULL COMMENT '目标 ID',
  `start_count` bigint(20) NOT NULL DEFAULT '0' COMMENT '开始数量',
  `target_type` tinyint(1) NOT NULL DEFAULT '0' COMMENT '类型 ID，0：考试，1：题目，2：课程',
  `fav_count` bigint(20) NOT NULL DEFAULT '0' COMMENT '收藏数量',
  PRIMARY KEY (`id`),
  KEY `idx_target_id` (`target_id`) USING BTREE COMMENT '目标 ID 索引',
  KEY `idx_target_type` (`target_type`) USING BTREE COMMENT '目标 ID 类型索引'
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8 COMMENT='收藏、开始数量表';

-- ----------------------------
-- Records of exam_fav_start_count
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_knowledge
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_knowledge` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `knowledge_name` varchar(128) NOT NULL COMMENT '知识名称',
  `knowledge_desc` varchar(255) DEFAULT NULL COMMENT '知识描述',
  `attachment_id` bigint(20) DEFAULT NULL COMMENT '附件 ID',
  `status` tinyint(1) NOT NULL COMMENT '状态',
  `creator` varchar(16) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='知识表';

-- ----------------------------
-- Records of exam_knowledge
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_material_subject
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_material_subject` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `material_id` bigint(20) DEFAULT NULL COMMENT '材料 ID',
  `subject_id` bigint(20) NOT NULL COMMENT '题目 ID',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `sort` int(2) unsigned zerofill NOT NULL COMMENT '排序',
  `creator` varchar(16) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) unsigned zerofill NOT NULL COMMENT '删除标记 0:正常;1:删除',
  `examination_id` bigint(20) DEFAULT NULL COMMENT '考试 ID',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `idx_material_id_sort` (`material_id`,`sort`) USING BTREE COMMENT '材料 ID+序号',
  KEY `idx_subject_id` (`subject_id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=175 DEFAULT CHARSET=utf8 ROW_FORMAT=DYNAMIC COMMENT='材料题目表';

-- ----------------------------
-- Records of exam_material_subject
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_pictures
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_pictures` (
  `id` bigint(20) NOT NULL COMMENT '主键',
  `picture_address` varchar(255) DEFAULT NULL COMMENT '知识名称',
  `attachment_id` bigint(20) DEFAULT NULL COMMENT '附件 ID',
  `creator` varchar(16) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='图片表';

-- ----------------------------
-- Records of exam_pictures
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_subject_category
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_subject_category` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `category_name` varchar(128) DEFAULT NULL COMMENT '分类名称',
  `category_desc` varchar(255) DEFAULT NULL COMMENT '分类描述',
  `parent_id` bigint(20) DEFAULT NULL COMMENT '父分类 ID',
  `sort` int(11) DEFAULT NULL COMMENT '排序号',
  `type` tinyint(1) NOT NULL DEFAULT '0' COMMENT '类型：0-私共，1-公有',
  `creator` varchar(16) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `status` tinyint(1) unsigned zerofill NOT NULL COMMENT '状态：0：草稿，1：已发布',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_category_name` (`category_name`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8 COMMENT='题目分类表';

-- ----------------------------
-- Records of exam_subject_category
-- ----------------------------
BEGIN;
INSERT IGNORE INTO `exam_subject_category` (`id`, `category_name`, `category_desc`, `parent_id`, `sort`, `type`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `status`) VALUES (1, '语文', NULL, -1, 1, 0, 'admin', '2022-11-13 15:33:49', 'admin', '2022-11-13 15:33:49', 0, 'gitee', 0);
COMMIT;

-- ----------------------------
-- Table structure for exam_subject_choices
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_subject_choices` (
  `id` bigint(20) NOT NULL COMMENT '主键',
  `category_id` bigint(20) DEFAULT '0',
  `subject_name` varchar(10000) NOT NULL COMMENT '题目名称',
  `choices_type` tinyint(1) NOT NULL COMMENT '题目类型',
  `answer` varchar(5000) NOT NULL COMMENT '参考答案',
  `score` int(11) NOT NULL COMMENT '题目分值',
  `analysis` varchar(5000) DEFAULT NULL COMMENT '解析',
  `level` tinyint(1) NOT NULL COMMENT '难度等级',
  `creator` varchar(16) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(4) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  `sort` int(10) unsigned zerofill NOT NULL COMMENT '排序',
  `speech_id` bigint(20) DEFAULT NULL COMMENT '语音 ID',
  `subject_video_id` bigint(20) DEFAULT NULL COMMENT '题目视频 ID',
  `subject_video_url` varchar(1024) DEFAULT NULL COMMENT '题目视频 URL',
  `speech_play_limit` int(10) DEFAULT NULL COMMENT '语音最大播放次数',
  `auto_play_speech` tinyint(1) unsigned zerofill NOT NULL DEFAULT '0' COMMENT '是否自动播放语音，0：否，1：是',
  `speech_url` varchar(255) DEFAULT NULL COMMENT '音频 URL',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_category_id` (`category_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='选择题表';

-- ----------------------------
-- Records of exam_subject_choices
-- ----------------------------
BEGIN;
INSERT IGNORE INTO `exam_subject_choices` (`id`, `category_id`, `subject_name`, `choices_type`, `answer`, `score`, `analysis`, `level`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`, `speech_id`, `subject_video_id`, `subject_video_url`, `speech_play_limit`, `auto_play_speech`, `speech_url`) VALUES (1, 0, '<p>《山行》是描绘了___的景色.</p>', 0, 'C', 5, NULL, 1, 'admin', '2022-11-13 14:41:40', 'admin', '2022-11-13 14:41:40', 0, 'gitee', 0000000001, NULL, NULL, NULL, NULL, 0, NULL);
INSERT IGNORE INTO `exam_subject_choices` (`id`, `category_id`, `subject_name`, `choices_type`, `answer`, `score`, `analysis`, `level`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`, `speech_id`, `subject_video_id`, `subject_video_url`, `speech_play_limit`, `auto_play_speech`, `speech_url`) VALUES (2, 0, '<p>&ldquo;劝君更尽一杯酒，西出阳关无故人.&rdquo;出自___的名句</p>', 0, 'B', 5, NULL, 1, 'admin', '2022-11-13 14:42:33', 'admin', '2022-11-13 14:42:33', 0, 'gitee', 0000000002, NULL, NULL, NULL, NULL, 0, NULL);
INSERT IGNORE INTO `exam_subject_choices` (`id`, `category_id`, `subject_name`, `choices_type`, `answer`, `score`, `analysis`, `level`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`, `speech_id`, `subject_video_id`, `subject_video_url`, `speech_play_limit`, `auto_play_speech`, `speech_url`) VALUES (3, 0, '<p>把&ldquo;春风&rdquo;比作&ldquo;剪刀&rdquo;的是哪首诗？</p>', 0, 'C', 5, NULL, 1, 'admin', '2022-11-13 14:43:13', 'admin', '2022-11-13 14:43:13', 0, 'gitee', 0000000003, NULL, NULL, NULL, NULL, 0, NULL);
INSERT IGNORE INTO `exam_subject_choices` (`id`, `category_id`, `subject_name`, `choices_type`, `answer`, `score`, `analysis`, `level`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`, `speech_id`, `subject_video_id`, `subject_video_url`, `speech_play_limit`, `auto_play_speech`, `speech_url`) VALUES (4, 0, '<p>&ldquo;横看成岭侧成峰，远近高低各不同.&rdquo;诗中写的名胜是</p>', 0, 'D', 5, NULL, 1, 'admin', '2022-11-13 14:43:46', 'admin', '2022-11-13 14:43:46', 0, 'gitee', 0000000004, NULL, NULL, NULL, NULL, 0, NULL);
INSERT IGNORE INTO `exam_subject_choices` (`id`, `category_id`, `subject_name`, `choices_type`, `answer`, `score`, `analysis`, `level`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`, `speech_id`, `subject_video_id`, `subject_video_url`, `speech_play_limit`, `auto_play_speech`, `speech_url`) VALUES (5, 0, '<p>&ldquo;解落三秋叶，能开二月花。过江千尺浪，入竹万竿斜.&rdquo;这首诗写的是</p>', 0, 'B', 5, NULL, 1, 'admin', '2022-11-13 14:44:29', 'admin', '2022-11-13 14:44:29', 0, 'gitee', 0000000005, NULL, NULL, NULL, NULL, 0, NULL);
COMMIT;

-- ----------------------------
-- Table structure for exam_subject_favorites
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_subject_favorites` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `subject_id` bigint(20) NOT NULL COMMENT '题目 ID',
  `user_id` bigint(20) NOT NULL COMMENT '用户 ID',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='用户收藏题目表';

-- ----------------------------
-- Records of exam_subject_favorites
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_subject_fill_blank
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_subject_fill_blank` (
  `id` bigint(20) NOT NULL COMMENT '主键',
  `category_id` bigint(20) DEFAULT '0',
  `subject_name` varchar(5000) NOT NULL COMMENT '题目名称',
  `answer` varchar(5000) NOT NULL COMMENT '参考答案',
  `score` int(11) NOT NULL COMMENT '题目分值',
  `analysis` varchar(5000) DEFAULT NULL COMMENT '解析',
  `level` tinyint(1) NOT NULL COMMENT '难度等级',
  `creator` varchar(16) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(4) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  `sort` int(10) unsigned zerofill NOT NULL COMMENT '排序',
  `speech_id` bigint(20) DEFAULT NULL COMMENT '语音 ID',
  `subject_video_id` bigint(20) DEFAULT NULL COMMENT '题目视频 ID',
  `subject_video_url` varchar(1024) DEFAULT NULL COMMENT '题目视频 URL',
  `speech_play_limit` int(10) DEFAULT NULL COMMENT '语音最大播放次数',
  `auto_play_speech` tinyint(1) unsigned zerofill NOT NULL DEFAULT '0' COMMENT '是否自动播放语音，0：否，1：是',
  `speech_url` varchar(255) DEFAULT NULL COMMENT '音频 URL',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_category_id` (`category_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='填空题表';

-- ----------------------------
-- Records of exam_subject_fill_blank
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_subject_judgement
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_subject_judgement` (
  `id` bigint(20) NOT NULL COMMENT '主键',
  `category_id` bigint(20) DEFAULT NULL COMMENT '分类 ID',
  `subject_name` varchar(10000) NOT NULL DEFAULT '' COMMENT '题目名称',
  `answer` varchar(5000) NOT NULL DEFAULT '' COMMENT '参考答案',
  `score` int(11) NOT NULL DEFAULT '0' COMMENT '分值',
  `analysis` varchar(5000) DEFAULT NULL COMMENT '解析',
  `level` tinyint(1) NOT NULL COMMENT '难度等级',
  `creator` varchar(16) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  `sort` int(10) unsigned zerofill NOT NULL COMMENT '排序',
  `speech_id` bigint(20) DEFAULT NULL COMMENT '语音 ID',
  `subject_video_id` bigint(20) DEFAULT NULL COMMENT '题目视频 ID',
  `subject_video_url` varchar(1024) DEFAULT NULL COMMENT '题目视频 URL',
  `speech_play_limit` int(10) DEFAULT NULL COMMENT '语音最大播放次数',
  `auto_play_speech` tinyint(1) unsigned zerofill NOT NULL DEFAULT '0' COMMENT '是否自动播放语音，0：否，1：是',
  `speech_url` varchar(255) DEFAULT NULL COMMENT '音频 URL',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_category_id` (`category_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='简答题表';

-- ----------------------------
-- Records of exam_subject_judgement
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_subject_material
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_subject_material` (
  `id` bigint(20) NOT NULL COMMENT '主键',
  `category_id` bigint(20) DEFAULT '0',
  `subject_name` varchar(5000) NOT NULL COMMENT '题目名称',
  `answer` varchar(5000) NOT NULL COMMENT '参考答案',
  `score` int(11) NOT NULL COMMENT '题目分值',
  `analysis` varchar(5000) DEFAULT NULL COMMENT '解析',
  `level` tinyint(1) NOT NULL COMMENT '难度等级',
  `creator` varchar(16) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(4) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  `sort` int(10) unsigned zerofill NOT NULL COMMENT '排序',
  `speech_id` bigint(20) DEFAULT NULL COMMENT '语音 ID',
  `subject_video_id` bigint(20) DEFAULT NULL COMMENT '题目视频 ID',
  `subject_video_url` varchar(1024) DEFAULT NULL COMMENT '题目视频 URL',
  `speech_play_limit` int(10) DEFAULT NULL COMMENT '语音最大播放次数',
  `auto_play_speech` tinyint(1) unsigned zerofill NOT NULL DEFAULT '0' COMMENT '是否自动播放语音，0：否，1：是',
  `speech_url` varchar(255) DEFAULT NULL COMMENT '音频 URL',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_category_id` (`category_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='材料表';

-- ----------------------------
-- Records of exam_subject_material
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_subject_option
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_subject_option` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `subject_choices_id` bigint(20) NOT NULL COMMENT '选择题 ID',
  `option_name` varchar(64) NOT NULL DEFAULT '' COMMENT '选项名称',
  `option_content` varchar(5000) NOT NULL DEFAULT '' COMMENT '选项内容',
  `creator` varchar(16) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  `sort` int(10) unsigned zerofill NOT NULL COMMENT '排序',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=21 DEFAULT CHARSET=utf8 COMMENT='选择题选项表';

-- ----------------------------
-- Records of exam_subject_option
-- ----------------------------
BEGIN;
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (1, 1, 'A', '<p>春天</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000001);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (2, 1, 'B', '<p>夏天</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000002);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (3, 1, 'C', '<p>秋天</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000003);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (4, 1, 'D', '<p>冬天</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000004);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (5, 2, 'A', '<p>李白</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000001);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (6, 2, 'B', '<p>王维</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000002);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (7, 2, 'C', '<p>王昌龄</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000003);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (8, 2, 'D', '<p>杜牧</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000004);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (9, 3, 'A', '<p>《忆江南》</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000001);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (10, 3, 'B', '<p>《滁州西涧》</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000002);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (11, 3, 'C', '<p>《咏柳》</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000003);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (12, 3, 'D', '<p>《游园不值》</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000004);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (13, 4, 'A', '<p>泰山</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000001);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (14, 4, 'B', '<p>华山</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000002);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (15, 4, 'C', '<p>黄山</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000003);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (16, 4, 'D', '<p>庐山</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000004);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (17, 5, 'A', '<p>花</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000001);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (18, 5, 'B', '<p>风</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000002);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (19, 5, 'C', '<p>竹</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000003);
INSERT IGNORE INTO `exam_subject_option` (`id`, `subject_choices_id`, `option_name`, `option_content`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `sort`) VALUES (20, 5, 'D', '<p>水</p>', 'admin', '2022-05-14 20:39:05', 'admin', '2022-05-14 20:39:05', 0, 'gitee', 0000000004);
COMMIT;

-- ----------------------------
-- Table structure for exam_subject_short_answer
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_subject_short_answer` (
  `id` bigint(20) NOT NULL COMMENT '主键',
  `category_id` bigint(20) DEFAULT NULL COMMENT '分类 ID',
  `subject_name` varchar(10000) NOT NULL COMMENT '题目名称',
  `answer` varchar(5000) NOT NULL COMMENT '参考答案',
  `score` int(11) NOT NULL COMMENT '分值',
  `analysis` varchar(5000) DEFAULT NULL COMMENT '解析',
  `level` tinyint(1) NOT NULL COMMENT '难度等级',
  `creator` varchar(16) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  `sort` int(10) unsigned zerofill NOT NULL COMMENT '排序',
  `speech_id` bigint(20) DEFAULT NULL COMMENT '语音 ID',
  `subject_video_id` bigint(20) DEFAULT NULL COMMENT '题目视频 ID',
  `judge_type` tinyint(1) NOT NULL DEFAULT '0' COMMENT '判分类型，0：自动判分，1：人工判分',
  `subject_video_url` varchar(1024) DEFAULT NULL COMMENT '题目视频 URL',
  `speech_play_limit` int(10) DEFAULT NULL COMMENT '语音最大播放次数',
  `auto_play_speech` tinyint(1) unsigned zerofill NOT NULL DEFAULT '0' COMMENT '是否自动播放语音，0：否，1：是',
  `speech_url` varchar(255) DEFAULT NULL COMMENT '音频 URL',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_category_id` (`category_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='简答题表';

-- ----------------------------
-- Records of exam_subject_short_answer
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
-- Table structure for exam_subjects
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_subjects` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `creator` varchar(16) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `type` tinyint(1) unsigned zerofill NOT NULL COMMENT '题目类型',
  `category_id` bigint(20) DEFAULT NULL COMMENT '分类 ID',
  `subject_id` bigint(20) DEFAULT NULL COMMENT '题目 ID',
  `sort` int(11) NOT NULL DEFAULT '0' COMMENT '序号',
  `parent_id` bigint(20) DEFAULT NULL COMMENT '考试题目对应的分类题目 ID',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `idx_type_subject_id` (`subject_id`,`type`),
  KEY `idx_subject_id` (`subject_id`),
  KEY `idx_category_id` (`category_id`)
) ENGINE=InnoDB AUTO_INCREMENT=6 DEFAULT CHARSET=utf8 COMMENT='课程表';

-- ----------------------------
-- Records of exam_subjects
-- ----------------------------
BEGIN;
INSERT IGNORE INTO `exam_subjects` (`id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `type`, `category_id`, `subject_id`, `sort`, `parent_id`) VALUES (1, 'admin', '2022-04-14 22:25:06', 'admin', '2022-04-14 22:25:06', 0, 'gitee', 0, NULL, 1, 1, NULL);
INSERT IGNORE INTO `exam_subjects` (`id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `type`, `category_id`, `subject_id`, `sort`, `parent_id`) VALUES (2, 'admin', '2022-04-14 22:25:06', 'admin', '2022-04-14 22:25:06', 0, 'gitee', 0, NULL, 2, 2, NULL);
INSERT IGNORE INTO `exam_subjects` (`id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `type`, `category_id`, `subject_id`, `sort`, `parent_id`) VALUES (3, 'admin', '2022-04-14 22:25:06', 'admin', '2022-04-14 22:25:06', 0, 'gitee', 0, NULL, 3, 3, NULL);
INSERT IGNORE INTO `exam_subjects` (`id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `type`, `category_id`, `subject_id`, `sort`, `parent_id`) VALUES (4, 'admin', '2022-04-14 22:25:06', 'admin', '2022-04-14 22:25:06', 0, 'gitee', 0, NULL, 4, 4, NULL);
INSERT IGNORE INTO `exam_subjects` (`id`, `creator`, `create_time`, `operator`, `update_time`, `is_deleted`, `tenant_code`, `type`, `category_id`, `subject_id`, `sort`, `parent_id`) VALUES (5, 'admin', '2022-04-14 22:25:06', 'admin', '2022-04-14 22:25:06', 0, 'gitee', 0, NULL, 5, 5, NULL);
COMMIT;

-- ----------------------------
-- Table structure for exam_user_favorites
-- ----------------------------
CREATE TABLE IF NOT EXISTS `exam_user_favorites` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT COMMENT '主键',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `target_id` bigint(20) NOT NULL COMMENT '目标 ID',
  `user_id` bigint(20) NOT NULL COMMENT '用户 ID',
  `target_type` tinyint(1) NOT NULL DEFAULT '0' COMMENT '类型 ID，0：考试，1：题目，2：课程',
  PRIMARY KEY (`id`),
  UNIQUE KEY `idx_unique` (`user_id`,`target_id`,`target_type`),
  KEY `idx_user_id` (`user_id`) USING BTREE COMMENT '用户 ID 索引',
  KEY `idx_target_id` (`target_id`) USING BTREE COMMENT '目标 ID 索引',
  KEY `idx_target_type` (`target_type`) USING BTREE COMMENT '目标 ID 类型索引'
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COMMENT='用户收藏表';

-- ----------------------------
-- Records of exam_user_favorites
-- ----------------------------
BEGIN;
COMMIT;

-- ----------------------------
SET FOREIGN_KEY_CHECKS = 1;
