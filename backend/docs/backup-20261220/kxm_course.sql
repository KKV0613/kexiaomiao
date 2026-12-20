-- MySQL dump 10.13  Distrib 9.3.0, for Win64 (x86_64)
--
-- Host: localhost    Database: kxm_course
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
-- Table structure for table `course_class`
--

DROP TABLE IF EXISTS `course_class`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `course_class` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `course_id` bigint NOT NULL COMMENT '所属课程 exam_course.id',
  `class_name` varchar(64) NOT NULL COMMENT '班级名称',
  `invite_code` varchar(16) NOT NULL COMMENT '邀请码（学生凭码入班）',
  `status` tinyint NOT NULL DEFAULT '0' COMMENT '0 正常 / 1 已关闭',
  `creator` varchar(128) NOT NULL DEFAULT '',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `operator` varchar(128) DEFAULT NULL,
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `is_deleted` tinyint NOT NULL DEFAULT '0',
  `tenant_code` varchar(16) NOT NULL DEFAULT '',
  `teaching_id` bigint DEFAULT NULL COMMENT '来源授课任务 id',
  `cohort_id` bigint DEFAULT NULL COMMENT '所属行政班 id',
  `cohort_name` varchar(64) DEFAULT NULL COMMENT '行政班名称快照',
  `teacher_id` bigint DEFAULT NULL COMMENT '授课教师 id',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_class_invite_code` (`invite_code`),
  KEY `idx_class_course` (`course_id`),
  KEY `idx_class_teaching` (`teaching_id`)
) ENGINE=InnoDB AUTO_INCREMENT=50 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='课程班级（F8/A2）';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `course_class`
--

LOCK TABLES `course_class` WRITE;
/*!40000 ALTER TABLE `course_class` DISABLE KEYS */;
INSERT INTO `course_class` VALUES (25,2717,'23级计算机软件三班','49NF23TP',0,'teacher','2026-12-18 11:49:32','teacher','2026-12-18 11:49:32',0,'gitee',NULL,NULL,NULL,NULL),(43,2874,'A2-前端验收班级-43000','JT4DGQRS',0,'teacher','2026-12-18 15:39:14','teacher','2026-12-18 15:39:49',1,'gitee',NULL,NULL,NULL,NULL),(44,2898,'23级软件工程1班·数据结构','T57J4VJG',0,'T30101','2026-12-18 18:40:24','T30101','2026-12-18 18:40:24',0,'gitee',69,35,'23级软件工程1班',401),(45,2898,'23级软件工程3班·数据结构','WUCV856L',0,'T30101','2026-12-18 18:40:25','T30101','2026-12-18 18:40:25',0,'gitee',82,37,'23级软件工程3班',401),(46,2717,'23级软件工程3班·数据库','7PPJNR3T',0,'T30101','2026-12-18 20:23:23','T30101','2026-12-18 20:23:23',0,'gitee',81,37,'23级软件工程3班',401),(47,2900,'23级软件工程3班·Web前端开发','KTWYDBK6',0,'T30101','2026-12-18 20:23:28','T30101','2026-12-18 20:23:28',0,'gitee',79,37,'23级软件工程3班',401),(48,2898,'23级软件工程2班·数据结构','PP8KNEGF',0,'T30101','2026-12-18 20:23:28','T30101','2026-12-18 20:23:28',0,'gitee',76,36,'23级软件工程2班',401);
/*!40000 ALTER TABLE `course_class` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `course_class_member`
--

DROP TABLE IF EXISTS `course_class_member`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `course_class_member` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `class_id` bigint NOT NULL,
  `course_id` bigint NOT NULL,
  `user_id` bigint NOT NULL COMMENT '学生 sys_user.id',
  `joined_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_class_member` (`class_id`,`user_id`),
  KEY `idx_member_user` (`user_id`),
  KEY `idx_member_course` (`course_id`)
) ENGINE=InnoDB AUTO_INCREMENT=47 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='班级成员（F8/A2，物理删除）';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `course_class_member`
--

LOCK TABLES `course_class_member` WRITE;
/*!40000 ALTER TABLE `course_class_member` DISABLE KEYS */;
INSERT INTO `course_class_member` VALUES (17,25,2717,5,'2026-12-18 13:04:31'),(30,44,2898,403,'2026-12-18 18:40:24'),(44,46,2717,463,'2026-12-20 15:03:23'),(45,47,2900,463,'2026-12-20 15:03:25'),(46,45,2898,463,'2026-12-20 15:03:27');
/*!40000 ALTER TABLE `course_class_member` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `course_material`
--

DROP TABLE IF EXISTS `course_material`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `course_material` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `course_id` bigint NOT NULL,
  `chapter_id` bigint DEFAULT NULL,
  `doc_id` varchar(64) NOT NULL COMMENT '向量库文档 ID（uuid5 十六进制），替换时重新生成',
  `file_name` varchar(255) NOT NULL,
  `object_key` varchar(512) NOT NULL COMMENT 'MinIO 对象键：course/{courseId}/{docId}.{ext}',
  `ext` varchar(16) NOT NULL,
  `mime` varchar(128) DEFAULT NULL,
  `size_bytes` bigint NOT NULL DEFAULT '0',
  `sha256` char(64) DEFAULT NULL,
  `version` int NOT NULL DEFAULT '1',
  `status` varchar(16) NOT NULL DEFAULT 'QUEUED' COMMENT 'QUEUED/PARSING/INDEXING/SUCCESS/FAILED',
  `uploaded_by` bigint NOT NULL,
  `uploader_name` varchar(128) DEFAULT NULL,
  `creator` varchar(128) NOT NULL,
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `operator` varchar(128) DEFAULT NULL,
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_material_doc` (`doc_id`),
  KEY `idx_material_course` (`course_id`,`is_deleted`,`id`)
) ENGINE=InnoDB AUTO_INCREMENT=153 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='课件元数据（F4）';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `course_material`
--

