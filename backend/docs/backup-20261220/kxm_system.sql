-- MySQL dump 10.13  Distrib 9.3.0, for Win64 (x86_64)
--
-- Host: localhost    Database: kxm_system
-- ------------------------------------------------------
-- Server version	9.3.0

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Table structure for table `gen_table`
--

DROP TABLE IF EXISTS `gen_table`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `gen_table` (
  `table_id` bigint NOT NULL AUTO_INCREMENT COMMENT '编号',
  `table_name` varchar(200) DEFAULT '' COMMENT '表名称',
  `table_comment` varchar(500) DEFAULT '' COMMENT '表描述',
  `sub_table_name` varchar(64) DEFAULT NULL COMMENT '关联子表的表名',
  `sub_table_fk_name` varchar(64) DEFAULT NULL COMMENT '子表关联的外键名',
  `class_name` varchar(100) DEFAULT '' COMMENT '实体类名称',
  `tpl_category` varchar(200) DEFAULT 'crud' COMMENT '使用的模板（crud 单表操作 tree 树表操作）',
  `package_name` varchar(100) DEFAULT NULL COMMENT '生成包路径',
  `module_name` varchar(30) DEFAULT NULL COMMENT '生成模块名',
  `business_name` varchar(30) DEFAULT NULL COMMENT '生成业务名',
  `function_name` varchar(50) DEFAULT NULL COMMENT '生成功能名',
  `function_author` varchar(50) DEFAULT NULL COMMENT '生成功能作者',
  `gen_type` char(1) DEFAULT '0' COMMENT '生成代码方式（0zip 压缩包 1 自定义路径）',
  `gen_path` varchar(200) DEFAULT '/' COMMENT '生成路径（不填默认项目路径）',
  `options` varchar(1000) DEFAULT NULL COMMENT '其它生成选项',
  `creator` varchar(64) DEFAULT '' COMMENT '创建者',
  `create_time` datetime DEFAULT NULL COMMENT '创建时间',
  `operator` varchar(64) DEFAULT '' COMMENT '更新者',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `remark` varchar(500) DEFAULT NULL COMMENT '备注',
  `is_deleted` tinyint(1) DEFAULT NULL,
  `tenant_code` varchar(16) DEFAULT NULL,
  PRIMARY KEY (`table_id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci ROW_FORMAT=DYNAMIC COMMENT='代码生成业务表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `gen_table`
--

LOCK TABLES `gen_table` WRITE;
/*!40000 ALTER TABLE `gen_table` DISABLE KEYS */;
/*!40000 ALTER TABLE `gen_table` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `gen_table_column`
--

DROP TABLE IF EXISTS `gen_table_column`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `gen_table_column` (
  `column_id` bigint NOT NULL AUTO_INCREMENT COMMENT '编号',
  `table_id` varchar(64) DEFAULT NULL COMMENT '归属表编号',
  `column_name` varchar(200) DEFAULT NULL COMMENT '列名称',
  `column_comment` varchar(500) DEFAULT NULL COMMENT '列描述',
  `column_type` varchar(100) DEFAULT NULL COMMENT '列类型',
  `java_type` varchar(500) DEFAULT NULL COMMENT 'JAVA 类型',
  `java_field` varchar(200) DEFAULT NULL COMMENT 'JAVA 字段名',
  `is_pk` char(1) DEFAULT NULL COMMENT '是否主键（1 是）',
  `is_increment` char(1) DEFAULT NULL COMMENT '是否自增（1 是）',
  `is_required` char(1) DEFAULT NULL COMMENT '是否必填（1 是）',
  `is_insert` char(1) DEFAULT NULL COMMENT '是否为插入字段（1 是）',
  `is_edit` char(1) DEFAULT NULL COMMENT '是否编辑字段（1 是）',
  `is_list` char(1) DEFAULT NULL COMMENT '是否列表字段（1 是）',
  `is_query` char(1) DEFAULT NULL COMMENT '是否查询字段（1 是）',
  `query_type` varchar(200) DEFAULT 'EQ' COMMENT '查询方式（等于、不等于、大于、小于、范围）',
  `html_type` varchar(200) DEFAULT NULL COMMENT '显示类型（文本框、文本域、下拉框、复选框、单选框、日期控件）',
  `dict_type` varchar(200) DEFAULT '' COMMENT '字典类型',
  `sort` int DEFAULT NULL COMMENT '排序',
  `creator` varchar(64) DEFAULT '' COMMENT '创建者',
  `create_time` datetime DEFAULT NULL COMMENT '创建时间',
  `operator` varchar(64) DEFAULT '' COMMENT '更新者',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `is_deleted` tinyint(1) DEFAULT NULL,
  `tenant_code` varchar(16) DEFAULT NULL,
  PRIMARY KEY (`column_id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci ROW_FORMAT=DYNAMIC COMMENT='代码生成业务表字段';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `gen_table_column`
--

LOCK TABLES `gen_table_column` WRITE;
/*!40000 ALTER TABLE `gen_table_column` DISABLE KEYS */;
/*!40000 ALTER TABLE `gen_table_column` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `operation_banner`
--

DROP TABLE IF EXISTS `operation_banner`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `operation_banner` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `operation_name` varchar(255) DEFAULT NULL COMMENT '运营位名称',
  `operation_type` tinyint(1) DEFAULT NULL COMMENT '运营位类型',
  `image_url` varchar(255) DEFAULT NULL COMMENT '图片 URL',
  `redirect_url` varchar(255) DEFAULT NULL COMMENT '跳转的 URL',
  `operation_desc` varchar(255) DEFAULT NULL COMMENT '备注',
  `image_id` bigint DEFAULT NULL COMMENT '图片 ID',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb3 COMMENT='首页运营位';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `operation_banner`
--

LOCK TABLES `operation_banner` WRITE;
/*!40000 ALTER TABLE `operation_banner` DISABLE KEYS */;
INSERT INTO `operation_banner` VALUES (1,'admin','2022-11-12 12:42:26','admin','2022-11-12 12:52:00',0,'gitee','运营位 Banner1',0,'https://cdn.yunmianshi.com/default_image/10.jpeg?e=1668228237&token=8-9rcJPtTrLOJP4fLNWXy_qwiLVc3Exu52iuGlxt:ZW1CihRYlSwQRBlybYWbX8lrz48=','https://cdn.yunmianshi.com/default_image/10.jpeg?e=1668228237&token=8-9rcJPtTrLOJP4fLNWXy_qwiLVc3Exu52iuGlxt:ZW1CihRYlSwQRBlybYWbX8lrz48=','2232323',NULL),(2,'admin','2022-11-12 12:43:24','admin','2022-11-12 12:51:56',0,'gitee','运营位 Banner2',0,'https://cdn.yunmianshi.com/default_image/13.jpeg?e=1668228494&token=8-9rcJPtTrLOJP4fLNWXy_qwiLVc3Exu52iuGlxt:REKRNJMtCekDjmrMkSvbLOuWAvM=','https://cdn.yunmianshi.com/default_image/13.jpeg?e=1668228494&token=8-9rcJPtTrLOJP4fLNWXy_qwiLVc3Exu52iuGlxt:REKRNJMtCekDjmrMkSvbLOuWAvM=','3',NULL);
/*!40000 ALTER TABLE `operation_banner` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `shedlock`
--

DROP TABLE IF EXISTS `shedlock`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `shedlock` (
  `name` varchar(64) NOT NULL DEFAULT '' COMMENT '任务名',
  `lock_until` timestamp(3) NULL DEFAULT NULL COMMENT '释放时间',
  `locked_at` timestamp(3) NULL DEFAULT NULL COMMENT '锁定时间',
  `locked_by` varchar(255) DEFAULT NULL COMMENT '锁定实例',
  PRIMARY KEY (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `shedlock`
--

LOCK TABLES `shedlock` WRITE;
/*!40000 ALTER TABLE `shedlock` DISABLE KEYS */;
/*!40000 ALTER TABLE `shedlock` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_attachment`
--

DROP TABLE IF EXISTS `sys_attachment`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_attachment` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `attach_name` varchar(255) NOT NULL DEFAULT '' COMMENT '附件名称',
  `attach_type` varchar(128) NOT NULL DEFAULT '' COMMENT '附件类型',
  `attach_size` varchar(255) NOT NULL DEFAULT '' COMMENT '附件大小',
  `url` varchar(1024) DEFAULT NULL COMMENT '预览地址',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) unsigned zerofill NOT NULL COMMENT '删除标记',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  `group_code` varchar(128) NOT NULL COMMENT '分组',
  `hash` varchar(255) NOT NULL DEFAULT '' COMMENT '哈希值',
  `upload_id` varchar(255) DEFAULT NULL COMMENT '多分片上传的 uploadId',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_hash` (`hash`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb3;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_attachment`
--

LOCK TABLES `sys_attachment` WRITE;
/*!40000 ALTER TABLE `sys_attachment` DISABLE KEYS */;
/*!40000 ALTER TABLE `sys_attachment` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_attachment_chunk`
--

DROP TABLE IF EXISTS `sys_attachment_chunk`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_attachment_chunk` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `chunk_name` varchar(255) NOT NULL DEFAULT '' COMMENT '分块名称',
  `chunk_number` int NOT NULL DEFAULT '0' COMMENT '分块编号',
  `chunk_data_size` int NOT NULL DEFAULT '0' COMMENT '分块大小',
  `chunk_status` tinyint(1) NOT NULL DEFAULT '0' COMMENT '分块状态，0：待上传，1：上传成功，2：上传失败，3：已合并',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) unsigned zerofill NOT NULL COMMENT '删除标记',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  `chunk_upload_res` varchar(1024) NOT NULL COMMENT '分块上传返回值',
  `hash` varchar(255) NOT NULL DEFAULT '' COMMENT '哈希值',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_hash` (`hash`)
) ENGINE=InnoDB AUTO_INCREMENT=600 DEFAULT CHARSET=utf8mb3 COMMENT='附件分块表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_attachment_chunk`
--

LOCK TABLES `sys_attachment_chunk` WRITE;
/*!40000 ALTER TABLE `sys_attachment_chunk` DISABLE KEYS */;
/*!40000 ALTER TABLE `sys_attachment_chunk` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_attachment_group`
--

DROP TABLE IF EXISTS `sys_attachment_group`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_attachment_group` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `group_name` varchar(255) NOT NULL DEFAULT '' COMMENT '分组名称',
  `group_code` varchar(128) NOT NULL DEFAULT '' COMMENT '分组标识',
  `url_expire` bigint(20) unsigned zerofill NOT NULL COMMENT 'url 过期时间',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) unsigned zerofill NOT NULL COMMENT '删除标记',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  `remark` varchar(255) DEFAULT NULL COMMENT '备注',
  `storage_type` tinyint(1) NOT NULL DEFAULT '2' COMMENT '存储类型，1：七牛，2：MinIO',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `idx_identifier` (`group_code`) USING BTREE,
  KEY `idx_group_code` (`group_code`)
) ENGINE=InnoDB AUTO_INCREMENT=13 DEFAULT CHARSET=utf8mb3;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_attachment_group`
--

LOCK TABLES `sys_attachment_group` WRITE;
/*!40000 ALTER TABLE `sys_attachment_group` DISABLE KEYS */;
INSERT INTO `sys_attachment_group` VALUES (1,'用户头像','user_avatar',00000000002147483647,'admin','2022-04-16 16:17:55','admin','2022-07-02 21:01:20',0,'gitee','用户头像',2),(2,'课程图片','course',00000000002147483647,'admin','2022-04-16 16:46:43','admin','2022-07-02 21:01:05',0,'gitee','课程图片',2),(3,'考试图片','exam',00000000002147483647,'admin','2022-04-16 16:46:31','admin','2022-07-02 21:01:30',0,'gitee','考试图片',2),(4,'其它','other',00000000002147483647,'admin','2022-04-16 16:49:32','admin','2022-07-02 21:23:37',0,'gitee','其它',2),(5,'语音合成','speech',00000000002147483647,'admin','2022-06-18 13:33:29','admin','2022-07-02 21:00:45',0,'gitee','语音合成',2),(6,'默认分组','default',00000000002147483647,'admin','2022-07-02 20:26:48','admin','2022-07-02 21:00:51',0,'gitee','默认分组',2),(7,'默认图片','default_image',00000000002147483647,'admin','2022-07-02 22:05:36','admin','2022-07-02 22:05:36',0,'gitee','默认图片',2),(8,'考务视频','exam/video',00000000002147483647,'admin','2022-12-04 22:38:13','admin','2022-12-04 22:38:13',0,'gitee','考务视频',2),(9,'考务图片','exam/image',00000000002147483647,'admin','2022-12-04 22:38:30','admin','2022-12-04 22:38:30',0,'gitee','考务图片',2),(11,'考务语音','exam/speech',00000000002147483647,'admin','2023-06-01 22:36:32','admin','2023-06-01 22:36:39',0,'gitee','考务语音',2),(12,'课程课件','course/attach',00000000033233472000,'admin','2023-07-20 22:27:40','admin','2023-07-20 22:27:40',0,'gitee',NULL,2);
/*!40000 ALTER TABLE `sys_attachment_group` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_cohort`
--

DROP TABLE IF EXISTS `sys_cohort`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_cohort` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `cohort_name` varchar(64) NOT NULL COMMENT '行政班名称，如 23级计算机软件三班',
  `grade` varchar(16) DEFAULT NULL COMMENT '年级，如 23级',
  `major` varchar(64) DEFAULT NULL COMMENT '专业',
  `college` varchar(64) DEFAULT NULL COMMENT '学院',
  `remark` varchar(255) DEFAULT NULL,
  `status` tinyint NOT NULL DEFAULT '0' COMMENT '0 正常 1 停用',
  `creator` varchar(128) NOT NULL DEFAULT '',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `operator` varchar(128) NOT NULL DEFAULT '',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `is_deleted` tinyint NOT NULL DEFAULT '0',
  `tenant_code` varchar(16) NOT NULL DEFAULT 'gitee',
  PRIMARY KEY (`id`),
  KEY `idx_cohort_name` (`cohort_name`)
) ENGINE=InnoDB AUTO_INCREMENT=53 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='行政班（自然班）';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_cohort`
--

LOCK TABLES `sys_cohort` WRITE;
/*!40000 ALTER TABLE `sys_cohort` DISABLE KEYS */;
INSERT INTO `sys_cohort` VALUES (4,'23级',NULL,'软件技术','计算机学院',NULL,0,'admin','2026-12-18 14:06:19','admin','2026-12-18 14:06:19',0,'gitee'),(35,'23级软件工程1班','23级','软件工程','计算机学院','演示数据',0,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(36,'23级软件工程2班','23级','软件工程','计算机学院','演示数据',0,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(37,'23级软件工程3班','23级','软件工程','计算机学院','演示数据',0,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(38,'23级软件工程4班','23级','软件工程','计算机学院','Excel 导入自动创建',0,'admin','2026-12-18 18:47:08','admin','2026-12-18 18:47:08',0,'gitee'),(46,'24级软件工程1班','24级','软件工程','计算机学院','Excel 导入自动创建',0,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee');
/*!40000 ALTER TABLE `sys_cohort` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_config`
--

DROP TABLE IF EXISTS `sys_config`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_config` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `config_key` varchar(255) NOT NULL COMMENT '配置 key',
  `config_value` varchar(255) NOT NULL DEFAULT '' COMMENT '配置的值',
  `config_desc` varchar(255) NOT NULL DEFAULT '' COMMENT '配置描述',
  `creator` varchar(16) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `sys_config_config_key_tenant_code_uindex` (`config_key`,`tenant_code`)
) ENGINE=InnoDB AUTO_INCREMENT=18 DEFAULT CHARSET=utf8mb3 COMMENT='系统配置表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_config`
--

LOCK TABLES `sys_config` WRITE;
/*!40000 ALTER TABLE `sys_config` DISABLE KEYS */;
INSERT INTO `sys_config` VALUES (3,'sys_web_name','SG-EXAM','web 首页网站名称','admin','2023-02-21 22:01:24','admin','2023-02-21 23:00:34',0,'gitee'),(4,'sys_avatar','SG-EXAM','系统 LOGO','admin','2023-02-21 22:01:53','admin','2023-02-21 22:05:24',0,'gitee'),(5,'sys_admin_main_title','sg-exam 后台管理系统','admin 后台主标题','admin','2023-02-21 22:02:16','admin','2023-02-21 22:04:31',0,'gitee'),(6,'sys_admin_sub_title','方便好用的考试管理系统！','admin 后台副标题','admin','2023-02-21 22:02:29','admin','2023-02-21 22:05:04',0,'gitee'),(7,'sys_wxapp_avatar','https://cdn.yunmianshi.com/app/wx/svg/study_v3.svg?e=1677074888&token=8-9rcJPtTrLOJP4fLNWXy_qwiLVc3Exu52iuGlxt:-zqjhckC8BfXnNC51KmilksTx5o=','小程序首页封面图片','admin','2023-02-21 22:02:47','admin','2023-02-21 22:08:25',0,'gitee'),(8,'sys_wxapp_main_title','HI，欢迎使用 sg-exam','小程序首页主标题','admin','2023-02-21 22:02:57','admin','2023-02-21 22:03:38',0,'gitee'),(9,'sys_wxapp_sub_title','演示考试、练习、刷题、在线学习等功能','小程序首页副标题','admin','2023-02-21 22:03:08','admin','2023-02-21 22:04:01',0,'gitee'),(10,'sys_web_main_title','sg-exam','web 网站首页主标题','admin','2023-02-21 23:02:27','admin','2023-02-21 23:02:27',0,'gitee'),(11,'sys_web_sub_title_one','开源项目 sg-exam 功能演示网站','web 网站首页副标题','admin','2023-02-21 23:02:51','admin','2023-02-21 23:03:01',0,'gitee'),(12,'sys_web_sub_title_two','演示考试、练习、刷题、在线学习等功能','web 网站首页副标题','admin','2023-02-21 23:03:19','admin','2023-02-21 23:03:19',0,'gitee'),(13,'sys_web_copyright','粤 ICP 备 2024192218 号','网站 Copyright','admin','2023-02-22 20:54:38','admin','2023-02-22 20:54:38',0,'gitee'),(14,'sys_login_show_tenant_code','true','登录页面是否展示单位标识输入框','admin','2023-05-11 22:47:47','admin','2023-05-11 22:48:35',0,'gitee'),(15,'sys_file_preview_url','http://127.0.0.1:8012/onlinePreview?url=','附件在线预览地址','admin','2023-06-27 22:36:38','admin','2023-06-27 22:36:38',0,'gitee'),(16,'sys_web_show_banner','false','','admin','2023-02-22 20:54:38','admin','2023-02-22 20:54:38',0,'gitee'),(17,'sys_tenant_code','gitee','系统默认租户 code','','2024-03-29 02:38:51','','2024-03-29 02:39:08',0,'');
/*!40000 ALTER TABLE `sys_config` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_dept`
--

DROP TABLE IF EXISTS `sys_dept`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_dept` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `dept_name` varchar(16) DEFAULT NULL COMMENT '部门名称',
  `dept_desc` varchar(128) DEFAULT NULL,
  `dept_leader` varchar(16) DEFAULT NULL,
  `parent_id` bigint DEFAULT NULL COMMENT '父级部门 id',
  `sort` int DEFAULT NULL COMMENT '排序号',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `idx_dept_name` (`dept_name`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb3 ROW_FORMAT=COMPACT COMMENT='部门表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_dept`
--

LOCK TABLES `sys_dept` WRITE;
/*!40000 ALTER TABLE `sys_dept` DISABLE KEYS */;
INSERT INTO `sys_dept` VALUES (1,'示例部门','示例部门','管理员',-1,2,'admin','2022-03-25 20:46:58','admin','2024-05-10 13:16:11',0,'gitee');
/*!40000 ALTER TABLE `sys_dept` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_feedback`
--

DROP TABLE IF EXISTS `sys_feedback`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_feedback` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `submitter_id` bigint NOT NULL COMMENT '提交人',
  `content` varchar(1024) DEFAULT NULL COMMENT '提交内容',
  `status` tinyint(1) DEFAULT NULL COMMENT '反馈状态',
  `creator` varchar(128) DEFAULT NULL,
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL,
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) DEFAULT NULL,
  `tenant_code` varchar(16) DEFAULT NULL COMMENT '租户编号',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_feedback`
--

LOCK TABLES `sys_feedback` WRITE;
/*!40000 ALTER TABLE `sys_feedback` DISABLE KEYS */;
/*!40000 ALTER TABLE `sys_feedback` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_log`
--

DROP TABLE IF EXISTS `sys_log`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_log` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `type` tinyint(1) DEFAULT NULL COMMENT '日志类型',
  `title` varchar(128) DEFAULT NULL COMMENT '日志标题',
  `ip` varchar(16) DEFAULT NULL COMMENT '操作用户的 IP 地址',
  `user_agent` varchar(256) DEFAULT NULL COMMENT '操作用户代理信息',
  `request_uri` varchar(128) DEFAULT NULL COMMENT '操作的 URI',
  `method` varchar(16) DEFAULT NULL COMMENT '操作的方式',
  `params` varchar(255) DEFAULT NULL COMMENT '操作提交的数据',
  `exception` varchar(2000) DEFAULT NULL COMMENT '异常信息',
  `service_id` varchar(16) DEFAULT NULL COMMENT '服务 ID',
  `took` varchar(16) DEFAULT NULL COMMENT '耗时',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb3;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_log`
--

LOCK TABLES `sys_log` WRITE;
/*!40000 ALTER TABLE `sys_log` DISABLE KEYS */;
/*!40000 ALTER TABLE `sys_log` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_menu`
--

DROP TABLE IF EXISTS `sys_menu`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_menu` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `name` varchar(128) DEFAULT NULL COMMENT '菜单名称',
  `permission` varchar(128) DEFAULT NULL COMMENT '权限标识',
  `path` varchar(128) DEFAULT NULL COMMENT '路由地址',
  `parent_id` bigint DEFAULT NULL COMMENT '父菜单 id',
  `icon` varchar(64) DEFAULT NULL COMMENT '图标',
  `sort` varchar(20) DEFAULT NULL COMMENT '排序',
  `type` varchar(20) DEFAULT NULL COMMENT '类型',
  `creator` varchar(128) DEFAULT NULL,
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL,
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) DEFAULT NULL,
  `component` varchar(128) DEFAULT NULL COMMENT '组件路径',
  `is_ext` tinyint(1) NOT NULL DEFAULT '0' COMMENT '是否外链',
  `keepalive` tinyint(1) DEFAULT NULL COMMENT '是否缓存',
  `remark` varchar(128) DEFAULT NULL,
  `tenant_code` varchar(16) DEFAULT NULL COMMENT '租户编号',
  `hide_menu` tinyint(1) NOT NULL DEFAULT '1' COMMENT '是否隐藏',
  `redirect` varchar(64) NOT NULL DEFAULT '' COMMENT '重定向地址',
  `current_active_menu` varchar(64) NOT NULL DEFAULT '' COMMENT '当前 tag',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=101 DEFAULT CHARSET=utf8mb3;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_menu`
--

LOCK TABLES `sys_menu` WRITE;
/*!40000 ALTER TABLE `sys_menu` DISABLE KEYS */;
INSERT INTO `sys_menu` VALUES (1,'首页','dashboard','/dashboard',-1,'ant-design:appstore-twotone','1','0','admin','2022-07-02 20:24:57','admin','2022-11-13 11:48:52',0,'LAYOUT',0,0,'首页','gitee',0,'/dashboard/analysis',''),(2,'分析页','dashboard:view','/dashboard/analysis',1,'','1','0','admin','2022-03-25 14:18:55','admin','2022-11-13 11:48:52',0,'dashboard/analysis/index',0,NULL,'查看首页','gitee',0,'',''),(3,'系统管理','sys','/sys',-1,'ion:settings-outline','2','0','admin','2019-04-26 16:10:43','admin','2022-11-13 11:48:52',0,'LAYOUT',0,NULL,'系统管理','gitee',0,'/sys/tenant',''),(4,'菜单管理','sys:menu','/sys/menu',3,'','10','0','admin','2019-04-26 16:16:47','admin','2022-11-13 11:48:52',0,'sys/menu/index',0,NULL,'菜单管理','gitee',0,'',''),(5,'新增菜单','sys:menu:add',NULL,4,'','1','1','admin','2019-04-26 16:35:48','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(6,'修改菜单','sys:menu:edit',NULL,4,'','2','1','admin','2019-04-26 16:36:08','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(7,'删除菜单','sys:menu:del',NULL,4,'','3','1','admin','2019-04-26 16:36:23','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(8,'导入菜单','sys:menu:import',NULL,4,'','4','1','admin','2019-04-26 16:36:44','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(9,'导出菜单','sys:menu:export',NULL,4,'','5','1','admin','2019-04-26 16:36:59','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(10,'用户管理','sys:user','/sys/user',3,'','2','0','admin','2019-04-26 16:12:19','admin','2022-11-13 11:48:52',0,'sys/user/index',0,NULL,'用户管理','gitee',0,'',''),(11,'新增用户','sys:user:add',NULL,10,'','1','1','admin','2019-04-26 16:25:51','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(12,'删除用户','sys:user:del',NULL,10,'','2','1','admin','2019-04-26 16:26:15','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(13,'修改用户','sys:user:edit',NULL,10,'','3','1','admin','2019-04-26 16:26:46','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(14,'导出用户','sys:user:export',NULL,10,'','4','1','admin','2019-04-26 16:27:08','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(15,'导入用户','sys:user:import',NULL,10,'','5','1','admin','2019-04-26 16:27:26','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(17,'新增部门','sys:dept:add',NULL,10,'','1','1','admin','2019-04-26 16:30:01','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(18,'修改部门','sys:dept:edit',NULL,10,'','2','1','admin','2019-04-26 16:30:33','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(19,'删除部门','sys:dept:del',NULL,10,'','3','1','admin','2019-04-26 16:31:08','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(20,'角色管理','sys:role','/sys/role',3,'','9','0','admin','2019-04-26 16:14:56','admin','2022-11-13 11:48:52',0,'sys/role/index',0,NULL,'角色管理','gitee',0,'',''),(21,'新增角色','sys:role:add',NULL,20,'','1','1','admin','2019-04-26 16:33:11','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(22,'修改角色','sys:role:edit',NULL,20,'','2','1','admin','2019-04-26 16:33:28','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(23,'删除角色','sys:role:del',NULL,20,'','3','1','admin','2019-04-26 16:33:45','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(24,'分配权限','sys:role:auth',NULL,20,'','4','1','admin','2019-04-26 16:34:12','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(25,'单位管理','tenant:tenant','/sys/tenant',3,'','1','0','admin','2019-05-23 21:53:41','admin','2022-11-13 11:48:52',0,'sys/tenant/index',0,NULL,'单位管理','gitee',1,'',''),(26,'修改单位','tenant:tenant:edit','',25,'','2','1','admin','2019-05-23 21:55:27','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(27,'删除单位','tenant:tenant:del',NULL,25,'','3','1','admin','2019-05-23 21:55:48','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(28,'考务管理','exam','/exam',-1,'ant-design:bank-twotone','3','0','admin','2019-04-26 15:12:02','admin','2022-11-13 11:48:52',0,'LAYOUT',0,NULL,'考务管理','gitee',0,'/exam/course',''),(29,'课程管理','exam:course','/exam/course',28,'','1','0','admin','2019-04-26 15:13:45','admin','2022-11-13 11:48:52',0,'exam/course/index',0,NULL,'课程管理','gitee',0,'',''),(30,'新增课程','exam:course:add',NULL,29,'','1','1','admin','2019-04-26 15:21:44','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(31,'修改课程','exam:course:edit',NULL,29,'','2','1','admin','2019-04-26 15:22:27','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(32,'删除课程','exam:course:del',NULL,29,'','3','1','admin','2019-04-26 15:22:43','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(33,'考试管理','exam:exam','/exam/examination',28,'','2','0','admin','2019-04-26 15:14:55','admin','2022-11-13 11:48:52',0,'exam/examination/index',0,NULL,'考试管理','gitee',0,'',''),(34,'新增考试','exam:exam:add',NULL,33,'','1','1','admin','2019-04-26 15:23:30','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(35,'删除考试','exam:exam:del',NULL,33,'','3','1','admin','2019-04-26 15:24:26','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(36,'题目管理',NULL,'/exam/examination_subjects/:id',28,NULL,'7','0','admin','2022-04-11 22:43:26','admin','2022-11-13 11:48:52',0,'exam/examSubjects/index',0,0,NULL,'gitee',1,'','/exam/examination'),(37,'导出题目','exam:exam:subject:export',NULL,33,'','5','1','admin','2019-04-26 15:26:53','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(38,'导入题目','exam:exam:subject:import',NULL,33,'','6','1','admin','2019-04-26 15:28:14','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(39,'新增题目','exam:exam:subject:add',NULL,33,'','7','1','admin','2019-04-26 15:29:01','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(40,'删除题目','exam:exam:subject:del',NULL,33,'','8','1','admin','2019-04-26 15:29:40','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(41,'题库管理','exam:subject','/exam/subject',28,'','3','0','admin','2019-04-26 15:16:47','admin','2022-11-13 11:48:52',0,'exam/subject/index',0,NULL,'题库管理','gitee',0,'',''),(42,'新增题目','exam:subject:bank:add',NULL,41,'','1','1','admin','2019-04-26 15:30:45','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(43,'修改题目','exam:subject:bank:edit',NULL,41,'','2','1','admin','2019-04-26 15:32:00','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(44,'删除题目','exam:subject:bank:del',NULL,41,'','3','1','admin','2019-04-26 15:32:27','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(45,'新增题目分类','exam:subject:category:add',NULL,41,'','4','1','admin','2019-04-26 15:33:27','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(46,'修改题目分类','exam:subject:category:edit',NULL,41,'','5','1','admin','2019-04-26 15:33:56','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(47,'删除题目分类','exam:subject:category:del',NULL,41,'','6','1','admin','2019-04-26 15:34:19','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(48,'导入题目','exam:subject:bank:import',NULL,41,'','7','1','admin','2019-04-26 15:35:09','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(49,'导出题目','exam:subject:bank:export',NULL,41,'','8','1','admin','2019-04-26 15:36:23','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(50,'成绩管理','exam:examRecord','/exam/score',28,'','4','0','admin','2019-04-26 15:18:30','admin','2022-11-13 11:48:52',0,'exam/score/index',0,NULL,'成绩管理','gitee',0,'',''),(51,'导出成绩','exam:examRecord:export',NULL,50,'','30','1','admin','2019-04-26 15:37:19','admin','2022-11-13 11:48:52',0,NULL,0,NULL,NULL,'gitee',0,'',''),(53,'附件管理','attachment','/attachment',-1,'ant-design:profile-outlined','98','0','admin','2022-11-12 12:00:57','admin','2022-11-13 11:48:52',0,'LAYOUT',0,0,NULL,'gitee',0,'',''),(54,'附件列表',NULL,'/attachment/list',53,NULL,'2','0','admin','2022-04-16 15:47:20','admin','2022-11-13 11:48:52',0,'attachment/list/index',0,0,NULL,'gitee',0,'',''),(55,'附件分组',NULL,'/attachment/group',53,NULL,'1','0','admin','2022-04-16 15:47:08','admin','2022-11-13 11:48:52',0,'attachment/group/index',0,0,NULL,'gitee',0,'',''),(56,'语音合成','speech','/speech',-1,'ant-design:codepen-outlined','97','0','admin','2022-11-12 12:01:12','admin','2022-11-13 11:48:52',0,'LAYOUT',0,0,NULL,'gitee',0,'',''),(57,'语音管理','speech:synthesis','/speech/synthesis',56,NULL,'1','0','admin','2022-06-16 22:28:53','admin','2022-11-13 11:48:52',0,'speech/synthesis/index',0,0,NULL,'gitee',0,'',''),(58,'运营管理','operation','/operation',-1,'ant-design:bold-outlined','4','0','admin','2022-11-12 12:02:00','admin','2022-11-13 11:48:52',0,'LAYOUT',0,0,NULL,'gitee',0,'/operation',''),(59,'Banner 管理','operation:banner','/operation/banner',58,NULL,'1','0','admin','2022-11-12 12:00:10','admin','2022-11-13 11:48:52',0,'operation/banner/index',0,0,NULL,'gitee',0,'',''),(60,'个人中心','personal','/personal',-1,'ant-design:user-outlined','99','0','admin','2022-04-15 22:35:22','admin','2022-11-13 11:48:52',0,'LAYOUT',0,NULL,'个人管理','gitee',0,'/personal/details',''),(61,'个人资料','personal:message','/personal/details',60,'','29','0','admin','2019-04-26 15:00:11','admin','2022-11-13 11:48:52',0,'personal/details/index',0,NULL,'个人资料','gitee',0,'',''),(62,'修改密码','personal:password','/personal/password',60,'','30','0','admin','2019-04-26 15:01:18','admin','2022-11-13 11:48:52',0,'personal/password/index',0,NULL,'修改密码','gitee',0,'',''),(64,'成绩详情',NULL,'/exam/score_detail/:id',28,NULL,'8','0','admin','2022-04-12 13:35:12','admin','2022-11-13 11:48:52',0,'exam/scoreDetail/index',0,0,NULL,'gitee',1,'','/exam/score'),(65,'题目详情',NULL,'/exam/subject_detail/:id',28,NULL,'6','0','admin','2022-04-05 09:54:38','admin','2022-11-13 11:48:52',0,'exam/subject/SubjectDetail',0,0,NULL,'gitee',1,'','/exam/subject'),(67,'操作日志','sys:log','/sys/log',3,NULL,'11','0','admin','2022-11-20 14:16:34','admin','2022-11-20 14:16:34',0,'sys/log/index',0,0,NULL,'gitee',0,'',''),(68,'查看操作日志','sys:log:view',NULL,67,NULL,'1','1','admin','2022-11-20 14:20:58','admin','2022-11-20 14:20:58',0,NULL,0,NULL,NULL,'gitee',1,'',''),(73,'查看考试','exam:exam:view',NULL,33,NULL,'1','1','admin','2022-11-20 18:44:51','admin','2022-11-20 18:44:51',0,NULL,0,NULL,NULL,'gitee',1,'',''),(74,'编辑考试','exam:exam:edit',NULL,33,NULL,'2','1','admin','2022-11-20 18:45:11','admin','2022-11-20 18:45:11',0,NULL,0,NULL,NULL,'gitee',1,'',''),(75,'查看成绩','exam:examRecord:view',NULL,50,NULL,'1','1','admin','2022-11-20 18:47:23','admin','2022-11-20 18:47:23',0,NULL,0,NULL,NULL,'gitee',1,'',''),(76,'删除操作日志','sys:log:del',NULL,67,NULL,'2','1','admin','2022-11-20 18:50:33','admin','2022-11-20 18:50:33',0,NULL,0,NULL,NULL,'gitee',1,'',''),(77,'查看单位','tenant:tenant:view',NULL,25,NULL,'1','1','admin','2022-11-20 18:55:12','admin','2022-11-20 18:55:12',0,NULL,0,NULL,NULL,'gitee',1,'',''),(78,'新增单位','tenant:tenant:add',NULL,25,NULL,'1','1','admin','2022-11-20 18:57:18','admin','2022-11-20 18:57:18',0,NULL,0,NULL,NULL,'gitee',1,'',''),(79,'查看用户','sys:user:view',NULL,10,NULL,'1','1','admin','2022-11-20 19:00:04','admin','2022-11-20 19:00:04',0,NULL,0,NULL,NULL,'gitee',1,'',''),(81,'查看角色','sys:role:view',NULL,20,NULL,'1','1','admin','2022-11-20 19:00:55','admin','2022-11-20 19:00:55',0,NULL,0,NULL,NULL,'gitee',1,'',''),(82,'查看菜单','sys:menu:view',NULL,4,NULL,'1','1','admin','2022-11-20 19:01:21','admin','2022-11-20 19:01:21',0,NULL,0,NULL,NULL,'gitee',1,'',''),(83,'查看部门','sys:dept:view',NULL,16,NULL,'1','1','admin','2022-11-20 19:12:41','admin','2022-11-20 19:12:41',0,NULL,0,NULL,NULL,'gitee',1,'',''),(84,'查看课程','exam:course:view',NULL,29,NULL,'1','1','admin','2022-11-20 19:13:01','admin','2022-11-20 19:13:01',0,NULL,0,NULL,NULL,'gitee',1,'',''),(85,'代码生成','sys:gen','/sys/gen',3,NULL,'12','0','admin','2022-11-21 20:54:36','admin','2022-11-21 20:54:36',0,'sys/gen/index',0,0,NULL,'gitee',0,'',''),(86,'查看代码生成','sys:gen:view',NULL,85,NULL,'1','1','admin','2022-11-21 20:55:13','admin','2022-11-21 20:55:13',0,NULL,0,NULL,NULL,'gitee',1,'',''),(87,'编辑代码生成','sys:gen:edit',NULL,85,NULL,'2','1','admin','2022-11-21 20:55:33','admin','2022-11-21 20:55:33',0,NULL,0,NULL,NULL,'gitee',1,'',''),(88,'新增代码生成','sys:gen:add',NULL,85,NULL,'3','1','admin','2022-11-21 20:55:56','admin','2022-11-21 20:55:56',0,NULL,0,NULL,NULL,'gitee',1,'',''),(89,'删除代码生成','sys:gen:del',NULL,85,NULL,'4','1','admin','2022-11-21 20:56:12','admin','2022-11-21 20:56:12',0,NULL,0,NULL,NULL,'gitee',1,'',''),(90,'课程章节',NULL,'/exam/course_chapter/:id',28,NULL,'9','0','admin','2022-11-21 22:53:11','admin','2022-11-21 22:53:11',0,'exam/courseChapter/index',0,0,NULL,'gitee',1,'','/exam/course'),(91,'查看题库','exam:subject:bank:view',NULL,41,NULL,'1','1','admin','2022-11-30 22:42:14','admin','2022-11-30 22:42:14',0,NULL,0,NULL,NULL,'gitee',1,'',''),(92,'消息管理','sys:message','/sys/message',3,NULL,'11','0','admin','2023-02-18 10:17:38','admin','2023-02-18 10:17:38',0,'sys/message/index',0,0,NULL,'gitee',0,'',''),(93,'新增消息','sys:message:add',NULL,92,NULL,'1','1','admin','2023-02-18 10:29:11','admin','2023-02-18 10:29:11',0,NULL,0,NULL,NULL,'gitee',1,'',''),(94,'编辑消息','sys:message:edit',NULL,92,NULL,'2','1','admin','2023-02-18 10:29:29','admin','2023-02-18 10:29:29',0,NULL,0,NULL,NULL,'gitee',1,'',''),(95,'删除消息','sys:message:del',NULL,92,NULL,'3','1','admin','2023-02-18 10:29:46','admin','2023-02-18 10:29:46',0,NULL,0,NULL,NULL,'gitee',1,'',''),(96,'系统配置','sys:config','/sys/config',3,NULL,'13','0','admin','2023-02-21 13:33:57','admin','2023-02-21 13:33:57',0,'sys/config/index',0,0,NULL,'gitee',0,'',''),(97,'新增配置','sys:config:add',NULL,96,NULL,'1','1','admin','2023-02-21 13:34:34','admin','2023-02-21 13:34:34',0,NULL,0,NULL,NULL,'gitee',1,'',''),(98,'修改配置','sys:config:edit',NULL,96,NULL,'2','1','admin','2023-02-21 13:34:53','admin','2023-02-21 13:34:53',0,NULL,0,NULL,NULL,'gitee',1,'',''),(99,'删除配置','sys:config:del',NULL,96,NULL,'3','1','admin','2023-02-21 13:35:10','admin','2023-02-21 13:35:10',0,NULL,0,NULL,NULL,'gitee',1,'',''),(100,'材料题目管理',NULL,'/exam/material_subjects/:materialId/:examinationId*',28,NULL,'5','0','admin','2024-03-26 13:23:24','admin','2024-05-10 13:09:15',0,'exam/materialSubjects/index',0,0,NULL,'gitee',1,'','/exam/subject');
/*!40000 ALTER TABLE `sys_menu` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_message`
--

DROP TABLE IF EXISTS `sys_message`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_message` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `title` varchar(255) DEFAULT NULL COMMENT '消息标题',
  `content` varchar(255) DEFAULT NULL COMMENT '消息内容',
  `type` tinyint(1) unsigned zerofill DEFAULT '0' COMMENT '消息类型，0：站内信',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `sender` varchar(255) NOT NULL COMMENT '发送人',
  `receiver_type` tinyint(1) NOT NULL COMMENT '接收人类型，0：全部用户，1：部分用户，2：部门',
  `status` tinyint(1) NOT NULL COMMENT '状态，0：草稿，1：已发布',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=125 DEFAULT CHARSET=utf8mb3 COMMENT='消息表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_message`
--

LOCK TABLES `sys_message` WRITE;
/*!40000 ALTER TABLE `sys_message` DISABLE KEYS */;
INSERT INTO `sys_message` VALUES (14,'新测验发布：A2-前端验收试卷-43000','你所在的班级「A2-前端验收班级-43000」发布了新测验《A2-前端验收试卷-43000》，请及时登录作答。',1,'teacher','2026-12-18 15:39:37','teacher','2026-12-18 15:39:37',0,'','teacher',1,1),(15,'上课提醒｜数据结构','你教的《数据结构》（23级软件工程1班）将在 10 分钟后（14:00）上课，教室：教A303，本班 30 人。',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(16,'上课提醒｜数据结构','你的《数据结构》将在 10 分钟后（14:00）上课，教室：教A303。记得带好课本，提前到教室～',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(17,'上课提醒｜数据库','你教的《数据库》（23级软件工程1班）将在 10 分钟后（08:00）上课，教室：教A301，本班 30 人。',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(18,'上课提醒｜数据库','你的《数据库》将在 10 分钟后（08:00）上课，教室：教A301。记得带好课本，提前到教室～',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(19,'上课提醒｜Java程序设计','你教的《Java程序设计》（23级软件工程1班）将在 10 分钟后（10:00）上课，教室：教A302，本班 30 人。',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(20,'上课提醒｜Java程序设计','你的《Java程序设计》将在 10 分钟后（10:00）上课，教室：教A302。记得带好课本，提前到教室～',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(21,'上课提醒｜操作系统','你教的《操作系统》（23级软件工程2班）将在 10 分钟后（14:00）上课，教室：教B202，本班 30 人。',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(22,'上课提醒｜操作系统','你的《操作系统》将在 10 分钟后（14:00）上课，教室：教B202。记得带好课本，提前到教室～',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(23,'上课提醒｜数据结构','你教的《数据结构》（23级软件工程2班）将在 10 分钟后（08:00）上课，教室：教A303，本班 30 人。',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(24,'上课提醒｜数据结构','你的《数据结构》将在 10 分钟后（08:00）上课，教室：教A303。记得带好课本，提前到教室～',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(25,'上课提醒｜计算机网络','你教的《计算机网络》（23级软件工程2班）将在 10 分钟后（10:00）上课，教室：教B201，本班 30 人。',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(26,'上课提醒｜计算机网络','你的《计算机网络》将在 10 分钟后（10:00）上课，教室：教B201。记得带好课本，提前到教室～',0,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'','课小喵',1,1),(27,'上课提醒｜Java程序设计','你教的《Java程序设计》（23级软件工程3班）将在 10 分钟后（10:00）上课，教室：教A302，本班 30 人。',0,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'','课小喵',1,1),(28,'上课提醒｜Java程序设计','你的《Java程序设计》将在 10 分钟后（10:00）上课，教室：教A302。记得带好课本，提前到教室～',0,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'','课小喵',1,1),(29,'上课提醒｜数据库','你教的《数据库》（23级软件工程3班）将在 10 分钟后（08:00）上课，教室：教A301，本班 30 人。',0,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'','课小喵',1,1),(30,'上课提醒｜数据库','你的《数据库》将在 10 分钟后（08:00）上课，教室：教A301。记得带好课本，提前到教室～',0,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'','课小喵',1,1),(31,'上课提醒｜数据结构','你教的《数据结构》（23级软件工程3班）将在 10 分钟后（14:00）上课，教室：教A303，本班 30 人。',0,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'','课小喵',1,1),(32,'上课提醒｜数据结构','你的《数据结构》将在 10 分钟后（14:00）上课，教室：教A303。记得带好课本，提前到教室～',0,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'','课小喵',1,1),(82,'新测验发布：数据结构1','你所在的班级「23级软件工程1班·数据结构」发布了新测验《数据结构1》（截止 12-21 04:02），请按时登录作答。',1,'T30101','2026-12-20 11:35:23','T30101','2026-12-20 11:35:23',0,'','T30101',1,1),(83,'新测验发布：2222','你所在的班级「23级软件工程1班·数据结构」发布了新测验《2222》（截止 12-20 17:59），请按时登录作答。',1,'T30101','2026-12-20 11:38:02','T30101','2026-12-20 11:38:02',0,'','T30101',1,1),(84,'新测验发布：444','你所在的班级「23级软件工程1班·数据结构」发布了新测验《444》（截止 12-20 12:40），请按时登录作答。',1,'T30101','2026-12-20 11:41:38','T30101','2026-12-20 11:41:38',0,'','T30101',1,1),(102,'新测验发布：2222','你所在的班级「23级软件工程1班·数据结构」发布了新测验《2222》（截止 12-22 00:00），请按时登录作答。',1,'T30101','2026-12-20 12:00:34','T30101','2026-12-20 12:00:34',0,'','T30101',1,1),(105,'新测验发布：33','你所在的班级「23级软件工程1班·数据结构」发布了新测验《33》（截止 12-22 00:00），请按时登录作答。',1,'T30101','2026-12-20 12:05:49','T30101','2026-12-20 12:05:49',0,'','T30101',1,1),(118,'成绩发布：33','「23级软件工程1班·数据结构」的《33》成绩已发布，快去看看分数和老师评语吧。',0,'system','2026-12-20 14:43:11','system','2026-12-20 14:43:11',0,'','system',1,1),(119,'成绩发布：33','「23级软件工程1班·数据结构」的《33》成绩已发布，快去看看分数和老师评语吧。',0,'system','2026-12-20 14:43:22','system','2026-12-20 14:43:22',0,'','system',1,1),(120,'新测验发布：R5-2c-同号跨题型','你所在的班级「23级软件工程1班·数据结构」发布了新测验《R5-2c-同号跨题型》（截止 12-21 00:00），请按时登录作答。',1,'T30101','2026-12-20 14:57:19','T30101','2026-12-20 14:57:19',0,'','T30101',1,1),(121,'班级新成员：23级软件工程3班·数据库','于博文（23301301） 加入了「23级软件工程3班·数据库」，当前已加入 1 人 / 应到 30 人，还有 29 人未加入。去「班级」页查看名单吧。',0,'system','2026-12-20 15:03:23','system','2026-12-20 15:03:23',0,'','system',1,1),(122,'班级新成员：23级软件工程3班·Web前端开发','于博文（23301301） 加入了「23级软件工程3班·Web前端开发」，当前已加入 1 人 / 应到 30 人，还有 29 人未加入。去「班级」页查看名单吧。',0,'system','2026-12-20 15:03:26','system','2026-12-20 15:03:26',0,'','system',1,1),(123,'班级新成员：23级软件工程3班·数据结构','于博文（23301301） 加入了「23级软件工程3班·数据结构」，当前已加入 1 人 / 应到 30 人，还有 29 人未加入。去「班级」页查看名单吧。',0,'system','2026-12-20 15:03:27','system','2026-12-20 15:03:27',0,'','system',1,1),(124,'新测验发布：R5-2c-同号跨题型','你所在的班级「23级软件工程1班·数据结构、23级软件工程3班·数据结构」发布了新测验《R5-2c-同号跨题型》（截止 12-24 00:00），请按时登录作答。',1,'T30101','2026-12-20 15:05:12','T30101','2026-12-20 15:05:12',0,'','T30101',1,1);
/*!40000 ALTER TABLE `sys_message` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_message_read`
--

DROP TABLE IF EXISTS `sys_message_read`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_message_read` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `message_id` bigint NOT NULL COMMENT '消息 ID',
  `receiver_id` bigint NOT NULL COMMENT '接收人 ID',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_message_id` (`message_id`),
  KEY `idx_receiver_id` (`receiver_id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=25 DEFAULT CHARSET=utf8mb3 COMMENT='已读消息表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_message_read`
--

LOCK TABLES `sys_message_read` WRITE;
/*!40000 ALTER TABLE `sys_message_read` DISABLE KEYS */;
INSERT INTO `sys_message_read` VALUES (14,14,5,'student','2026-12-18 15:39:43','student','2026-12-18 15:39:43',0,'gitee'),(15,31,401,'T30101','2026-12-18 22:20:52','T30101','2026-12-18 22:20:52',0,'gitee'),(16,29,401,'T30101','2026-12-18 22:20:53','T30101','2026-12-18 22:20:53',0,'gitee'),(17,82,403,'23301101','2026-12-20 11:35:54','23301101','2026-12-20 11:35:54',0,'gitee'),(18,16,403,'23301101','2026-12-20 14:15:19','23301101','2026-12-20 14:15:19',0,'gitee'),(19,18,403,'23301101','2026-12-20 14:15:19','23301101','2026-12-20 14:15:19',0,'gitee'),(20,20,403,'23301101','2026-12-20 14:15:19','23301101','2026-12-20 14:15:19',0,'gitee'),(21,83,403,'23301101','2026-12-20 14:15:19','23301101','2026-12-20 14:15:19',0,'gitee'),(22,84,403,'23301101','2026-12-20 14:15:19','23301101','2026-12-20 14:15:19',0,'gitee'),(23,102,403,'23301101','2026-12-20 14:15:19','23301101','2026-12-20 14:15:19',0,'gitee'),(24,105,403,'23301101','2026-12-20 14:15:19','23301101','2026-12-20 14:15:19',0,'gitee');
/*!40000 ALTER TABLE `sys_message_read` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_message_receiver`
--

DROP TABLE IF EXISTS `sys_message_receiver`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_message_receiver` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `message_id` bigint NOT NULL COMMENT '消息 ID',
  `receiver_id` bigint NOT NULL COMMENT '接收人 ID',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `type` tinyint(1) unsigned zerofill NOT NULL DEFAULT '0' COMMENT '消息类型，0：站内信',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_message_id` (`message_id`),
  KEY `idx_receiver_id` (`receiver_id`) USING BTREE,
  KEY `idx_type` (`type`)
) ENGINE=InnoDB AUTO_INCREMENT=680 DEFAULT CHARSET=utf8mb3 COMMENT='消息接收表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_message_receiver`
--

LOCK TABLES `sys_message_receiver` WRITE;
/*!40000 ALTER TABLE `sys_message_receiver` DISABLE KEYS */;
INSERT INTO `sys_message_receiver` VALUES (46,14,5,'teacher','2026-12-18 15:39:37','teacher','2026-12-18 15:39:37',0,'',0),(47,15,401,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(48,16,403,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(49,16,404,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(50,16,405,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(51,16,406,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(52,16,407,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(53,16,408,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(54,16,409,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(55,16,410,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(56,16,411,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(57,16,412,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(58,16,413,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(59,16,414,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(60,16,415,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(61,16,416,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(62,16,417,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(63,16,418,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(64,16,419,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(65,16,420,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(66,16,421,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(67,16,422,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(68,16,423,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(69,16,424,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(70,16,425,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(71,16,426,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(72,16,427,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(73,16,428,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(74,16,429,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(75,16,430,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(76,16,431,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(77,16,432,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(78,17,4,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(79,18,403,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(80,18,404,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(81,18,405,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(82,18,406,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(83,18,407,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(84,18,408,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(85,18,409,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(86,18,410,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(87,18,411,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(88,18,412,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(89,18,413,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(90,18,414,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(91,18,415,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(92,18,416,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(93,18,417,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(94,18,418,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(95,18,419,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(96,18,420,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(97,18,421,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(98,18,422,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(99,18,423,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(100,18,424,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(101,18,425,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(102,18,426,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(103,18,427,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(104,18,428,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(105,18,429,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(106,18,430,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(107,18,431,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(108,18,432,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(109,19,402,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(110,20,403,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(111,20,404,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(112,20,405,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(113,20,406,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(114,20,407,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(115,20,408,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(116,20,409,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(117,20,410,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(118,20,411,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(119,20,412,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(120,20,413,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(121,20,414,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(122,20,415,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(123,20,416,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(124,20,417,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(125,20,418,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(126,20,419,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(127,20,420,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(128,20,421,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(129,20,422,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(130,20,423,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(131,20,424,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(132,20,425,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(133,20,426,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(134,20,427,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(135,20,428,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(136,20,429,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(137,20,430,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(138,20,431,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(139,20,432,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(140,21,402,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(141,22,433,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(142,22,434,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(143,22,435,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(144,22,436,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(145,22,437,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(146,22,438,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(147,22,439,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(148,22,440,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(149,22,441,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(150,22,442,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(151,22,443,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(152,22,444,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(153,22,445,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(154,22,446,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(155,22,447,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(156,22,448,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(157,22,449,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(158,22,450,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(159,22,451,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(160,22,452,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(161,22,453,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(162,22,454,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(163,22,455,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(164,22,456,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(165,22,457,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(166,22,458,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(167,22,459,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(168,22,460,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(169,22,461,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(170,22,462,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(171,23,401,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(172,24,433,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(173,24,434,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(174,24,435,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(175,24,436,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(176,24,437,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(177,24,438,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(178,24,439,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(179,24,440,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(180,24,441,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(181,24,442,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(182,24,443,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(183,24,444,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(184,24,445,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(185,24,446,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(186,24,447,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(187,24,448,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(188,24,449,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(189,24,450,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(190,24,451,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(191,24,452,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(192,24,453,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(193,24,454,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(194,24,455,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(195,24,456,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(196,24,457,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(197,24,458,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(198,24,459,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(199,24,460,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(200,24,461,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(201,24,462,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(202,25,4,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(203,26,433,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(204,26,434,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(205,26,435,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(206,26,436,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(207,26,437,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(208,26,438,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(209,26,439,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(210,26,440,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(211,26,441,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(212,26,442,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(213,26,443,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(214,26,444,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(215,26,445,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(216,26,446,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(217,26,447,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(218,26,448,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(219,26,449,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(220,26,450,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(221,26,451,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(222,26,452,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(223,26,453,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(224,26,454,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(225,26,455,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(226,26,456,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(227,26,457,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(228,26,458,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(229,26,459,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(230,26,460,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(231,26,461,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(232,26,462,'课小喵','2026-12-18 20:48:50','课小喵','2026-12-18 20:48:50',0,'',0),(233,27,4,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(234,28,463,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(235,28,464,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(236,28,465,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(237,28,466,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(238,28,467,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(239,28,468,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(240,28,469,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(241,28,470,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(242,28,471,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(243,28,472,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(244,28,473,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(245,28,474,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(246,28,475,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(247,28,476,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(248,28,477,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(249,28,478,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(250,28,479,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(251,28,480,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(252,28,481,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(253,28,482,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(254,28,483,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(255,28,484,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(256,28,485,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(257,28,486,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(258,28,487,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(259,28,488,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(260,28,489,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(261,28,490,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(262,28,491,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(263,28,492,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(264,29,401,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(265,30,463,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(266,30,464,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(267,30,465,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(268,30,466,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(269,30,467,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(270,30,468,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(271,30,469,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(272,30,470,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(273,30,471,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(274,30,472,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(275,30,473,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(276,30,474,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(277,30,475,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(278,30,476,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(279,30,477,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(280,30,478,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(281,30,479,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(282,30,480,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(283,30,481,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(284,30,482,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(285,30,483,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(286,30,484,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(287,30,485,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(288,30,486,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(289,30,487,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(290,30,488,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(291,30,489,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(292,30,490,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(293,30,491,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(294,30,492,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(295,31,401,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(296,32,463,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(297,32,464,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(298,32,465,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(299,32,466,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(300,32,467,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(301,32,468,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(302,32,469,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(303,32,470,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(304,32,471,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(305,32,472,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(306,32,473,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(307,32,474,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(308,32,475,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(309,32,476,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(310,32,477,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(311,32,478,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(312,32,479,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(313,32,480,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(314,32,481,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(315,32,482,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(316,32,483,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(317,32,484,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(318,32,485,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(319,32,486,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(320,32,487,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(321,32,488,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(322,32,489,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(323,32,490,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(324,32,491,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(325,32,492,'课小喵','2026-12-18 20:48:51','课小喵','2026-12-18 20:48:51',0,'',0),(636,82,403,'T30101','2026-12-20 11:35:23','T30101','2026-12-20 11:35:23',0,'',0),(637,83,403,'T30101','2026-12-20 11:38:02','T30101','2026-12-20 11:38:02',0,'',0),(638,84,403,'T30101','2026-12-20 11:41:38','T30101','2026-12-20 11:41:38',0,'',0),(656,102,403,'T30101','2026-12-20 12:00:34','T30101','2026-12-20 12:00:34',0,'',0),(659,105,403,'T30101','2026-12-20 12:05:49','T30101','2026-12-20 12:05:49',0,'',0),(672,118,403,'system','2026-12-20 14:43:11','system','2026-12-20 14:43:11',0,'',0),(673,119,403,'system','2026-12-20 14:43:22','system','2026-12-20 14:43:22',0,'',0),(674,120,403,'T30101','2026-12-20 14:57:19','T30101','2026-12-20 14:57:19',0,'',0),(675,121,401,'system','2026-12-20 15:03:23','system','2026-12-20 15:03:23',0,'',0),(676,122,401,'system','2026-12-20 15:03:26','system','2026-12-20 15:03:26',0,'',0),(677,123,401,'system','2026-12-20 15:03:27','system','2026-12-20 15:03:27',0,'',0),(678,124,403,'T30101','2026-12-20 15:05:12','T30101','2026-12-20 15:05:12',0,'',0),(679,124,463,'T30101','2026-12-20 15:05:12','T30101','2026-12-20 15:05:12',0,'',0);
/*!40000 ALTER TABLE `sys_message_receiver` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_news`
--

DROP TABLE IF EXISTS `sys_news`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_news` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `title` varchar(1024) DEFAULT NULL COMMENT '标题',
  `location` varchar(255) DEFAULT NULL COMMENT '跳转页面',
  `status` tinyint(1) DEFAULT NULL COMMENT '状态',
  `creator` varchar(128) DEFAULT NULL,
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL,
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) DEFAULT NULL,
  `tenant_code` varchar(16) DEFAULT NULL COMMENT '租户编号',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_news`
--

LOCK TABLES `sys_news` WRITE;
/*!40000 ALTER TABLE `sys_news` DISABLE KEYS */;
/*!40000 ALTER TABLE `sys_news` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_role`
--

DROP TABLE IF EXISTS `sys_role`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_role` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `role_name` varchar(16) NOT NULL DEFAULT '' COMMENT '角色名称',
  `role_code` varchar(64) NOT NULL DEFAULT '' COMMENT '角色 code',
  `role_desc` varchar(128) NOT NULL DEFAULT '' COMMENT '角色描述',
  `is_default` tinyint(1) NOT NULL DEFAULT '0' COMMENT '是否默认 0-否，1-是',
  `status` tinyint(1) NOT NULL DEFAULT '0' COMMENT '启用禁用状态 0-启用，1-禁用',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL DEFAULT '' COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户 code',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `index_role_code` (`role_code`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb3 COMMENT='角色表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_role`
--

LOCK TABLES `sys_role` WRITE;
/*!40000 ALTER TABLE `sys_role` DISABLE KEYS */;
INSERT INTO `sys_role` VALUES (1,'超级管理员','role_admin','超级管理员',0,0,'admin','2019-10-07 15:02:17','admin','2019-10-07 14:53:50',0,'gitee'),(2,'预览角色','role_preview','只有查看权限',1,0,'admin','2022-11-13 13:24:39','admin','2022-11-13 13:24:39',0,'gitee'),(3,'教师','role_teacher','题库维护、组卷发布、查看全部成绩',0,0,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(4,'学生','role_student','参加考试、只读自己的成绩',0,0,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee');
/*!40000 ALTER TABLE `sys_role` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_role_menu`
--

DROP TABLE IF EXISTS `sys_role_menu`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_role_menu` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `role_id` bigint NOT NULL,
  `menu_id` bigint NOT NULL,
  `creator` varchar(128) DEFAULT '',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT '',
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) DEFAULT '',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=476 DEFAULT CHARSET=utf8mb3;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_role_menu`
--

LOCK TABLES `sys_role_menu` WRITE;
/*!40000 ALTER TABLE `sys_role_menu` DISABLE KEYS */;
INSERT INTO `sys_role_menu` VALUES (1,1,1,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(2,1,2,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(3,1,3,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(4,1,4,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(5,1,5,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(6,1,6,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(7,1,7,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(8,1,8,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(9,1,9,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(10,1,10,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(11,1,11,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(12,1,12,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(13,1,13,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(14,1,14,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(15,1,15,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(17,1,17,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(18,1,18,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(19,1,19,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(20,1,20,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(21,1,21,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(22,1,22,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(23,1,23,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(24,1,24,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(25,1,25,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(26,1,26,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(27,1,27,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(28,1,28,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(29,1,29,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(30,1,30,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(31,1,31,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(32,1,32,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(33,1,33,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(34,1,34,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(35,1,35,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(36,1,36,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(37,1,37,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(38,1,38,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(39,1,39,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(40,1,40,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(41,1,41,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(42,1,42,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(43,1,43,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(44,1,44,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(45,1,45,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(46,1,46,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(47,1,47,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(48,1,48,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(49,1,49,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(50,1,50,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(51,1,51,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(53,1,53,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(54,1,54,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(55,1,55,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(56,1,56,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(57,1,57,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(58,1,58,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(59,1,59,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(60,1,60,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(61,1,61,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(62,1,62,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(63,1,63,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(64,1,64,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(65,1,65,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(67,2,1,'','2022-11-13 13:26:11','','2022-11-13 13:26:11',0,''),(68,2,2,'','2022-11-13 13:26:11','','2022-11-13 13:26:11',0,''),(69,2,63,'','2022-11-13 13:26:11','','2026-12-16 18:45:57',1,''),(70,2,61,'','2022-11-13 13:26:11','','2026-12-16 18:45:57',1,''),(72,2,60,'','2022-11-20 14:46:39','','2022-11-20 14:46:39',0,''),(73,1,67,'','2022-11-13 13:26:11','','2022-11-13 13:26:11',0,''),(74,1,68,'','2022-11-13 13:26:11','','2022-11-13 13:26:11',0,''),(79,1,73,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(80,1,74,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(81,1,75,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(82,1,76,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(83,1,77,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(84,1,78,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(85,1,79,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(86,1,80,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(87,1,81,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(88,1,82,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(89,1,83,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(90,1,84,NULL,'2022-05-18 22:38:51','','2026-12-15 11:24:50',0,''),(119,2,77,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(120,2,79,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(121,2,81,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(122,2,82,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(123,2,68,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(124,2,69,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(125,2,73,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(126,2,75,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(127,2,83,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(128,2,84,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(129,2,25,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(130,2,3,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(131,2,10,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(132,2,20,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(133,2,4,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(134,2,67,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(136,2,28,'','2022-11-20 19:13:28','','2022-11-20 19:13:28',0,''),(137,2,33,'','2022-11-20 19:13:28','','2022-11-20 19:13:28',0,''),(138,2,50,'','2022-11-20 19:13:28','','2022-11-20 19:13:28',0,''),(139,2,16,'','2022-11-20 19:13:28','','2026-12-16 18:45:57',1,''),(140,2,29,'','2022-11-20 19:13:28','','2022-11-20 19:13:28',0,''),(141,1,85,'','2022-11-21 20:57:59','','2022-11-21 20:57:59',0,''),(142,1,86,'','2022-11-21 20:57:59','','2022-11-21 20:57:59',0,''),(143,1,87,'','2022-11-21 20:57:59','','2022-11-21 20:57:59',0,''),(144,1,88,'','2022-11-21 20:57:59','','2022-11-21 20:57:59',0,''),(145,1,89,'','2022-11-21 20:57:59','','2022-11-21 20:57:59',0,''),(146,2,86,'','2022-11-21 20:58:13','','2026-12-16 18:45:57',1,''),(147,2,85,'','2022-11-21 20:58:13','','2026-12-16 18:45:57',1,''),(406,1,90,'','2022-11-21 23:00:52','','2022-11-21 23:00:52',0,''),(426,2,90,'','2022-11-21 23:01:06','','2026-12-16 18:45:57',1,''),(445,2,91,'','2022-11-30 22:42:31','','2026-12-16 18:45:57',1,''),(446,2,92,'','2022-11-30 22:42:31','','2026-12-16 18:45:57',1,''),(447,2,93,'','2022-11-30 22:42:31','','2026-12-16 18:45:57',1,''),(448,2,94,'','2022-11-30 22:42:31','','2026-12-16 18:45:57',1,''),(449,2,95,'','2022-11-30 22:42:31','','2026-12-16 18:45:57',1,''),(450,2,96,'','2022-11-30 22:42:31','','2026-12-16 18:45:57',1,''),(451,2,97,'','2022-11-30 22:42:31','','2026-12-16 18:45:57',1,''),(452,2,98,'','2022-11-30 22:42:31','','2026-12-16 18:45:57',1,''),(453,2,99,'','2022-11-30 22:42:31','','2026-12-16 18:45:57',1,''),(454,3,1,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(455,3,2,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(456,3,28,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(457,3,29,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(458,3,33,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(459,3,41,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(460,3,50,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(461,3,60,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(469,4,1,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(470,4,2,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(471,4,28,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(472,4,29,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(473,4,33,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(474,4,50,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(475,4,60,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee');
/*!40000 ALTER TABLE `sys_role_menu` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_sms`
--

DROP TABLE IF EXISTS `sys_sms`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_sms` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT 'id',
  `receiver` varchar(255) DEFAULT NULL COMMENT '接收方',
  `content` varchar(512) DEFAULT NULL COMMENT '发送内容',
  `response` varchar(512) DEFAULT NULL COMMENT '消息响应',
  `creator` varchar(128) DEFAULT NULL,
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL,
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) DEFAULT NULL,
  `tenant_code` varchar(16) DEFAULT NULL COMMENT '租户编号',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COMMENT='消息发送表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_sms`
--

LOCK TABLES `sys_sms` WRITE;
/*!40000 ALTER TABLE `sys_sms` DISABLE KEYS */;
/*!40000 ALTER TABLE `sys_sms` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_speech_synthesis`
--

DROP TABLE IF EXISTS `sys_speech_synthesis`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_speech_synthesis` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `text` varchar(255) NOT NULL DEFAULT '' COMMENT '文字',
  `attach_id` bigint NOT NULL DEFAULT '0' COMMENT '附件 ID',
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) unsigned zerofill NOT NULL COMMENT '删除标记',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  `remark` varchar(255) DEFAULT NULL COMMENT '备注',
  `name` varchar(255) NOT NULL DEFAULT '' COMMENT '名称',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_speech_synthesis`
--

LOCK TABLES `sys_speech_synthesis` WRITE;
/*!40000 ALTER TABLE `sys_speech_synthesis` DISABLE KEYS */;
/*!40000 ALTER TABLE `sys_speech_synthesis` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_student`
--

DROP TABLE IF EXISTS `sys_student`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_student` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `student_name` varchar(128) DEFAULT NULL COMMENT '学生姓名',
  `phone` varchar(11) DEFAULT NULL COMMENT '电话号码',
  `born` date DEFAULT NULL,
  `sex` tinyint(1) DEFAULT NULL COMMENT '难度等级',
  `address` varchar(255) DEFAULT NULL COMMENT '部门 id',
  `grade` varchar(32) DEFAULT NULL COMMENT '详细描述',
  `school` varchar(32) DEFAULT NULL COMMENT '就读学校',
  `wechat` varchar(64) DEFAULT NULL COMMENT '微信',
  `city_id` bigint DEFAULT NULL COMMENT '城市 id',
  `county_id` bigint DEFAULT NULL COMMENT '县 id',
  `creator` varchar(16) NOT NULL COMMENT '创建人',
  `create_date` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(16) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `del_flag` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL,
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COMMENT='学生表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_student`
--

LOCK TABLES `sys_student` WRITE;
/*!40000 ALTER TABLE `sys_student` DISABLE KEYS */;
/*!40000 ALTER TABLE `sys_student` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_tenant`
--

DROP TABLE IF EXISTS `sys_tenant`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_tenant` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户标识',
  `tenant_name` varchar(128) NOT NULL DEFAULT '' COMMENT '租户名称',
  `tenant_desc` varchar(255) DEFAULT NULL COMMENT '租户描述信息',
  `status` tinyint(1) NOT NULL DEFAULT '0' COMMENT '状态',
  `creator` varchar(128) NOT NULL DEFAULT '',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT '',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记',
  `role_id` bigint DEFAULT NULL COMMENT '角色 ID',
  `init_status` tinyint(1) DEFAULT '0' COMMENT '初始化状态，0-未初始化，1：初始化中，2：初始化完成',
  `image_id` bigint DEFAULT NULL COMMENT '图片',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `idx_tenant_code` (`tenant_code`),
  KEY `idx_is_del` (`is_deleted`),
  KEY `idx_status` (`status`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb3 COMMENT='租户信息表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_tenant`
--

LOCK TABLES `sys_tenant` WRITE;
/*!40000 ALTER TABLE `sys_tenant` DISABLE KEYS */;
INSERT INTO `sys_tenant` VALUES (1,'gitee','码云','码云',1,'admin','2019-05-23 21:46:36','admin','2022-05-20 13:26:27',0,NULL,2,NULL);
/*!40000 ALTER TABLE `sys_tenant` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_user`
--

DROP TABLE IF EXISTS `sys_user`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_user` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `name` varchar(16) DEFAULT '' COMMENT '用户姓名',
  `phone` varchar(16) DEFAULT NULL,
  `avatar_id` bigint DEFAULT NULL COMMENT '头像 id',
  `email` varchar(128) DEFAULT NULL COMMENT '邮箱地址',
  `born` date DEFAULT NULL COMMENT '出生日期',
  `status` tinyint(1) NOT NULL DEFAULT '0',
  `gender` tinyint(1) DEFAULT NULL COMMENT '性别',
  `dept_id` bigint DEFAULT NULL COMMENT '部门 id',
  `user_desc` varchar(128) DEFAULT NULL COMMENT '详细描述',
  `parent_uid` bigint DEFAULT NULL COMMENT '父账号 id',
  `street_id` bigint DEFAULT NULL COMMENT '街道 id',
  `county_id` bigint DEFAULT NULL COMMENT '国家 id',
  `city_id` bigint DEFAULT NULL COMMENT '城市 id',
  `province_id` bigint DEFAULT NULL COMMENT '省 id',
  `login_time` datetime DEFAULT NULL COMMENT '最后登录时间',
  `lock_time` datetime DEFAULT NULL COMMENT '锁定账号时间',
  `wechat` varchar(128) DEFAULT NULL COMMENT '微信号',
  `signature` varchar(512) DEFAULT NULL COMMENT '个性签名',
  `family_role` tinyint(1) DEFAULT NULL COMMENT '家庭角色',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '',
  `cohort_id` bigint DEFAULT NULL COMMENT '行政班 id（仅学生）',
  `college` varchar(64) DEFAULT NULL COMMENT '所属学院（教师）',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `idx_phone_tenant` (`phone`,`tenant_code`) USING BTREE,
  KEY `idx_dept_id` (`dept_id`),
  KEY `idx_name` (`name`)
) ENGINE=InnoDB AUTO_INCREMENT=515 DEFAULT CHARSET=utf8mb3 COMMENT='用户信息表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_user`
--

LOCK TABLES `sys_user` WRITE;
/*!40000 ALTER TABLE `sys_user` DISABLE KEYS */;
INSERT INTO `sys_user` VALUES (1,'管理员','15521089123',1,'1633736729@qq.com','1988-07-03',0,0,1,'管理员',NULL,NULL,NULL,530100,530000,'2022-06-08 13:27:48',NULL,NULL,'测试',NULL,'admin','2020-04-05 19:58:07','admin','2024-05-10 13:11:55',0,'gitee',NULL,NULL),(2,'预览账号','',2,NULL,NULL,0,0,1,NULL,1,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'admin','2022-11-13 13:27:58','admin','2022-11-13 13:28:20',0,'gitee',NULL,NULL),(4,'张三','13800000001',NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'system','2026-12-15 11:10:24','system','2026-12-18 17:30:43',0,'gitee',NULL,'计算机学院'),(5,'李同学','13800000002',NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'system','2026-12-15 11:10:24','system','2026-12-18 21:44:49',0,'gitee',NULL,NULL),(401,'李四','13800000021',NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',NULL,'计算机学院'),(402,'王五','13800000022',NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',NULL,'计算机学院'),(403,'于子涵',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-20 14:19:13',0,'gitee',38,NULL),(404,'尹语嫣',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(405,'孙超',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(406,'任佳琪',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(407,'顾强',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(408,'谢欣怡',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(409,'金浩然',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(410,'莫明',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(411,'田博文',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(412,'熊丽',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(413,'赵浩',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(414,'苏雅琪',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(415,'史涛',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(416,'林诗雨',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(417,'谭静',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(418,'严宇',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(419,'曹明轩',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(420,'方娟',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(421,'刘俊杰',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(422,'余敏',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(423,'段晨',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(424,'胡欣妍',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(425,'卢杰',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(426,'龚梓涵',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(427,'许娜',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(428,'贾华',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(429,'汤俊熙',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(430,'潘艳',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(431,'江一鸣',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(432,'徐芳',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',35,NULL),(433,'于强',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(434,'尹欣怡',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(435,'孙浩然',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(436,'任明',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(437,'顾博文',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(438,'谢丽',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(439,'金浩',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(440,'莫雅琪',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(441,'田涛',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(442,'熊诗雨',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(443,'赵静',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(444,'苏宇',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(445,'史明轩',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(446,'林娟',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(447,'谭俊杰',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(448,'严敏',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(449,'曹晨',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(450,'方欣妍',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(451,'刘杰',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(452,'余梓涵',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(453,'段娜',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(454,'胡华',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(455,'卢俊熙',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(456,'龚艳',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(457,'许一鸣',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(458,'贾芳',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(459,'汤文',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(460,'潘可馨',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(461,'江勇',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(462,'徐嘉怡',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',36,NULL),(463,'于博文',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(464,'尹丽',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(465,'孙浩',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(466,'任雅琪',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(467,'顾涛',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(468,'谢诗雨',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(469,'金静',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(470,'莫宇',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(471,'田明轩',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(472,'熊娟',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(473,'赵俊杰',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(474,'苏敏',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(475,'史晨',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(476,'林欣妍',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(477,'谭杰',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(478,'严梓涵',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(479,'曹娜',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(480,'方华',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(481,'刘俊熙',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(482,'余艳',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(483,'段一鸣',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(484,'胡芳',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(485,'卢文',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(486,'龚可馨',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(487,'许勇',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(488,'贾嘉怡',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(489,'汤伟',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(490,'潘刚',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(491,'江子轩',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',37,NULL),(492,'徐洋',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 21:44:33',0,'gitee',37,NULL),(496,'钱七','13800000088',NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'admin','2026-12-18 18:47:09','admin','2026-12-18 18:47:09',0,'gitee',NULL,'计算机学院'),(505,'王小明',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee',46,NULL),(506,'李静',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee',46,NULL),(507,'陈浩然',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee',46,NULL),(508,'周雨欣',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee',46,NULL),(509,'吴子豪',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee',46,NULL),(510,'郑雅琪',NULL,NULL,NULL,NULL,0,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee',46,NULL);
/*!40000 ALTER TABLE `sys_user` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_user_auths`
--

DROP TABLE IF EXISTS `sys_user_auths`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_user_auths` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id` bigint NOT NULL COMMENT '用户 ID',
  `identity_type` tinyint(1) NOT NULL COMMENT '登录类型，手机号、邮箱、用户名或第三方应用名称（微信 微博等）',
  `identifier` varchar(128) NOT NULL COMMENT '标识，手机号、邮箱、用户名或第三方应用的唯一标识',
  `credential` varchar(512) DEFAULT NULL COMMENT '密码凭证，站内的保存密码，站外的不保存或保存 token',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL DEFAULT '' COMMENT '租户编号',
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE KEY `idx_identifier` (`identifier`,`tenant_code`) USING BTREE,
  KEY `idx_user_id` (`user_id`),
  KEY `idx_identify_type` (`identity_type`),
  KEY `idx_is_del` (`is_deleted`)
) ENGINE=InnoDB AUTO_INCREMENT=512 DEFAULT CHARSET=utf8mb3 COMMENT='用户授权表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_user_auths`
--

LOCK TABLES `sys_user_auths` WRITE;
/*!40000 ALTER TABLE `sys_user_auths` DISABLE KEYS */;
INSERT INTO `sys_user_auths` VALUES (1,1,1,'admin','$2b$10$eLxQ2qN/WBEfo664JC0spe/PYaR5xbdbXAMGpNt/2L0rulAj4S9Ze','admin','2020-02-29 16:13:29','admin','2026-12-15 10:11:04',0,'gitee'),(2,2,1,'preview','$2b$10$eLxQ2qN/WBEfo664JC0spe/PYaR5xbdbXAMGpNt/2L0rulAj4S9Ze','admin','2022-11-13 13:27:58','admin','2026-12-15 10:11:04',0,'gitee'),(3,4,1,'teacher','$2b$10$BfJCp8kHvgVBgXcZZ67k0unKKGM8kw8haPvPvzKhy.i5i7bJklCE6','system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(4,5,1,'student','$2b$10$WIszye5S.IskcThesaVQjeX1zLcozrWhL1UAWwCVEdMEk88CkS8hW','system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(400,4,1,'T30103','','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(401,401,1,'T30101','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(402,402,1,'T30102','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(403,403,1,'23301101','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(404,404,1,'23301102','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(405,405,1,'23301103','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(406,406,1,'23301104','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(407,407,1,'23301105','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(408,408,1,'23301106','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(409,409,1,'23301107','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(410,410,1,'23301108','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(411,411,1,'23301109','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(412,412,1,'23301110','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(413,413,1,'23301111','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(414,414,1,'23301112','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(415,415,1,'23301113','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(416,416,1,'23301114','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(417,417,1,'23301115','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(418,418,1,'23301116','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(419,419,1,'23301117','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(420,420,1,'23301118','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(421,421,1,'23301119','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(422,422,1,'23301120','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(423,423,1,'23301121','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(424,424,1,'23301122','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(425,425,1,'23301123','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(426,426,1,'23301124','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(427,427,1,'23301125','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(428,428,1,'23301126','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(429,429,1,'23301127','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(430,430,1,'23301128','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(431,431,1,'23301129','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(432,432,1,'23301130','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(433,433,1,'23301201','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(434,434,1,'23301202','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(435,435,1,'23301203','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(436,436,1,'23301204','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(437,437,1,'23301205','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(438,438,1,'23301206','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(439,439,1,'23301207','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(440,440,1,'23301208','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(441,441,1,'23301209','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(442,442,1,'23301210','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(443,443,1,'23301211','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(444,444,1,'23301212','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(445,445,1,'23301213','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(446,446,1,'23301214','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(447,447,1,'23301215','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(448,448,1,'23301216','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(449,449,1,'23301217','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(450,450,1,'23301218','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(451,451,1,'23301219','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(452,452,1,'23301220','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(453,453,1,'23301221','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(454,454,1,'23301222','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(455,455,1,'23301223','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(456,456,1,'23301224','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(457,457,1,'23301225','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(458,458,1,'23301226','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(459,459,1,'23301227','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(460,460,1,'23301228','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(461,461,1,'23301229','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(462,462,1,'23301230','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(463,463,1,'23301301','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(464,464,1,'23301302','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(465,465,1,'23301303','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(466,466,1,'23301304','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(467,467,1,'23301305','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(468,468,1,'23301306','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(469,469,1,'23301307','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(470,470,1,'23301308','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(471,471,1,'23301309','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(472,472,1,'23301310','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(473,473,1,'23301311','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(474,474,1,'23301312','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(475,475,1,'23301313','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(476,476,1,'23301314','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(477,477,1,'23301315','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(478,478,1,'23301316','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(479,479,1,'23301317','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(480,480,1,'23301318','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(481,481,1,'23301319','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(482,482,1,'23301320','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(483,483,1,'23301321','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(484,484,1,'23301322','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(485,485,1,'23301323','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(486,486,1,'23301324','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(487,487,1,'23301325','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(488,488,1,'23301326','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(489,489,1,'23301327','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(490,490,1,'23301328','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(491,491,1,'23301329','$2b$10$WVQEhDdJr8ZbJgvvIRODsONEb2f7kZcG5bv4hfGVCmiRmlDEPlVem','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(492,492,1,'23301330','$2a$10$uC.ZGDlU6ckmqdrX3jHS5e3E1Mengy2C3xSCK1kNwq2Vnzwgs9R62','seed','2026-12-18 17:33:43','seed','2026-12-18 21:44:33',0,'gitee'),(494,496,1,'T30188','$2a$10$s3gsA.8bqOB4djr4pCwBGuzHXChxciv8/CGnydDsXMY4JbZZ.Pv9K','admin','2026-12-18 18:47:09','admin','2026-12-18 18:47:09',0,'gitee'),(502,505,1,'24301101','$2a$10$BPNW2v41.DICzoQTZcJWmenNltbB3Y7ynHBvBpVbI/jgz73Lv/Fo2','admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee'),(503,506,1,'24301102','$2a$10$DQLAyOJi0urSy0f1Gg8zgu.YbhEzJumbrBvoApDpTEtS9Gtv56Jt2','admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee'),(504,507,1,'24301103','$2a$10$AKl0IoVrxWGSBi4zgoK1ZOqMxZR54YicMmrO5OnjsMOHKs.rBtVV.','admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee'),(505,508,1,'24301104','$2a$10$RL9y7jEkF9fG4thc.tbYD.zv/66pUwrEdjO3rBLNqhG7Qrj0GPM6i','admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee'),(506,509,1,'24301105','$2a$10$JX6kn07rMRYchfiJ5DnOzOBmcasyJGihlHXoPguO1zwaYLdep15A2','admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee'),(507,510,1,'24301106','$2a$10$caLBiZF.O6qDJ4tST14bseQ3ybGAtM1nK6uvEHFToLhUr3.fzzmJO','admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee');
/*!40000 ALTER TABLE `sys_user_auths` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_user_role`
--

DROP TABLE IF EXISTS `sys_user_role`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_user_role` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `user_id` bigint NOT NULL,
  `role_id` bigint NOT NULL,
  `creator` varchar(128) NOT NULL DEFAULT '' COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) NOT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) DEFAULT NULL COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户 code',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_user_id` (`user_id`),
  KEY `idx_role_id` (`role_id`)
) ENGINE=InnoDB AUTO_INCREMENT=484 DEFAULT CHARSET=utf8mb3;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_user_role`
--

LOCK TABLES `sys_user_role` WRITE;
/*!40000 ALTER TABLE `sys_user_role` DISABLE KEYS */;
INSERT INTO `sys_user_role` VALUES (1,1,1,'admin','2022-03-25 20:46:37','admin','2022-03-25 20:46:37',0,'gitee'),(2,2,2,'preview','2022-11-13 13:27:58','preview','2022-11-13 13:27:58',0,'gitee'),(3,4,3,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(4,5,4,'system','2026-12-15 11:10:24','system','2026-12-15 11:10:24',0,'gitee'),(373,401,3,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(374,402,3,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(375,403,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(376,404,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(377,405,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(378,406,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(379,407,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(380,408,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(381,409,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(382,410,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(383,411,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(384,412,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(385,413,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(386,414,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(387,415,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(388,416,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(389,417,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(390,418,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(391,419,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(392,420,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(393,421,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(394,422,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(395,423,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(396,424,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(397,425,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(398,426,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(399,427,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(400,428,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(401,429,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(402,430,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(403,431,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(404,432,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(405,433,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(406,434,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(407,435,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(408,436,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(409,437,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(410,438,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(411,439,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(412,440,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(413,441,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(414,442,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(415,443,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(416,444,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(417,445,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(418,446,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(419,447,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(420,448,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(421,449,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(422,450,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(423,451,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(424,452,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(425,453,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(426,454,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(427,455,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(428,456,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(429,457,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(430,458,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(431,459,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(432,460,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(433,461,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(434,462,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(435,463,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(436,464,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(437,465,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(438,466,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(439,467,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(440,468,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(441,469,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(442,470,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(443,471,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(444,472,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(445,473,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(446,474,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(447,475,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(448,476,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(449,477,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(450,478,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(451,479,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(452,480,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(453,481,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(454,482,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(455,483,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(456,484,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(457,485,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(458,486,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(459,487,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(460,488,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(461,489,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(462,490,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(463,491,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(464,492,4,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee'),(466,496,3,'admin','2026-12-18 18:47:09','admin','2026-12-18 18:47:09',0,'gitee'),(474,505,4,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee'),(475,506,4,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee'),(476,507,4,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee'),(477,508,4,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee'),(478,509,4,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee'),(479,510,4,'admin','2026-12-18 20:18:11','admin','2026-12-18 20:18:11',0,'gitee');
/*!40000 ALTER TABLE `sys_user_role` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sys_user_student`
--

DROP TABLE IF EXISTS `sys_user_student`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sys_user_student` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id` bigint NOT NULL COMMENT '学生姓名',
  `student_id` bigint NOT NULL COMMENT '电话号码',
  `relationship_type` tinyint(1) NOT NULL COMMENT '关系类型',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_user_id` (`user_id`),
  KEY `idx_stu_id` (`student_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COMMENT='用户学生关联表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sys_user_student`
--

LOCK TABLES `sys_user_student` WRITE;
/*!40000 ALTER TABLE `sys_user_student` DISABLE KEYS */;
/*!40000 ALTER TABLE `sys_user_student` ENABLE KEYS */;
UNLOCK TABLES;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-12-20 15:20:59
