# P1-5 Java 单元测试 + SQL 初始化/补丁幂等验收

- 日期：2026-12-17
- 结论：**JUnit 26/26 全绿（连续 2 次）**；**SQL 幂等验收 PASS=71 FAIL=0（连续 2 次）**；全量回归 17 个后端脚本 + 前端 CDP 35 项全绿
- 测试命令：`mvn -pl kxm-common,kxm-score -am test`（`backend/pom.xml` 统一配置 surefire 3.2.5）
- 测试脚本：`docs/sql-idem.ps1`（只操作临时库 `kxm_idem_*`，`finally` 清理；全程不碰真实 `kxm_*` 库）

## 1. 为什么做 P1-5

- Java 侧原来是 **0 个 JUnit 单测**：判分、JWT、权限拦截器这类纯逻辑只靠黑盒脚本间接覆盖，边界词一旦漏测就会把错误答案判对。
- `sql/` 的三份初始化脚本和部分补丁脚本**重复执行不幂等**：初始化脚本带 `DROP TABLE IF EXISTS`，重跑会清空真实数据；补丁脚本重复执行直接报 Duplicate/Already exists 错误。新环境部署、误重跑、回滚重放都靠「报错可忽略」不够可靠。

## 2. 测试先行：红灯与修复

### 2.1 JUnit 红灯（`docs/logs/p1-5-mvn-red.log`）

第一次跑新增单测：`kxm-common` 19/19 通过，`kxm-score` 7 项中 **3 项失败**，暴露 `AnswerService.isCorrect` 三个真实判分 bug：

| 红灯 | 原行为 | 修复 |
|---|---|---|
| 空串/纯空白答案 | 标准答案和学生答案都是 `""` 或 `"   "`（单选/判断/填空）时，归一化后相等 → **判对**；填空 `"|"` 与 `"|"` 也判对 | 入口增加 `rightAnswer.isBlank()` / `studentAnswer.isBlank()` 直接返回 false；填空要求每个标准空 `trim()` 非空 |
| 判断非法答案词 | `normalizeBool` 的 `default` 返回原词，学生输入和标准答案同为 `"maybe"` / `"MAYBE"` / `"2"` 时两边相等 → **判对** | `normalizeBool` 未知词返回 `null`；判断分支要求归一化结果都非 `null` 且相等 |
| 填空 / 判断边界 | 同上，`"|"` 被当作合法两空；未知词自匹配 | 覆盖在 `AnswerServiceJudgeTest` 的 `judgementInvalidNeverCorrect`、`fillBlank`、`singleChoice` 用例中 |

修复仅收紧非法输入（正常作答行为不变），重新 `mvn install` 并重启 `kxm-score`（9006 `/actuator/health`=200）。

### 2.2 SQL 红灯（静态与旧脚本行为）

| 问题 | 旧脚本 | 后果 |
|---|---|---|
| 初始化脚本破坏性 | `kxm_system.sql` 26 个 `DROP TABLE IF EXISTS`、`kxm_course.sql` 6 个、`kxm_exam.sql` 21 个；`CREATE TABLE` + `INSERT INTO` 普通写法 | 重跑清空已有数据/用户，种子插入重复主键报错 |
| P1 schema 补丁 | `ADD COLUMN subject_type`、`DROP INDEX idx_record_sub_id`、`ADD UNIQUE KEY uk_record_sub_type` 无守卫，注释写「报错可忽略」 | 第二次执行报错；在 P3 换键后再跑会试图把旧唯一键加回来 |
| P3 答案唯一补丁 | `DROP INDEX uk_record_sub_type` / `ADD UNIQUE KEY uk_record_sub` 无守卫 | 第二次执行报错 1091/1061 |
| 未指定库 | `p0-preview-menu-trim.sql`、`p1-2-record-unique.sql`、`p3-answer-unique.sql` 没有 `USE` | 依赖客户端当前库，换库执行会跑错库或报错 |
| 生成器 | `split-init.ps1` 仍输出 `DROP TABLE` + 普通 `CREATE/INSERT` | 下次重新生成会把幂等改造覆盖掉 |

## 3. 修复内容

### 3.1 单测基础设施

- `backend/pom.xml`：新增 `maven-surefire-plugin` 3.2.5（原自定义 parent 未配置，Maven 默认版本不支持 JUnit5）。
- `backend/kxm-common/pom.xml`、`backend/kxm-score/pom.xml`：新增 `spring-boot-starter-test`（`scope=test`）。

### 3.2 新增 JUnit 测试（26 项）