LOCK TABLES `course_material` WRITE;
/*!40000 ALTER TABLE `course_material` DISABLE KEYS */;
INSERT INTO `course_material` VALUES (27,1,NULL,'12947f5c539b489f9754337e0767d2fb','sort.pdf','course/1/12947f5c539b489f9754337e0767d2fb.pdf','pdf','application/pdf',4765,'195ea545c757bda46efbcb43390e04be1c66577f9cda8df32b9aab5bd2143a62',1,'FAILED',1,'admin','admin','2026-12-17 15:39:58','admin','2026-12-17 15:41:12',1),(35,1,NULL,'9cd4c0ec1ae244968ce23770aaf68ff6','sort.docx','course/1/9cd4c0ec1ae244968ce23770aaf68ff6.docx','docx','application/octet-stream',37423,'01ab445380dc2b02a4623c42cf0379a244e5ac9c1d6f34a67a87939d2e49aefa',1,'SUCCESS',1,'admin','admin','2026-12-17 15:50:00','admin','2026-12-17 15:55:08',1),(117,1,NULL,'641ecdc2131b4a0b9b3f8ded30cac2d4','智慧养殖平台 (2).pptx','course/1/641ecdc2131b4a0b9b3f8ded30cac2d4.pptx','pptx','application/vnd.openxmlformats-officedocument.presentationml.presentation',10406323,'ce6e927f903089116ab072f2f2cf7ec88fe12ea506f6bceee826c0a312d09729',1,'SUCCESS',1,'admin','admin','2026-12-17 19:06:11','admin','2026-12-17 19:06:13',0);
/*!40000 ALTER TABLE `course_material` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `course_reminder_log`
--

DROP TABLE IF EXISTS `course_reminder_log`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `course_reminder_log` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `teaching_id` bigint NOT NULL COMMENT '授课 id（course_teaching.id）',
  `slot_key` varchar(32) NOT NULL COMMENT '时间段标识：星期-节次，如 3-1-2',
  `remind_date` date NOT NULL COMMENT '提醒日期',
  `course_name` varchar(128) DEFAULT NULL COMMENT '课程名（留档）',
  `cohort_name` varchar(128) DEFAULT NULL COMMENT '行政班名（留档）',
  `receiver_count` int NOT NULL DEFAULT '0' COMMENT '实际收到提醒的人数',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发送时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_reminder_once` (`teaching_id`,`slot_key`,`remind_date`)
) ENGINE=InnoDB AUTO_INCREMENT=55 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='课前提醒发送记录（去重）';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `course_reminder_log`
--

LOCK TABLES `course_reminder_log` WRITE;
/*!40000 ALTER TABLE `course_reminder_log` DISABLE KEYS */;
INSERT INTO `course_reminder_log` VALUES (1,69,'5-5-6','2026-12-18','数据结构','23级软件工程1班',31,'2026-12-18 20:48:49'),(2,70,'5-1-2','2026-12-18','数据库','23级软件工程1班',31,'2026-12-18 20:48:50'),(3,72,'5-3-4','2026-12-18','Java程序设计','23级软件工程1班',31,'2026-12-18 20:48:50'),(4,73,'5-5-6','2026-12-18','操作系统','23级软件工程2班',31,'2026-12-18 20:48:50'),(5,76,'5-1-2','2026-12-18','数据结构','23级软件工程2班',31,'2026-12-18 20:48:50'),(6,77,'5-3-4','2026-12-18','计算机网络','23级软件工程2班',31,'2026-12-18 20:48:50'),(7,80,'5-3-4','2026-12-18','Java程序设计','23级软件工程3班',31,'2026-12-18 20:48:50'),(8,81,'5-1-2','2026-12-18','数据库','23级软件工程3班',31,'2026-12-18 20:48:51'),(9,82,'5-5-6','2026-12-18','数据结构','23级软件工程3班',31,'2026-12-18 20:48:51');
/*!40000 ALTER TABLE `course_reminder_log` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `course_teaching`
--

DROP TABLE IF EXISTS `course_teaching`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `course_teaching` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `course_id` bigint NOT NULL COMMENT '课程 id',
  `course_name` varchar(128) NOT NULL DEFAULT '' COMMENT '课程名快照',
  `teacher_id` bigint NOT NULL COMMENT '任课教师 user_id',
  `teacher_name` varchar(64) NOT NULL DEFAULT '' COMMENT '教师姓名快照',
  `cohort_id` bigint NOT NULL COMMENT '行政班 id',
  `cohort_name` varchar(64) NOT NULL DEFAULT '' COMMENT '行政班名快照',
  `term` varchar(32) NOT NULL COMMENT '学期，如 2026-2027-1',
  `schedule_desc` varchar(128) DEFAULT NULL COMMENT '上课时间地点',
  `status` tinyint NOT NULL DEFAULT '0' COMMENT '0 待开课 1 已开教学班',
  `class_id` bigint DEFAULT NULL COMMENT '开出的教学班 id（course_class.id）',
  `creator` varchar(128) NOT NULL DEFAULT '',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `operator` varchar(128) NOT NULL DEFAULT '',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `is_deleted` tinyint NOT NULL DEFAULT '0',
  `tenant_code` varchar(16) NOT NULL DEFAULT 'gitee',
  `slots_json` mediumtext COMMENT '多时间段JSON（周次/星期/节次/教室）',
  PRIMARY KEY (`id`),
  KEY `idx_teaching_course` (`course_id`),
  KEY `idx_teaching_teacher` (`teacher_id`),
  KEY `idx_teaching_cohort` (`cohort_id`),
  KEY `idx_teaching_term` (`term`)
) ENGINE=InnoDB AUTO_INCREMENT=99 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='排课 / 授课任务';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `course_teaching`
--

LOCK TABLES `course_teaching` WRITE;
/*!40000 ALTER TABLE `course_teaching` DISABLE KEYS */;
INSERT INTO `course_teaching` VALUES (69,2898,'数据结构',401,'李四',35,'23级软件工程1班','2026-2027-1','周一 5-6节（1-16周·教A303）、周三 1-2节（1-16周·教A303）、周三 7-8节（1-16周·教A305）、周四 3-4节（1-16周·教A303）、周五 5-6节（1-16周·教A303）',1,44,'seed','2026-12-18 17:33:43','T30101','2026-12-18 18:47:11',0,'gitee','[{\"weekday\":1,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教A303\"},{\"weekday\":3,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教A303\"},{\"weekday\":4,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教A303\"},{\"weekday\":5,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教A303\"},{\"weekday\":3,\"sections\":\"7-8\",\"weeks\":\"1-16\",\"room\":\"教A305\"}]'),(70,2717,'数据库',4,'张三',35,'23级软件工程1班','2026-2027-1','周一 1-2节、周二 3-4节、周三 5-6节、周五 1-2节 · 1-16周 · 教A301',0,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee','[{\"weekday\":1,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教A301\"},{\"weekday\":2,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教A301\"},{\"weekday\":3,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教A301\"},{\"weekday\":5,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教A301\"}]'),(71,2899,'计算机网络',4,'张三',35,'23级软件工程1班','2026-2027-1','周二 1-2节、周三 3-4节、周四 5-6节 · 1-16周 · 教B201',0,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee','[{\"weekday\":2,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教B201\"},{\"weekday\":3,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教B201\"},{\"weekday\":4,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教B201\"}]'),(72,2897,'Java程序设计',402,'王五',35,'23级软件工程1班','2026-2027-1','周一 3-4节、周二 5-6节、周四 1-2节、周五 3-4节 · 1-16周 · 教A302',0,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee','[{\"weekday\":1,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教A302\"},{\"weekday\":2,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教A302\"},{\"weekday\":4,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教A302\"},{\"weekday\":5,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教A302\"}]'),(73,2901,'操作系统',402,'王五',36,'23级软件工程2班','2026-2027-1','周二 3-4节、周四 1-2节、周五 5-6节 · 1-16周 · 教B202',0,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee','[{\"weekday\":2,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教B202\"},{\"weekday\":4,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教B202\"},{\"weekday\":5,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教B202\"}]'),(74,2897,'Java程序设计',402,'王五',36,'23级软件工程2班','2026-2027-1','周一 3-4节、周三 1-2节、周四 5-6节 · 1-16周 · 教A302',0,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee','[{\"weekday\":1,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教A302\"},{\"weekday\":3,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教A302\"},{\"weekday\":4,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教A302\"}]'),(75,2717,'数据库',4,'张三',36,'23级软件工程2班','2026-2027-1','周一 1-2节、周二 5-6节、周四 3-4节 · 1-16周 · 教A301',0,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee','[{\"weekday\":1,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教A301\"},{\"weekday\":2,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教A301\"},{\"weekday\":4,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教A301\"}]'),(76,2898,'数据结构',401,'李四',36,'23级软件工程2班','2026-2027-1','周一 5-6节、周三 3-4节、周五 1-2节 · 1-16周 · 教A303',1,48,'seed','2026-12-18 17:33:43','T30101','2026-12-18 20:23:28',0,'gitee','[{\"weekday\":1,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教A303\"},{\"weekday\":3,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教A303\"},{\"weekday\":5,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教A303\"}]'),(77,2899,'计算机网络',4,'张三',36,'23级软件工程2班','2026-2027-1','周二 1-2节、周三 5-6节、周五 3-4节 · 1-16周 · 教B201',0,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee','[{\"weekday\":2,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教B201\"},{\"weekday\":3,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教B201\"},{\"weekday\":5,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教B201\"}]'),(78,2901,'操作系统',402,'王五',37,'23级软件工程3班','2026-2027-1','周二 5-6节、周四 5-6节 · 1-16周 · 教B202',0,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee','[{\"weekday\":2,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教B202\"},{\"weekday\":4,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教B202\"}]'),(79,2900,'Web前端开发',401,'李四',37,'23级软件工程3班','2026-2027-1','周二 1-2节、周四 1-2节 · 1-16周 · 实验楼C101',1,47,'seed','2026-12-18 17:33:43','T30101','2026-12-18 20:23:28',0,'gitee','[{\"weekday\":2,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"实验楼C101\"},{\"weekday\":4,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"实验楼C101\"}]'),(80,2897,'Java程序设计',4,'张三',37,'23级软件工程3班','2026-2027-1','周一 3-4节、周三 3-4节、周五 3-4节 · 1-16周 · 教A302',0,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee','[{\"weekday\":1,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教A302\"},{\"weekday\":3,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教A302\"},{\"weekday\":5,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教A302\"}]'),(81,2717,'数据库',401,'李四',37,'23级软件工程3班','2026-2027-1','周一 1-2节、周三 1-2节、周五 1-2节 · 1-16周 · 教A301',1,46,'seed','2026-12-18 17:33:43','T30101','2026-12-18 20:23:23',0,'gitee','[{\"weekday\":1,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教A301\"},{\"weekday\":3,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教A301\"},{\"weekday\":5,\"sections\":\"1-2\",\"weeks\":\"1-16\",\"room\":\"教A301\"}]'),(82,2898,'数据结构',401,'李四',37,'23级软件工程3班','2026-2027-1','周一 5-6节、周三 5-6节、周五 5-6节 · 1-16周 · 教A303',1,45,'seed','2026-12-18 17:33:43','T30101','2026-12-18 18:40:25',0,'gitee','[{\"weekday\":1,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教A303\"},{\"weekday\":3,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教A303\"},{\"weekday\":5,\"sections\":\"5-6\",\"weeks\":\"1-16\",\"room\":\"教A303\"}]'),(83,2899,'计算机网络',4,'张三',37,'23级软件工程3班','2026-2027-1','周二 3-4节、周四 3-4节 · 1-16周 · 教B201',0,NULL,'seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee','[{\"weekday\":2,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教B201\"},{\"weekday\":4,\"sections\":\"3-4\",\"weeks\":\"1-16\",\"room\":\"教B201\"}]'),(98,2901,'操作系统',401,'李四',35,'23级软件工程1班','2026-2027-1','周三 3-4 节 · 教A305',0,NULL,'admin','2026-12-20 14:51:08','admin','2026-12-20 14:52:39',1,'gitee',NULL);
/*!40000 ALTER TABLE `course_teaching` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `course_term_config`
--

DROP TABLE IF EXISTS `course_term_config`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `course_term_config` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `term` varchar(32) NOT NULL COMMENT '学期，如 2026-2027-1',
  `start_date` date NOT NULL COMMENT '学期第 1 周起始日（第 1 周内任意一天，按该周周一算第 1 周）',
  `remark` varchar(255) DEFAULT NULL COMMENT '备注，如「2026 秋季学期」',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_term` (`term`)
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='学期起始日配置（用于第几周推算 / 单双周 / 课前提醒）';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `course_term_config`
--

LOCK TABLES `course_term_config` WRITE;
/*!40000 ALTER TABLE `course_term_config` DISABLE KEYS */;
INSERT INTO `course_term_config` VALUES (1,'2026-2027-1','2026-09-01','2026 秋季学期（默认 9 月 1 日开学）','2026-12-18 21:27:09','2026-12-18 21:38:14'),(2,'2026-2027-2','2027-02-23','2027 春季学期（默认次年 2 月 23 日开学）','2026-12-18 21:27:09','2026-12-18 21:27:09');
/*!40000 ALTER TABLE `course_term_config` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `exam_course`
--

DROP TABLE IF EXISTS `exam_course`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `exam_course` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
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
  `image_id` bigint DEFAULT NULL COMMENT '图片 ID',
  `cate_name` varchar(255) DEFAULT NULL COMMENT '类别名称',
  `tags` varchar(255) DEFAULT NULL COMMENT '标签',
  `charge_type` tinyint(1) DEFAULT NULL COMMENT '收费类型：0：免费，1：收费',
  `charge_price` double(10,2) DEFAULT NULL COMMENT '收费价格',
  `level` tinyint(1) DEFAULT '3' COMMENT '难度等级，1~5，默认 3',
  `simple_desc` varchar(255) DEFAULT NULL COMMENT '简短的描述',
  `sort` int NOT NULL DEFAULT '100' COMMENT '排序号',
  `course_status` tinyint(1) NOT NULL DEFAULT '0' COMMENT '课程状态：0：上架，1：下架',
  `attach_id` bigint DEFAULT NULL COMMENT '课件 ID',
  `access_type` tinyint(1) NOT NULL COMMENT '权限控制，0：全部用户，1：指定用户，2：指定部门',
  `image_url` varchar(255) DEFAULT NULL COMMENT '图片 URL',
  `owner_id` bigint DEFAULT NULL COMMENT '课程归属教师用户ID，NULL 时回退 creator',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=2907 DEFAULT CHARSET=utf8mb3 COMMENT='课程信息';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `exam_course`
--

LOCK TABLES `exam_course` WRITE;
/*!40000 ALTER TABLE `exam_course` DISABLE KEYS */;
INSERT INTO `exam_course` VALUES (1,'示例课程',NULL,NULL,NULL,'示例课程','admin','2022-11-26 11:00:04','admin','2026-12-17 20:35:26',0,'gitee',4,NULL,NULL,0,0.00,3,'示例课程',100,0,NULL,0,NULL,NULL),(2717,'数据库','计算机学院','软件工程','张三、李四','1111','teacher','2026-12-18 11:44:09','teacher','2026-12-18 17:33:43',0,'gitee',NULL,'计算机','MySQL',0,NULL,3,'1111',100,0,NULL,0,NULL,4),(2863,'A1-前端验收课程-23056','计算机学院','软件工程',NULL,'A1 前端验收用课程，验证建课 → 章节 → 上架全流程','teacher','2026-12-18 14:57:17','teacher','2026-12-18 14:57:49',1,'gitee',NULL,NULL,'Java,Spring',0,NULL,3,NULL,100,1,NULL,0,NULL,4),(2871,'A1-前端验收课程-48323','计算机学院','软件工程',NULL,'A1 前端验收用课程，验证建课 → 章节 → 上架全流程','teacher','2026-12-18 15:37:42','teacher','2026-12-18 15:38:14',1,'gitee',NULL,NULL,'Java,Spring',0,NULL,3,NULL,100,1,NULL,0,NULL,4),(2874,'A2-前端验收课程-43000',NULL,NULL,NULL,'A2 前端验收','teacher','2026-12-18 15:39:05','teacher','2026-12-18 15:39:49',1,'gitee',NULL,'计算机',NULL,0,NULL,2,NULL,100,0,NULL,0,NULL,4),(2897,'Java程序设计','计算机学院','软件工程','王五、张三','Java 语法、面向对象、集合与 IO、JDBC 基础。','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',NULL,'计算机',NULL,0,NULL,2,NULL,100,0,NULL,0,NULL,402),(2898,'数据结构','计算机学院','软件工程','李四','线性表、栈与队列、树、图、排序与查找。','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',NULL,'计算机',NULL,0,NULL,2,NULL,100,0,NULL,0,NULL,401),(2899,'计算机网络','计算机学院','软件工程','张三','OSI 与 TCP/IP 体系、传输层、网络层与应用层。','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',NULL,'计算机',NULL,0,NULL,2,NULL,100,0,NULL,0,NULL,4),(2900,'Web前端开发','计算机学院','软件工程','李四','HTML/CSS/JavaScript 与 Vue 基础。','seed','2026-12-18 17:33:43','T30101','2026-12-18 20:04:15',0,'gitee',NULL,'计算机','',0,NULL,2,'',100,0,NULL,0,NULL,401),(2901,'操作系统','计算机学院','软件工程','王五','进程与线程、内存管理、文件系统与死锁。','seed','2026-12-18 17:33:43','seed','2026-12-18 17:33:43',0,'gitee',NULL,'计算机',NULL,0,NULL,2,NULL,100,0,NULL,0,NULL,402);
/*!40000 ALTER TABLE `exam_course` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `exam_course_chapter`
--

DROP TABLE IF EXISTS `exam_course_chapter`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `exam_course_chapter` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `title` varchar(128) NOT NULL DEFAULT '' COMMENT '标题',
  `sort` int DEFAULT NULL COMMENT '序号',
  `course_id` bigint DEFAULT NULL COMMENT '课程 ID',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `chapter_desc` varchar(255) DEFAULT NULL COMMENT '描述',
  `level` tinyint NOT NULL DEFAULT '2' COMMENT '章节难度标签 1基础 2进阶 3挑战',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=40 DEFAULT CHARSET=utf8mb3 COMMENT='课程章表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `exam_course_chapter`
--

LOCK TABLES `exam_course_chapter` WRITE;
/*!40000 ALTER TABLE `exam_course_chapter` DISABLE KEYS */;
INSERT INTO `exam_course_chapter` VALUES (1,'单元一 四季美景',1,1,'admin','2022-11-26 11:00:23','admin','2022-11-26 11:02:24',0,'gitee','单元一 四季美景',2),(2,'单元二 至情至爱',2,1,'admin','2022-11-26 11:02:14','admin','2022-11-26 11:02:14',0,'gitee','单元二 至情至爱',2),(3,'单元三 学习生活',3,1,'admin','2022-11-26 11:02:37','admin','2022-11-26 11:02:37',0,'gitee','单元三 学习生活',2),(4,'单元四 人生之舟',4,1,'admin','2022-11-26 11:02:52','admin','2022-11-26 11:02:52',0,'gitee','单元四 人生之舟',2),(5,'单元五 动物与人',5,1,'admin','2022-11-26 11:03:03','admin','2022-11-26 11:03:03',0,'gitee','单元五 动物与人',2),(6,'单元六 想象之翼',6,1,'admin','2022-11-26 11:03:17','admin','2022-11-26 11:03:17',0,'gitee','单元六 想象之翼',2),(33,'111',1,2717,'teacher','2026-12-18 11:44:22','teacher','2026-12-18 11:44:22',0,'gitee','11',1),(36,'第一章 前端验收章节',1,2863,'teacher','2026-12-18 14:57:21','teacher','2026-12-18 14:57:21',0,'gitee','掌握基本概念与术语',2),(37,'第二章 前端验收章节',2,2863,'teacher','2026-12-18 14:57:23','teacher','2026-12-18 14:57:23',0,'gitee','',2),(38,'第一章 前端验收章节',1,2871,'teacher','2026-12-18 15:37:45','teacher','2026-12-18 15:37:45',0,'gitee','掌握基本概念与术语',2),(39,'第二章 前端验收章节',2,2871,'teacher','2026-12-18 15:37:48','teacher','2026-12-18 15:37:48',0,'gitee','',2);
/*!40000 ALTER TABLE `exam_course_chapter` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `exam_course_evaluate`
--

DROP TABLE IF EXISTS `exam_course_evaluate`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `exam_course_evaluate` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `evaluate_content` varchar(512) NOT NULL DEFAULT '' COMMENT '评价内容',
  `user_id` bigint NOT NULL COMMENT '用户 ID',
  `evaluate_level` int(1) unsigned zerofill DEFAULT '0',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `course_id` bigint NOT NULL COMMENT '课程 ID',
  `operator_name` varchar(16) DEFAULT NULL COMMENT '评论人名称',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_course_id` (`course_id`) COMMENT '课程 ID'
) ENGINE=InnoDB AUTO_INCREMENT=7 DEFAULT CHARSET=utf8mb3 COMMENT='课程评价表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `exam_course_evaluate`
--

LOCK TABLES `exam_course_evaluate` WRITE;
/*!40000 ALTER TABLE `exam_course_evaluate` DISABLE KEYS */;
/*!40000 ALTER TABLE `exam_course_evaluate` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `exam_course_knowledge_point`
--

DROP TABLE IF EXISTS `exam_course_knowledge_point`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `exam_course_knowledge_point` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `title` varchar(128) NOT NULL DEFAULT '' COMMENT '知识点标题',
  `sort` int NOT NULL COMMENT '序号',
  `section_id` bigint NOT NULL COMMENT '节 ID',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `content` text COMMENT '知识点内容',
  `learn_hour` int DEFAULT NULL COMMENT '学习时长',
  `video_id` bigint DEFAULT NULL COMMENT '视频 ID',
  `video_name` varchar(255) DEFAULT NULL COMMENT '视频名称',
  `content_type` tinyint(1) NOT NULL DEFAULT '0' COMMENT '节内容类型，0：视频，1：图文',
  `video_url` varchar(255) DEFAULT NULL COMMENT '视频 URL',
  `speech_id` bigint DEFAULT NULL COMMENT '音频 ID',
  `speech_url` varchar(255) DEFAULT NULL COMMENT '音频 URL',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=19 DEFAULT CHARSET=utf8mb3 COMMENT='章节知识点';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `exam_course_knowledge_point`
--

LOCK TABLES `exam_course_knowledge_point` WRITE;
/*!40000 ALTER TABLE `exam_course_knowledge_point` DISABLE KEYS */;
/*!40000 ALTER TABLE `exam_course_knowledge_point` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `exam_course_member`
--

DROP TABLE IF EXISTS `exam_course_member`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `exam_course_member` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `course_id` bigint DEFAULT NULL COMMENT '课程 ID',
  `creator` varchar(128) NOT NULL COMMENT '创建人',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `operator` varchar(128) DEFAULT NULL COMMENT '修改人',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `is_deleted` tinyint(1) NOT NULL DEFAULT '0' COMMENT '删除标记 0:正常;1:删除',
  `tenant_code` varchar(16) NOT NULL COMMENT '租户编号',
  `user_id` bigint NOT NULL COMMENT '用户 ID',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `idx_course_id` (`course_id`),
  KEY `idx_user_id` (`user_id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=100 DEFAULT CHARSET=utf8mb3 COMMENT='课程学员表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `exam_course_member`
--

LOCK TABLES `exam_course_member` WRITE;
/*!40000 ALTER TABLE `exam_course_member` DISABLE KEYS */;
INSERT INTO `exam_course_member` VALUES (73,2717,'student','2026-12-18 13:04:31','student','2026-12-18 13:04:31',0,'gitee',5),(87,2874,'student','2026-12-18 15:39:22','student','2026-12-18 15:39:22',0,'gitee',5),(88,2898,'23301101','2026-12-18 18:40:24','23301101','2026-12-18 18:40:24',0,'gitee',403),(89,2898,'23301102','2026-12-18 19:29:02','23301102','2026-12-18 19:29:02',0,'gitee',404),(96,2906,'student','2026-12-20 13:56:55','student','2026-12-20 13:56:55',0,'gitee',5),(97,2717,'23301301','2026-12-20 15:03:23','23301301','2026-12-20 15:03:23',0,'gitee',463),(98,2900,'23301301','2026-12-20 15:03:25','23301301','2026-12-20 15:03:25',0,'gitee',463),(99,2898,'23301301','2026-12-20 15:03:27','23301301','2026-12-20 15:03:27',0,'gitee',463);
/*!40000 ALTER TABLE `exam_course_member` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `exam_course_section`
--

DROP TABLE IF EXISTS `exam_course_section`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `exam_course_section` (
  `id` bigint NOT NULL AUTO_INCREMENT COMMENT '主键',
  `title` varchar(128) NOT NULL DEFAULT '' COMMENT '标题',
  `sort` int DEFAULT NULL COMMENT '序号',
  `chapter_id` bigint DEFAULT NULL COMMENT '章 ID',
  `learn_hour` int DEFAULT NULL COMMENT '时长',
  `video_id` bigint DEFAULT NULL COMMENT '视频 ID',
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
  `speech_id` bigint DEFAULT NULL COMMENT '音频 ID',
  `speech_url` varchar(255) DEFAULT NULL COMMENT '音频 URL',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE=InnoDB AUTO_INCREMENT=17 DEFAULT CHARSET=utf8mb3 COMMENT='课程节表';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `exam_course_section`
--

LOCK TABLES `exam_course_section` WRITE;
/*!40000 ALTER TABLE `exam_course_section` DISABLE KEYS */;
INSERT INTO `exam_course_section` VALUES (2,'1．春/朱自清',1,1,1,NULL,'admin','2022-11-26 11:03:37','admin','2022-11-26 11:04:28',0,'gitee','1．春/朱自清',NULL,0,'',NULL,NULL,NULL),(3,'2．济南的冬天/老舍',2,1,1,NULL,'admin','2022-11-26 11:03:50','admin','2022-11-26 11:04:37',0,'gitee','2．济南的冬天/老舍',NULL,1,'',NULL,NULL,NULL),(4,'3．雨的四季/刘湛秋',3,1,1,NULL,'admin','2022-11-26 11:04:17','admin','2022-11-26 11:04:17',0,'gitee','3．雨的四季/刘湛秋',NULL,0,'',NULL,NULL,NULL),(5,'4．古代诗歌 观沧海/曹操',4,1,1,NULL,'admin','2022-11-26 11:06:01','admin','2022-11-26 11:06:01',0,'gitee','4．古代诗歌 观沧海/曹操',NULL,0,'',NULL,NULL,NULL),(6,'5．秋天的怀念/史铁生',1,2,1,NULL,'admin','2022-11-26 11:06:29','admin','2022-11-26 11:06:29',0,'gitee','5．秋天的怀念/史铁生',NULL,0,'',NULL,NULL,NULL),(7,'6．散步/莫怀戚',2,2,1,NULL,'admin','2022-11-26 11:06:41','admin','2022-11-26 11:06:41',0,'gitee','6．散步/莫怀戚',NULL,0,'',NULL,NULL,NULL),(8,'7．散文诗两首金色花/泰戈尔',100,2,1,NULL,'admin','2022-11-26 11:06:54','admin','2022-11-26 11:06:54',0,'gitee','7．散文诗两首金色花/泰戈尔',NULL,0,'',NULL,NULL,NULL),(9,'8.《世说新语》两则咏雪',100,2,1,NULL,'admin','2022-11-26 11:07:05','admin','2022-11-26 11:07:05',0,'gitee','8.《世说新语》两则咏雪',NULL,0,'',NULL,NULL,NULL),(10,'9．从百草园到三味书屋/鲁迅',1,3,1,NULL,'admin','2022-11-26 11:07:24','admin','2022-11-26 11:07:24',0,'gitee','9．从百草园到三味书屋/鲁迅',NULL,0,'',NULL,NULL,NULL),(11,'10．再塑生命的人/海伦•凯勒',2,3,1,NULL,'admin','2022-11-26 11:07:40','admin','2022-11-26 11:07:40',0,'gitee','10．再塑生命的人/海伦•凯勒',NULL,0,'',NULL,NULL,NULL),(12,'11．窃读记/林海音',3,3,1,NULL,'admin','2022-11-26 11:07:58','admin','2022-11-26 11:07:58',0,'gitee','11．窃读记/林海音',NULL,0,'',NULL,NULL,NULL),(13,'12．《论语》十二章',4,3,1,NULL,'admin','2022-11-26 11:08:12','admin','2022-11-26 11:08:12',0,'gitee','12．《论语》十二章',NULL,0,'',NULL,NULL,NULL),(14,'13．纪念白求恩/毛泽东',1,4,1,NULL,'admin','2022-11-26 11:08:42','admin','2022-11-26 11:08:42',0,'gitee','13．纪念白求恩/毛泽东',NULL,0,'',NULL,NULL,NULL),(15,'17．猫/郑振铎',1,5,1,NULL,'admin','2022-11-26 11:09:05','admin','2022-11-26 11:09:05',0,'gitee','17．猫/郑振铎',NULL,0,'',NULL,NULL,NULL),(16,'21．皇帝的新装/安徒生',1,6,1,NULL,'admin','2022-11-26 11:09:21','admin','2022-11-26 11:09:21',0,'gitee','21．皇帝的新装/安徒生',NULL,0,'',NULL,NULL,NULL);
/*!40000 ALTER TABLE `exam_course_section` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `kb_chunk`
--

DROP TABLE IF EXISTS `kb_chunk`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `kb_chunk` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `doc_id` varchar(64) NOT NULL,
  `material_id` bigint NOT NULL,
  `course_id` bigint NOT NULL,
  `chunk_index` int NOT NULL,
  `content` mediumtext NOT NULL,
  `token_count` int NOT NULL DEFAULT '0',
  `qdrant_point_id` varchar(64) DEFAULT NULL,
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_chunk_doc` (`doc_id`,`chunk_index`),
  KEY `idx_chunk_material` (`material_id`)
) ENGINE=InnoDB AUTO_INCREMENT=377 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='课件切片明细（F4）';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `kb_chunk`
--

LOCK TABLES `kb_chunk` WRITE;
/*!40000 ALTER TABLE `kb_chunk` DISABLE KEYS */;
INSERT INTO `kb_chunk` VALUES (275,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,0,'DESIGNKIT\nDESIGNKIT\n需求规格说明书\n汇报人: 代码猎人小组\n2026-04-14\n智慧养殖平台\nDESIGNKIT\nCONTENTS\n项目背景与目标\n01\n用户角色与场景\n02\n业务流程\n03\n功能性需求\n04\n非功能性需求\n05\n数据需求\n06\n接口需求\n07\n环境部署\n08\n验收标准\n09\n01\n项目背景与目标\nDESIGNKIT\nDESIGNKIT\nDESIGNKIT\n项目建设背景\n通过物联网、大数据、AI预警等技术，将传统经验养殖升级为数据驱动的智慧养殖模式，是解决行业痛点的必然选择。\n建设必要性\n作为拥有跨省养殖基地的集团企业，面临养殖环境不可控、人工成本高、数据孤岛等核心痛点，急需智能化解决方案。\n甲方现状',323,'da424326-4d72-572f-8113-c8d594084470','2026-12-17 19:18:42'),(276,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,1,'建设必要性\n作为拥有跨省养殖基地的集团企业，面临养殖环境不可控、人工成本高、数据孤岛等核心痛点，急需智能化解决方案。\n甲方现状\n中国水产养殖业面临“三高一低“挑战，2023年因病害、缺氧等造成的直接经济损失超过200亿元，南美白对虾养殖死亡率高达15%-20%。传统养殖模式亟需技术升级。\n行业痛点\nDESIGNKIT\n项目成功标准\n实现养殖环境数据实时监测准确率≥99.9%，预警响应时间≤30秒，关键业务流程数字化覆盖率100%，系统可用性≥99.5%。\n核心指标\n降低养殖死亡率至5%以下，减少人工巡检成本40%，提高饲料转化率15%，实现全流程可追溯管理。\n业务价值\nDESIGNKIT\n项目范围界定\n本期包含\n本期排除\n8个核心模块\n标准接口开发\n云端部署\n基础运维\n硬件采购\n深度定制\n本地化部署\n驻场服务\n项目范围对比',366,'690fbef2-0f95-5b24-b6a3-f334d06bc7b2','2026-12-17 19:18:42'),(277,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,2,'DESIGNKIT\n项目范围界定\n本期包含\n本期排除\n8个核心模块\n标准接口开发\n云端部署\n基础运维\n硬件采购\n深度定制\n本地化部署\n驻场服务\n项目范围对比\n养殖场物理设备改造、第三方系统深度集成、非标定制化报表开发等超版本约定的内容。\n不包含范围\n基于8个原型页面的全部功能开发，包含环境监测、预警系统、生产管理、审批流程等核心模块，以及配套的硬件接口和数据服务。\n包含范围\n系统对接边缘网关和短信服务商，但不包含网关硬件采购和通信资费支付。\n边界说明\nDESIGNKIT\n项目约束与假设\n假设养殖场网络覆盖稳定，网关设备每日至少同步一次数据，用户具备基础智能设备操作能力。若假设条件变更需重新评估项目计划。\n关键假设\n必须采用微服务架构，支持国产化信创环境，数据库兼容MySQL8.0+，前端适配Chrome最新3个版本。\n技术约束\n02\n用户角色与场景\nDESIGNKIT\nDESIGNKIT',399,'95ea67ae-3c46-5d4b-9d55-a731f4a58adb','2026-12-17 19:18:42'),(278,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,3,'技术约束\n02\n用户角色与场景\nDESIGNKIT\nDESIGNKIT\nDESIGNKIT\n用户角色定义\n负责日常养殖操作，需实时查看环境数据、接收预警通知、记录生产日志，系统使用频率最高但技术能力相对较弱。\n养殖户\n管理多个养殖池，需审批物资申请、查看生产报表、分析预警趋势，具有数据导出和批量操作权限。\n基地经理\n负责用户管理、权限配置、系统参数设置和日志审计，不参与具体业务操作但拥有最高系统权限。\n系统管理员\nDESIGNKIT\n用户场景描述\n当溶解氧低于3.0mg/L时，系统自动向养殖户推送短信和APP弹窗预警，要求30分钟内确认处理，否则升级通知基地经理。\n紧急预警处理\n养殖户提交饲料申请后，基地经理在审批页面可查看库存余量、历史用量和成本分析，需在4小时内完成审批并同步至ERP系统。\n物资审批流程\nDESIGNKIT\n权限矩阵\n用户权限矩阵\n专业操作\n常规操作\n基础数据',395,'2222b9ec-4559-5ad4-9d99-bdd3e5405355','2026-12-17 19:18:42'),(279,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,4,'物资审批流程\nDESIGNKIT\n权限矩阵\n用户权限矩阵\n专业操作\n常规操作\n基础数据\n核心业务数据\n管理中枢\n审批/报表\n专家模式\n系统参数配置\n基础操作\n数据查看\n专业工具\n预警处理\n养殖户可操作监测数据查看和生产记录填报，基地经理增加审批和报表功能，系统管理员独占用户管理和系统配置模块。\n功能权限\n按基地隔离数据访问，养殖户仅见所属养殖池数据，基地经理可查看管辖范围内所有数据，系统管理员拥有全量数据访问权限。\n数据权限\n03\n业务流程\nDESIGNKIT\nDESIGNKIT\nDESIGNKIT\n核心业务流程图\n边缘网关每5分钟采集环境数据，经MQTT协议上传至云端，系统自动校验并存储至时序数据库，异常数据触发预警规则引擎。\n数据采集流\n01\n从投苗建档→日常喂养→病害防治→收获出池的全生命周期管理，每个环节需扫码确认并上传影像资料，形成完整电子档案。\n生产管理流\n02',392,'31222561-3804-55f0-b6bb-3993ef0c613f','2026-12-17 19:18:42'),(280,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,5,'数据采集流\n01\n从投苗建档→日常喂养→病害防治→收获出池的全生命周期管理，每个环节需扫码确认并上传影像资料，形成完整电子档案。\n生产管理流\n02\n物资申请需经过“养殖户提交→基地经理审批→财务复核→供应商配送“四步标准化流程，每个节点超时未处理自动催办。\n审批工作流\n03\nDESIGNKIT\n异常处理流程图\n对于溶解氧持续低于阈值的紧急情况，系统依次执行“自动增氧→短信通知→人工干预→记录闭环“的四步应急流程。\n业务异常流\n当网关离线超过1小时，系统自动切换至备用通信通道，同时触发三级告警，运维人员需在2小时内现场排查并上传处理报告。\n设备异常流\nDESIGNKIT\n用户操作流程\n养殖户收到预警后，需按“查看详情→选择处理方案→上传现场照片→提交报告“的标准流程完成处置。\n预警处理\n采用“账号密码+短信验证码“双因素认证，连续3次失败锁定账户，管理员需在OA系统提交解锁申请。\n登录流程',399,'8d954610-69ff-51ed-a267-c9fab0be4b62','2026-12-17 19:18:42'),(281,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,6,'预警处理\n采用“账号密码+短信验证码“双因素认证，连续3次失败锁定账户，管理员需在OA系统提交解锁申请。\n登录流程\n每日喂养操作需扫描饲料袋二维码，系统自动记录投喂量、时间、操作人，并与库存数据实时联动扣减。\n生产记录\n基地经理可自定义时间范围导出Excel报表，系统自动添加水印并记录操作日志，敏感数据需二次授权。\n数据导出\n04\n功能性需求\nDESIGNKIT\nDESIGNKIT\nDESIGNKIT\n登录与认证\n采用账号密码+短信验证码双重验证，连续3次失败触发账户锁定机制，需管理员后台解锁。\n双因素认证\n01\n根据用户角色动态加载菜单权限，养殖户/基地经理/系统管理员看到不同功能界面，数据访问范围严格隔离。\n权限隔离\n02\n登录态保持30分钟无操作自动退出，支持多设备登录检测，异常登录实时告警。\n会话管理\n03\n控制台首页',368,'a563ffb1-6f2a-5fb6-ad01-dd75702c032b','2026-12-17 19:18:42'),(282,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,7,'权限隔离\n02\n登录态保持30分钟无操作自动退出，支持多设备登录检测，异常登录实时告警。\n会话管理\n03\n控制台首页\n展示关键指标实时看板，包括溶解氧、PH值等环境参数，以及养殖池状态、待办任务等业务指标。\n数据总览\n根据用户角色推送个性化提醒，如养殖户接收预警处理提醒，基地经理获取审批待办事项。\n智能提醒\nDESIGNKIT\n环境数据监测\n以5分钟为周期刷新环境数据，支持折线图/热力图多维度展示，异常数据自动标红警示。\n实时监控\n提供按小时/日/周的时间维度查询，支持多参数对比分析，数据可导出为CSV格式。\n历史查询\n允许基地经理自定义各参数预警阈值，修改记录留痕审计，关键参数变更需上级审批。\n阈值设置\nDESIGNKIT\n养殖生产业务\n从投苗到出池全生命周期跟踪，记录饲料投喂、用药、检测等关键节点，形成完整电子档案。\n批次管理',370,'84ea65b5-75f4-528f-be5c-c7913581849c','2026-12-17 19:18:42'),(283,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,8,'阈值设置\nDESIGNKIT\n养殖生产业务\n从投苗到出池全生命周期跟踪，记录饲料投喂、用药、检测等关键节点，形成完整电子档案。\n批次管理\n基地经理可创建标准化生产任务，自动推送到指定养殖户APP端，任务完成需拍照确认。\n任务派发\nDESIGNKIT\n智能预警系统\n基于历史数据构建AI模型，对异常模式进行根因分析，提供处理建议供养殖户参考。\n智能诊断\n设置普通/重要/紧急三级预警，分别通过站内信/短信/电话通知，紧急预警需30分钟内响应。\n多级预警\n预警处理需记录措施、效果和现场照片，系统自动生成处理报告，未及时处理自动升级。\n闭环管理\nDESIGNKIT\n档案与批次管理\n通过批次号可逆向追溯养殖全过程，关联饲料、药品使用记录，满足食品安全审计要求。\n质量追溯\n每个养殖批次独立建档，完整记录环境数据、操作日志、检测报告等，支持二维码快捷查询。\n电子档案\nDESIGNKIT\n审批流程中心',397,'2adcd194-138d-5ca0-b8f3-89d1d2031589','2026-12-17 19:18:42'),(284,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,9,'质量追溯\n每个养殖批次独立建档，完整记录环境数据、操作日志、检测报告等，支持二维码快捷查询。\n电子档案\nDESIGNKIT\n审批流程中心\n上级审批\n大额支出需总监审批\n审批流程示例\n财务复核\n核对预算和库存\n初审\n基地经理审核必要性\n申请提交\n养殖户填写申请表单\n表单填写\n必要性审核\n预算核对\n终审\n执行反馈\n供应商配送并确认\n闭环管理\n支持物资申请、设备报修等8类审批流程自定义，可设置多级审批节点和条件分支。\n流程配置\n实时统计各流程平均处理时长，对超时未审批的节点自动催办，并计入考核指标。\n效率监控\n审批人可在移动端手写签名或扫码确认，系统自动生成带电子签章的PDF审批单。\n电子签批\nDESIGNKIT\n管理中心\n集中管理参数设置、字典数据、定时任务等基础配置，支持灰度发布和版本回滚。\n系统配置\n实时展示服务器状态、接口调用、数据库性能等指标，异常情况自动告警并生成诊断报告。',395,'dfdbee36-6295-548e-95ef-a4b5aa654203','2026-12-17 19:18:42'),(285,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,10,'系统配置\n实时展示服务器状态、接口调用、数据库性能等指标，异常情况自动告警并生成诊断报告。\n运维监控\n05\n非功能性需求\nDESIGNKIT\nDESIGNKIT\nDESIGNKIT\n性能需求\n最低要求\n设计目标\n性能指标对比\n3年数据存储\n5年数据存储\n页面加载3秒\n50并发用户\n页面加载1秒\n200并发用户\n网关数据接收接口支持1000条/秒的写入速率，预警处理引擎峰值处理能力500条/秒。\n吞吐量\n数据库设计支持5年数据存储，单表最大记录数1亿条，每日增量数据不超过50GB。\n容量规划\n关键页面加载时间≤1秒，复杂查询≤3秒，批量导出10万条数据≤30秒，支持200并发用户同时操作。\n响应时间\nDESIGNKIT\n安全性需求\n安全体系分析\n优势\n军工级加密算法\n劣势\n老旧设备兼容性差\n机会\n等保2.0认证机会\n威胁\n物联网攻击增长',372,'73b8ba54-f6b3-53d0-ada4-d60aaa5b3bf0','2026-12-17 19:18:42'),(286,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,11,'响应时间\nDESIGNKIT\n安全性需求\n安全体系分析\n优势\n军工级加密算法\n劣势\n老旧设备兼容性差\n机会\n等保2.0认证机会\n威胁\n物联网攻击增长\n敏感数据加密存储，传输使用TLS1.3，密码采用PBKDF2算法加密，操作日志保留180天。\n数据安全\n实现RBAC权限模型，支持数据级行权限控制，关键操作需二次认证，审计日志不可篡改。\n权限控制\nDESIGNKIT\n可用性需求\n01\n02\n03\n全年可用率≥99.9%，单点故障恢复时间≤15分钟，关键业务RTO≤1小时，RPO≤5分钟。\n系统可用性\n容灾能力\n支持同城双活部署，数据实时同步延迟≤1秒，灾备切换时间≤30分钟。\n每月计划维护时间≤4小时，需提前48小时通知，非关键更新支持热部署。\n维护窗口\nDESIGNKIT\n可靠性需求\n关键组件集群部署，单节点故障自动转移，网络中断时本地缓存保障4小时数据不丢失。\n服务可靠性',392,'7e9795f4-a219-502c-8e86-207f0e638f49','2026-12-17 19:18:42'),(287,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,12,'维护窗口\nDESIGNKIT\n可靠性需求\n关键组件集群部署，单节点故障自动转移，网络中断时本地缓存保障4小时数据不丢失。\n服务可靠性\n采用RAID10存储，每日全量备份+实时增量备份，支持7天内任意时间点恢复。\n数据可靠性\nDESIGNKIT\n可扩展性需求\n支持无状态服务动态扩容，数据库支持分库分表，单集群可扩展至100节点。\n水平扩展\n采用微服务架构，新增功能模块可通过API网关快速集成，不影响现有系统。\n功能扩展\nDESIGNKIT\n可维护性需求\n提供Prometheus+Grafana监控看板，覆盖200+指标，自定义告警规则支持企业微信推送。\n监控体系\n集中式ELK日志系统，保留90天日志，支持多维度检索和统计分析。\n日志管理\n提供Swagger接口文档、数据库ER图、部署拓扑图等全套技术文档。\n文档规范\nDESIGNKIT\n兼容性需求',377,'9c884a2f-6a4c-54dc-b0a2-bf418f1eef68','2026-12-17 19:18:42'),(288,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,13,'日志管理\n提供Swagger接口文档、数据库ER图、部署拓扑图等全套技术文档。\n文档规范\nDESIGNKIT\n兼容性需求\n支持Chrome/Firefox/Edge最新3个版本，Safari最新2个版本，不兼容IE浏览器。\n浏览器兼容\n适配Android8+/iOS12+移动设备，支持主流工业网关协议（Modbus/OPC UA）。\n设备兼容\nDESIGNKIT\nUI/UX设计规范\n包容性设计\n情感化设计\n流程精简\n02\n04\n03\n01\n功能完整\nUX设计层次\n遵循Fitts定律和尼尔森十大原则，关键操作3步内完成，错误率低于0.1%。\n设计原则\n使用Ant Design组件库，色值取自企业VI，字号间距符合WCAG2.1无障碍标准。\n视觉规范\n06\n数据需求\nDESIGNKIT\nDESIGNKIT\nDESIGNKIT\n数据保留策略',372,'e87982f2-0523-5911-a9f3-3de8a7f4d626','2026-12-17 19:18:42'),(289,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,14,'视觉规范\n06\n数据需求\nDESIGNKIT\nDESIGNKIT\nDESIGNKIT\n数据保留策略\n原始监测数据保留3年，聚合统计数据永久保存，异常数据单独标记并延长至5年。\n环境数据\n每日全量备份保留7天，每周全量备份保留4周，每月全量备份保留12个月。\n备份策略\n养殖批次全生命周期数据永久保存，审批记录保留10年，操作日志保留180天。\n业务数据\nDESIGNKIT\n初始化配置数据\n预置200+养殖行业标准字典，包括鱼种分类、病害类型、药品目录等，支持在线更新。\n基础字典\n提供10种常见养殖品种的默认环境参数阈值，支持按基地实际需求调整并版本化管理。\n阈值模板\n07\n接口需求\nDESIGNKIT\nDESIGNKIT\nDESIGNKIT\n硬件设备接口\n支持HTTP/HTTPS和MQTT协议，单次上报最多50个指标，频率不低于5分钟/次，数据包大小不超过1MB。\n数据上报',391,'e6c9d078-f3a5-5c3c-a2aa-caa79d8ffee8','2026-12-17 19:18:42'),(290,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,15,'DESIGNKIT\n硬件设备接口\n支持HTTP/HTTPS和MQTT协议，单次上报最多50个指标，频率不低于5分钟/次，数据包大小不超过1MB。\n数据上报\n提供增氧机、投饵机等设备控制接口，指令延迟≤500ms，支持异步回调确认执行结果。\n指令下发\n实时获取网关在线状态、信号强度、电池电量等设备信息，异常状态自动触发告警。\n状态监测\nDESIGNKIT\n第三方服务接口\n对接三大运营商短信平台，支持模板变量替换，发送成功率≥99.5%，到达延迟≤10秒。\n短信通知\n基于微信公众号模板消息接口，预警信息支持跳转H5详情页，每日上限1000条/账号。\n微信推送\nDESIGNKIT\n内部API接口\nAPI架构设计\n认证授权\n数据服务\n业务逻辑\n系统管理\n内部API体系\n提供RESTful风格API，支持分页、过滤、排序，复杂查询使用GraphQL端点。\n数据查询',382,'d2e3e032-7358-58b3-b946-af36cb39f89b','2026-12-17 19:18:42'),(291,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,16,'认证授权\n数据服务\n业务逻辑\n系统管理\n内部API体系\n提供RESTful风格API，支持分页、过滤、排序，复杂查询使用GraphQL端点。\n数据查询\n采用JWT令牌认证，有效期2小时，支持refresh token续期，权限变更实时生效。\n认证体系\n基于Webhook的异步通知机制，订阅方需在5秒内响应200状态码，否则重试3次。\n事件通知\n08\n环境部署\nDESIGNKIT\nDESIGNKIT\nDESIGNKIT\n开发环境\n开发人员标配16G内存/8核CPU开发机，Docker容器化部署，本地运行全套微服务。\n硬件配置\n01\n使用IntelliJ IDEA开发工具，JDK17+SpringBoot3.x框架，MySQL8.0+Redis6.x中间件。\n软件栈\n02\n代码托管于GitLab，CI/CD流水线自动构建，文档使用Confluence+Jira双平台管理。\n协作工具\n03',397,'7b3ff930-4979-5b12-a15e-21f75bf2de11','2026-12-17 19:18:42'),(292,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,17,'软件栈\n02\n代码托管于GitLab，CI/CD流水线自动构建，文档使用Confluence+Jira双平台管理。\n协作工具\n03\nDESIGNKIT\n测试环境\n自动化生成测试数据工具，支持百万级养殖记录模拟，每日凌晨自动重置测试库。\n数据准备\n独立于生产的Kubernetes集群，按功能模块划分namespace，支持多版本并行测试。\n环境隔离\nDESIGNKIT\n生产环境\n采用阿里云ACK容器服务，10节点ECS集群（8C16G），RDS MySQL主从架构，Redis集群版。\n集群架构\nVPC内划分3个子网（Web/App/DB），SLB负载均衡，NAT网关出网，安全组最小化开放。\n网络规划\nPrometheus+AlertManager监控200+指标，日志服务收集全量日志，SLA看板实时展示。\n监控体系\nDESIGNKIT\n边缘网关环境',378,'7d09eaf7-428e-59cb-aab2-68a775332964','2026-12-17 19:18:42'),(293,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,18,'Prometheus+AlertManager监控200+指标，日志服务收集全量日志，SLA看板实时展示。\n监控体系\nDESIGNKIT\n边缘网关环境\n预装定制化Linux系统，内置Docker运行时，数据采集模块支持热更新，断网缓存8小时。\n运行环境\n工业级ARM网关，4核1.8G/4G内存/64G存储，支持-20℃~70℃宽温运行，IP65防护等级。\n设备要求\nDESIGNKIT\n灾备方案\n灾备切换流程\n故障检测\n监控系统触发告警\n预案启动\n应急小组集结评估\n流量切换\nDNS/SLB指向备集群\n恢复验证\n全链路功能测试\n数据同步\n校验备库数据完整性\n每日全量备份+binlog实时同步，跨可用区存储，加密后上传OSS，保留35天快照。\n数据备份\n建立7×24小时值班制度，P0级故障30分钟内响应，关键业务4小时内恢复。\n应急响应',370,'d695db17-6311-530c-84ff-8be1d8a87d59','2026-12-17 19:18:42'),(294,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,19,'数据备份\n建立7×24小时值班制度，P0级故障30分钟内响应，关键业务4小时内恢复。\n应急响应\n每季度模拟主备切换，RTO≤30分钟，RPO≤5分钟，演练报告需管理层签字确认。\n容灾演练\n09\n验收标准\nDESIGNKIT\nDESIGNKIT\nDESIGNKIT\n验收前置条件\n生产环境部署完成并通过72小时稳定性测试，所有服务器监控指标正常。\n环境准备\n提供完整的技术文档、用户手册、运维手册和API文档，版本与系统一致。\n文档齐备\n提交覆盖所有需求的测试用例执行报告，通过率100%，遗留问题已评估影响。\n测试报告\nDESIGNKIT\n验收流程\n核对需求符合度\n文档审查\n执行200+测试用例\n功能测试\n第1周\n第2周\n模拟200并发用户\n压力测试\n第4周\n双方确认验收结果\n终验签字\n第3周\n第5周\n渗透测试+代码扫描\n安全审计\n验收时间轴',373,'38440e2d-18d5-5e2c-9993-384c93544a39','2026-12-17 19:18:42'),(295,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,20,'功能测试\n第1周\n第2周\n模拟200并发用户\n压力测试\n第4周\n双方确认验收结果\n终验签字\n第3周\n第5周\n渗透测试+代码扫描\n安全审计\n验收时间轴\n按照“文档审查→功能验证→性能测试→安全审计→用户培训→终验签字“的标准化流程执行，每个环节需达成共识才能进入下一阶段。\n整体流程\nDESIGNKIT\n验收标准清单\n系统可用性≥99.9%，无P0/P1级缺陷，安全漏洞扫描结果符合等保2.0三级要求。\n质量标准\n所有原型页面功能100%实现，业务流程测试通过率100%，关键操作响应时间达标。\n功能标准\nDESIGNKIT\n缺陷分级处理\nP0级（系统崩溃/数据丢失）\nP1级（核心功能不可用）\nP2级（非核心功能缺陷）\nP3级（优化建议）\n分级定义\nP0级4小时内修复，P1级24小时内修复，P2级3个工作日内修复，P3级列入优化计划。\n处理时限',373,'c4de36be-4005-50a2-9f0c-bff2bd021be1','2026-12-17 19:18:42'),(296,'641ecdc2131b4a0b9b3f8ded30cac2d4',117,1,21,'P2级（非核心功能缺陷）\nP3级（优化建议）\n分级定义\nP0级4小时内修复，P1级24小时内修复，P2级3个工作日内修复，P3级列入优化计划。\n处理时限\n所有缺陷修复需提供测试证据，重大修复需甲方代表确认后方可关闭。\n验证要求\nDESIGNKIT\n测试策略\n包含单元测试（覆盖率≥80%）、接口测试（200+用例）、UI自动化测试（核心流程全覆盖）、性能测试（200并发）。\n测试类型\n使用真实脱敏数据+模拟数据结合，测试数据库包含50万条养殖记录，覆盖各种边界条件。\n数据准备\nDESIGNKIT\n验收交付物\n培训视频、操作演示PPT、模拟环境账号、常见问题解答手册。\n培训交付\n需求规格书、技术设计文档、测试报告、用户手册、运维手册、API文档。\n文档交付\n可运行系统安装包、部署文档、配置清单、第三方组件许可证。\n系统交付\nTHANKS\n智慧养殖平台\nDESIGNKIT\nDESIGNKIT',398,'0a9b8982-5bb7-5e07-a477-050cac036907','2026-12-17 19:18:42');
/*!40000 ALTER TABLE `kb_chunk` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `kb_task`
--

DROP TABLE IF EXISTS `kb_task`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `kb_task` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `material_id` bigint NOT NULL,
  `doc_id` varchar(64) NOT NULL,
  `course_id` bigint NOT NULL,
  `status` varchar(16) NOT NULL DEFAULT 'QUEUED' COMMENT 'QUEUED/PARSING/INDEXING/SUCCESS/FAILED',
  `retry_count` int NOT NULL DEFAULT '0',
  `chunk_count` int NOT NULL DEFAULT '0',
  `error_msg` varchar(512) DEFAULT NULL,
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `started_at` datetime DEFAULT NULL,
  `finished_at` datetime DEFAULT NULL,
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_task_material` (`material_id`,`id`),
  KEY `idx_task_status` (`status`,`id`)
) ENGINE=InnoDB AUTO_INCREMENT=213 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='知识库构建任务（F4）';
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `kb_task`
--

LOCK TABLES `kb_task` WRITE;
/*!40000 ALTER TABLE `kb_task` DISABLE KEYS */;
INSERT INTO `kb_task` VALUES (37,27,'12947f5c539b489f9754337e0767d2fb',1,'FAILED',0,0,'AI 服务不可达（http://127.0.0.1:9）：I/O error on POST request for \"http://127.0.0.1:9/v1/kb/ingest\": Connection refused: getsockopt','2026-12-17 15:39:58','2026-12-17 15:39:58','2026-12-17 15:39:58','2026-12-17 15:39:58'),(48,35,'9cd4c0ec1ae244968ce23770aaf68ff6',1,'SUCCESS',0,2,NULL,'2026-12-17 15:50:00','2026-12-17 15:50:00','2026-12-17 15:50:19','2026-12-17 15:50:00'),(161,117,'641ecdc2131b4a0b9b3f8ded30cac2d4',1,'SUCCESS',0,22,NULL,'2026-12-17 19:06:14','2026-12-17 19:06:14','2026-12-17 19:07:26','2026-12-17 19:06:13'),(162,117,'641ecdc2131b4a0b9b3f8ded30cac2d4',1,'SUCCESS',1,22,NULL,'2026-12-17 19:17:26','2026-12-17 19:17:26','2026-12-17 19:18:42','2026-12-17 19:17:26');
/*!40000 ALTER TABLE `kb_task` ENABLE KEYS */;
UNLOCK TABLES;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-12-20 15:20:58
