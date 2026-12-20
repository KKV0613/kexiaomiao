-- ============================================================================
-- 角色与账号种子数据：管理员 / 教师 / 学生 三角色分离
-- 执行：mysql -uroot -p12345 < role-seed.sql
-- 幂等：重复执行不会重复插入（用 NOT EXISTS 保护）
-- ============================================================================

-- 0) 底座数据坑：sys_role_menu.is_deleted 有 75 行是 NULL，而查询按 =0 过滤，
--    导致管理员也只能看到零星菜单。先把 NULL 归一成 0（=未删除）。
UPDATE kxm_system.sys_role_menu SET is_deleted = 0 WHERE is_deleted IS NULL;

-- 1) 角色：管理员(1)/预览(2) 已存在，补教师(3)、学生(4)
INSERT INTO kxm_system.sys_role
    (id, role_name, role_code, role_desc, is_default, status, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT 3, '教师', 'role_teacher', '题库维护、组卷发布、查看全部成绩', 0, 0, 'system', NOW(), 'system', NOW(), 0, 'gitee'
WHERE NOT EXISTS (SELECT 1 FROM kxm_system.sys_role WHERE role_code = 'role_teacher');

INSERT INTO kxm_system.sys_role
    (id, role_name, role_code, role_desc, is_default, status, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT 4, '学生', 'role_student', '参加考试、只读自己的成绩', 0, 0, 'system', NOW(), 'system', NOW(), 0, 'gitee'
WHERE NOT EXISTS (SELECT 1 FROM kxm_system.sys_role WHERE role_code = 'role_student');

-- 2) 演示账号（密码：teacher123 / student123，BCrypt 强度 10）
INSERT INTO kxm_system.sys_user
    (name, phone, status, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT '张老师', '13800000001', 0, 'system', NOW(), 'system', NOW(), 0, 'gitee'
WHERE NOT EXISTS (SELECT 1 FROM kxm_system.sys_user WHERE phone = '13800000001');

INSERT INTO kxm_system.sys_user
    (name, phone, status, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT '李同学', '13800000002', 0, 'system', NOW(), 'system', NOW(), 0, 'gitee'
WHERE NOT EXISTS (SELECT 1 FROM kxm_system.sys_user WHERE phone = '13800000002');

-- 3) 登录凭证（identity_type=1 表示用户名登录）
INSERT INTO kxm_system.sys_user_auths
    (user_id, identity_type, identifier, credential, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT u.id, 1, 'teacher', '$2b$10$BfJCp8kHvgVBgXcZZ67k0unKKGM8kw8haPvPvzKhy.i5i7bJklCE6',
       'system', NOW(), 'system', NOW(), 0, 'gitee'
FROM kxm_system.sys_user u
WHERE u.phone = '13800000001'
  AND NOT EXISTS (SELECT 1 FROM kxm_system.sys_user_auths a WHERE a.identifier = 'teacher');

INSERT INTO kxm_system.sys_user_auths
    (user_id, identity_type, identifier, credential, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT u.id, 1, 'student', '$2b$10$WIszye5S.IskcThesaVQjeX1zLcozrWhL1UAWwCVEdMEk88CkS8hW',
       'system', NOW(), 'system', NOW(), 0, 'gitee'
FROM kxm_system.sys_user u
WHERE u.phone = '13800000002'
  AND NOT EXISTS (SELECT 1 FROM kxm_system.sys_user_auths a WHERE a.identifier = 'student');

-- 4) 用户 ↔ 角色
INSERT INTO kxm_system.sys_user_role
    (user_id, role_id, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT u.id, 3, 'system', NOW(), 'system', NOW(), 0, 'gitee'
FROM kxm_system.sys_user u
WHERE u.phone = '13800000001'
  AND NOT EXISTS (SELECT 1 FROM kxm_system.sys_user_role ur WHERE ur.user_id = u.id AND ur.role_id = 3);

INSERT INTO kxm_system.sys_user_role
    (user_id, role_id, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT u.id, 4, 'system', NOW(), 'system', NOW(), 0, 'gitee'
FROM kxm_system.sys_user u
WHERE u.phone = '13800000002'
  AND NOT EXISTS (SELECT 1 FROM kxm_system.sys_user_role ur WHERE ur.user_id = u.id AND ur.role_id = 4);

-- 5) 角色 ↔ 菜单（菜单决定"看得见什么"，接口注解决定"调不调得动"）
-- 教师：首页 / 分析页 / 考务管理 / 课程管理 / 考试管理 / 题库管理 / 成绩管理 / 个人中心
INSERT INTO kxm_system.sys_role_menu (role_id, menu_id, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT 3, m.id, 'system', NOW(), 'system', NOW(), 0, 'gitee'
FROM kxm_system.sys_menu m
WHERE m.id IN (1, 2, 28, 29, 33, 41, 50, 60)
  AND NOT EXISTS (SELECT 1 FROM kxm_system.sys_role_menu rm WHERE rm.role_id = 3 AND rm.menu_id = m.id);

-- 学生：首页 / 分析页 / 考务管理 / 课程管理 / 考试管理 / 成绩管理（只看自己）/ 个人中心
-- 注意：不给 41（题库管理），学生在菜单层面就看不到题库
INSERT INTO kxm_system.sys_role_menu (role_id, menu_id, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT 4, m.id, 'system', NOW(), 'system', NOW(), 0, 'gitee'
FROM kxm_system.sys_menu m
WHERE m.id IN (1, 2, 28, 29, 33, 50, 60)
  AND NOT EXISTS (SELECT 1 FROM kxm_system.sys_role_menu rm WHERE rm.role_id = 4 AND rm.menu_id = m.id);

-- 6) 管理员补齐角色菜单（原库只有部分映射，这里把三套前端要用的菜单补齐）
INSERT INTO kxm_system.sys_role_menu (role_id, menu_id, creator, create_time, operator, update_time, is_deleted, tenant_code)
SELECT 1, m.id, 'system', NOW(), 'system', NOW(), 0, 'gitee'
FROM kxm_system.sys_menu m
WHERE m.id IN (1, 2, 28, 29, 33, 41, 50, 60)
  AND NOT EXISTS (SELECT 1 FROM kxm_system.sys_role_menu rm WHERE rm.role_id = 1 AND rm.menu_id = m.id);