| 测试类 | 数量 | 覆盖（含异常/边界） |
|---|---|---|
| `common/security/JwtUtilTest` | 7 | 签发→解析→登录态还原（uid/uname/name/tenant/roles/jti/iss/sub/iat/exp、TTL 720min）；连续两次签发 jti 不同；**过期 token 拒绝**（ExpiredJwtException）；**篡改签名拒绝**；**错误密钥拒绝**；非法格式 token 抛异常；`expireSeconds` 换算；roles=null 可解析 |
| `common/config/RoleAuthInterceptorTest` | 7 | 非 HandlerMethod 与无注解接口放行；未登录（UserContext 空）→401；userId=null→401；角色交集（admin/teacher）放行；角色不匹配/空列表/null→403 且提示所需角色；方法级注解优先于类级（teacher 访问仅 admin 接口→403）；`@RequireRoles({})` 空注解对任何角色都 403 |
| `common/web/ResultAndExceptionTest` | 5 | `Result.ok/fail/isSuccess` 与时间戳；`BizException` 工厂 code 1000/400/401/403/404/503；`GlobalExceptionHandler` 业务异常原样 code/msg；请求体不可读→400；未知异常→500 通用文案不外泄密码等细节 |
| `score/service/AnswerServiceJudgeTest` | 7 | 单选（大小写/空格/错选/空串/纯空白）；多选（顺序/中英文分隔符/空格/漏选多选）；判断同义词 1/0/true/false/对/错/正确/错误/T/F/yes/no/是/否及反选；判断非法答案词（maybe/MAYBE/2/空）永不得分；填空逐空对齐/全角竖线/trim/忽略大小写/空数不一致/空段 `"|"`；主观题与未知题型/null 参数一律 false；`QuestionType.name` 五题型+未知+null |

> 判分测试直接以包级可见方法 `isCorrect(type, student, right)` 调纯逻辑，不依赖 Spring/DB/网络；权限测试用 Spring Test 的 `MockHttpServletRequest/Response` + `HandlerMethod` 构造真实拦截链路。

### 3.3 SQL 脚本修复

- `sql/split-init.ps1`（生成器）：
  - 跳过 `DROP TABLE IF EXISTS` 行；
  - `CREATE TABLE` → `CREATE TABLE IF NOT EXISTS`；
  - `INSERT INTO` → `INSERT IGNORE INTO`；
  - 重新生成三份脚本：`kxm_system.sql`（26 表/250 种子）、`kxm_course.sql`（6 表/22 种子）、`kxm_exam.sql`（21 表/37 种子），静态检查 `DROP=0`、普通 `CREATE/INSERT=0`。
- `sql/p1-schema-patch.sql`：
  - `SET NAMES utf8mb4`；AUTO_INCREMENT 的 `MODIFY` 保持幂等；
  - `subject_type` 列：`information_schema.COLUMNS` 判断不存在才 `ADD COLUMN`（动态 SQL `PREPARE/EXECUTE`）；
  - `idx_record_sub_id` 存在才 `DROP INDEX`；
  - 唯一键：`uk_record_sub_type`（P1 过渡键）和 `uk_record_sub`（P3 最终键）都不存在才补建，若 P3 已换成 `uk_record_sub` 保持不动；
  - `UPDATE ... subject_type IS NULL` 与 `MODIFY create_time/update_time` 天然幂等。
- `sql/p3-answer-unique.sql`：加 `USE kxm_exam` + `SET NAMES`；保留去重 DELETE（可重跑）；`DROP INDEX uk_record_sub_type` 用 `information_schema` 守卫存在才删；`ADD UNIQUE KEY uk_record_sub` 守卫不存在才加；保留重复校验 SELECT。
- `sql/p0-preview-menu-trim.sql` 加 `USE kxm_system` + `SET NAMES`；`sql/p1-2-record-unique.sql` 加 `USE kxm_exam` + `SET NAMES`（列/索引守卫原本已有）；`role-seed.sql`、`alter-auto-increment.sql` 原本已带库名与 NOT EXISTS 守卫，实测可重跑。

## 4. SQL 幂等验收脚本（71 项）

`docs/sql-idem.ps1` 流程：复制 `sql/` 到临时目录并替换库名为 `kxm_idem_system/kxm_idem_course/kxm_idem_exam` → 通过 `mysql source` 执行 → 校验退出码、无 ERROR、结构、行数、唯一键行为 → `finally` DROP 临时库。

