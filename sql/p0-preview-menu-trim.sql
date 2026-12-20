-- P0-2 权限收紧：preview（演示/只读访客，role_id=2）菜单从「准管理员」收敛为只读浏览
-- 原状：role_id=2 挂了 38 个菜单（含系统管理、用户管理、角色管理、系统配置、题库管理及各类增删改按钮权限）
-- 新状：只保留 首页/分析页/考务管理/课程管理/考试管理/成绩管理/个人中心（与 student 对等的只读菜单面）
-- 幂等：重复执行无副作用（只把多余的软删一次）
USE kxm_system;
SET NAMES utf8mb4;
UPDATE sys_role_menu
SET is_deleted = 1
WHERE role_id = 2
  AND is_deleted = 0
  AND menu_id NOT IN (1, 2, 28, 29, 33, 50, 60);