| 组 | 项数 | 验证点 |
|---|---|---|
| A 静态检查 | 3 | 三份初始化脚本无 `DROP TABLE`、无普通 `CREATE TABLE`/`INSERT INTO` |
| B 首次初始化 | 4 | 三份脚本干净库执行 exit=0 无 ERROR；向 `sys_role` 插入标记行 id=9999 |
| C 初始化重跑 #2/#3 | 14 | 每轮三份脚本 exit=0；标记行仍在；三库全表总行数不变（共两轮：2×(3+1+3)） |
| D 补丁首次执行 | 6 | p1-schema-patch → p3-answer-unique → alter-auto-increment → p0-preview-menu-trim → role-seed → p1-2-record-unique 全部 exit=0 无 ERROR |
| E 补丁重跑 #2 | 10 | 6 个补丁全部 exit=0；三库全表行数不变；标记行仍在 |
| F 结构终态 | 8 | `subject_type` 列存在；`active_key` 列存在；`uk_active_user_exam` 存在；`uk_record_sub` 存在；`uk_record_sub_type` 已消失；`idx_record_sub_id` 已消失；9 张底座表 id 均为 auto_increment；preview 角色多余菜单已软删 |
| G 补丁后再跑初始化 #4 | 11 | 三份初始化 exit=0；标记行仍在；补丁加列/索引（subject_type、active_key、uk_record_sub）仍在；三库行数不变 |
| H 再跑补丁 #3 | 13 | 6 个补丁 exit=0；三库行数不变；标记行仍在；`uk_record_sub` 仍在且 `uk_record_sub_type` 未被加回；`subject_type` 仍在 |
| I 唯一键行为 | 3 | `exam_answer` 首次插入成功；同一 `(exam_record_id, subject_id)` 换 type 再插被 Duplicate 拒绝；换 subject_id 可插 |

> 修复后 `docs/logs/p1-5-sql-idem-2.log`、`p1-5-sql-idem-3.log` 连续两次 `SUMMARY PASS=71 FAIL=0`。

## 5. 变更文件

- `backend/pom.xml`、`backend/kxm-common/pom.xml`、`backend/kxm-score/pom.xml`
- `backend/kxm-common/src/test/java/com/kexiaomiao/common/security/JwtUtilTest.java`（新增）
- `backend/kxm-common/src/test/java/com/kexiaomiao/common/config/RoleAuthInterceptorTest.java`（新增）
- `backend/kxm-common/src/test/java/com/kexiaomiao/common/web/ResultAndExceptionTest.java`（新增）
- `backend/kxm-score/src/test/java/com/kexiaomiao/score/service/AnswerServiceJudgeTest.java`（新增）
- `backend/kxm-score/src/main/java/com/kexiaomiao/score/service/AnswerService.java`：判分入口空白守卫、判断非法答案词返回 null、填空空段判错
- `sql/split-init.ps1`、`sql/kxm_system.sql`、`sql/kxm_course.sql`、`sql/kxm_exam.sql`
- `sql/p1-schema-patch.sql`、`sql/p3-answer-unique.sql`、`sql/p0-preview-menu-trim.sql`、`sql/p1-2-record-unique.sql`
- `docs/sql-idem.ps1`（新增 71 项幂等验收脚本）
- `docs/logs/p1-5-mvn-red.log`、`p1-5-mvn-green.log`、`p1-5-mvn-green2.log`、`p1-5-mvn-install.log`、`p1-5-sql-idem*.log`、`regress-p1-5.txt`、`reg15-*`

## 6. 回归结果（全绿）

| 套件 | 结果 |
|---|---|
| JUnit（kxm-common 19 + kxm-score 7） | 26/26（连续 2 次 `BUILD SUCCESS`） |
| SQL 幂等 `sql-idem.ps1` | 71/71（连续 2 次） |
| `smoke.ps1` | 15/15 |
| `auth-check.ps1` | 22/22 |
| `auth-edge.ps1` | 57/57 |
| `rbac-matrix.ps1` | 146/146 |
| `course-paper-boundary.ps1` | 66/66 |
| `gateway-isolation.ps1` | 35/35 |
| `F2b-check.ps1` | 19/19 |
| `F2c-check.ps1` | 21/21 |
| `F2c-boundary.ps1` | 38/38 |
| `F2c-consistency.ps1` | 12/12 |
| `F3-check.ps1` | 21/21 |
| `F3-boundary.ps1` | 33/33 |
| `F3-fault.ps1` | 21/21 |
| `fault-java.ps1` | 32/32 + 1 SKIP（MySQL 停机注入需管理员，人工步骤见 P0-5 文档） |
| `ai-p1.ps1` | 40/40 |
| `concurrency-p1.ps1` | 36/36 |
| `question-p1.ps1` | 49/49 |
| `frontend-p1.py`（Chrome CDP） | 35/35 |
| 服务健康 | 8899/9001/9002/9003/9004/9005/9006 均 HTTP 200 |

## 7. 边界与剩余

- 真实库 `kxm_system/kxm_course/kxm_exam` **没有**被本次幂等测试改动；验收只在 `kxm_idem_*` 临时库进行并已清理。线上已有数据的环境如需升级继续按 `sql/` 补丁顺序执行即可，现在支持安全重跑。
- 判分收紧只影响非法/空答案：历史合法答案判分不变；若数据库存在标准答案为空的脏题，现在提交空白将判错（属于预期修复）。
- P1-6（`all-check.ps1` 一键全量回归总入口）尚未开始；MySQL 停机注入仍为管理员人工步骤（非管理员权限限制）。