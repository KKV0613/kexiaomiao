# 课小喵 · 智能课程学习平台（Spring Boot 3 + JDK 21 微服务版）

> 基于开源底座 sg-exam（Spring Boot 2.7 单体 + Gradle）改造：升级到 **JDK 21 / Spring Boot 3.3.5**，拆成 **Spring Cloud Alibaba 微服务 + Vue 3 前端 + Python AI 服务**，数据库从 H2/MySQL 单库拆成三 schema。

## 一、模块与端口

| 模块 | 端口 | 职责 | 数据库 |
|---|---|---|---|
| `kxm-gateway` | **8899** | 统一入口、路由、JWT 校验、跨域、伪造头剥离 | — |
| `kxm-auth` | 9001 | 登录、Token 签发、登出、当前用户 | `kxm_system` |
| `kxm-system` | 9002 | 用户、角色、菜单树、部门 | `kxm_system` |
| `kxm-course` | 9003 | 课程、章节（班级/进度/课件 P2） | `kxm_course` |
| `kxm-question` | 9005 | 题库：五题型 CRUD、统计、随机取题 | `kxm_exam` |
| `kxm-exam` | 9004 | 试卷：组卷、发布、卷面装配（题目经 Feign 取自 9005） | `kxm_exam` |
| `kxm-score` | 9006 | 作答：开始/续答、自动保存、判分、成绩册、复盘（试卷问 9004、题目问 9005） | `kxm_exam` |
| `kxm-common` | — | 统一响应、异常、JWT、上下文、MP 配置 | — |
| `kxm-api` | — | 服务间 DTO 契约 | — |
| `ai`（Python） | 8000 | RAG 问答 / AI 评分 / 知识库构建 | Qdrant（P2） |
| `web`（Vue3） | 5173 | 前端，`/api` 代理到 8899 | — |

基础设施：Nacos `192.168.100.128:8848`（控制台 `:8080`，`nacos/nacos`）、MySQL `127.0.0.1:3306`（`root/12345`）、Redis `127.0.0.1:6379`、**Ollama `127.0.0.1:11434`**（`qwen3:4b` 对话降级 + `qwen3-embedding:4b` 向量化，2560 维）。

## 二、用 IDEA 跑起来（推荐路径）

1. **打开工程**：`File → Open` 选 `backend\pom.xml`（作为 Maven 项目导入）。
2. **设 JDK**：`File → Project Structure → SDK` 选 `21`（`C:\Program Files\Java\jdk-21.0.11`），Maven Runner 的 JRE 也选 21。
3. **先装父工程**：右侧 Maven 面板点 `kexiaomiao-backend → Lifecycle → install`（或命令行 `mvn -DskipTests install`）。
4. **按顺序启动 7 个 Application**（每个都是带 `main` 的启动类）：

   ```
   KxmAuthApplication      :9001
   KxmSystemApplication    :9002
   KxmCourseApplication    :9003
   KxmQuestionApplication  :9005
   KxmExamApplication      :9004
   KxmScoreApplication     :9006
   KxmGatewayApplication   :8899
   ```

5. **启动 Python AI**（可选，AI 功能需要）：
   ```powershell
   cd ai
   .\.venv\Scripts\Activate.ps1
   uvicorn app.main:app --port 8000 --reload
   ```
6. **启动前端**：
   ```powershell
   cd web
   npm run dev
   ```
7. 浏览器打开 `http://localhost:5173`，用 `admin / admin123` 登录。

> 也可以一条命令全启：`powershell -ExecutionPolicy Bypass -File .\docs\start-all.ps1`，自检 `.\docs\smoke.ps1`，停止 `.\docs\stop-all.ps1`。

## 三、账号与角色

默认账号（密码均为 BCrypt 存储，与底座 sg-exam 一致）：

| 账号 | 密码 | 角色 | 能做什么 |
|---|---|---|---|
| admin | admin123 | role_admin | 全部权限：题库 / 组卷发布 / 参加考试 / 全量成绩 |
| teacher | teacher123 | role_teacher | 题库维护、组卷发布、查看**全部**学生成绩；**不参加**作答 |
| student | student123 | role_student | 参加已发布考试、只看**自己的**成绩与复盘；题库与组卷接口一律 403 |
| preview | admin123 | role_preview | 只读角色，用于验证「菜单按角色变化」 |

权限是**两层**控制的，缺一层都不算做完：

1. **菜单层**：`sys_role_menu` 决定侧边栏能看到什么（`GET /api/system/menu/routes` 按 userId 过滤）。学生没有「题库管理」菜单。
2. **接口层**：`@RequireRoles({"role_admin","role_teacher"})` + `RoleAuthInterceptor`，未登录回 401、角色不符回 403。**菜单藏了不等于接口安全，所以两层都要**。

角色数据用 `sql\role-seed.sql` 初始化（幂等，可重复执行）：
```powershell
mysql -uroot -p12345 < sql\role-seed.sql
```

自检：`powershell -ExecutionPolicy Bypass -File .\docs\auth-check.ps1`（20 项，覆盖三种角色的登录、菜单、接口放行/拦截）。

## 四、数据库初始化

```powershell
cd sql
.\split-init.ps1     # 把 sg-exam init.sql 拆成三份（幂等）
mysql -uroot -p12345 -e "source kxm_system.sql"
mysql -uroot -p12345 -e "source kxm_course.sql"
mysql -uroot -p12345 -e "source kxm_exam.sql"
```

拆分规则：`sys_*` / `gen_table*` / `operation_banner` / `shedlock` → `kxm_system`（26 张）；`exam_course*` → `kxm_course`（6 张）；其余 `exam_*` → `kxm_exam`（21 张），合计 53 张。

底座初始化完还要打一次 schema 补丁（主键自增、关联表补 `subject_type`、答案唯一键改三元组）：

```powershell
mysql -uroot -p12345 < sql\p1-schema-patch.sql
```

## 五、考试模块（P1）接口

| 接口 | 说明 |
|---|---|
| `GET /api/exam/subject/page?type=0` | 题库分页，type：0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空 |
| `GET /api/exam/subject/stats` | 各题型题量统计 |
| `POST /api/exam/subject` | 新增题目（选择题带 `options:[{optionName,optionContent}]`） |
| `DELETE /api/exam/subject/{type}/{id}` | 删除题目 |
| `GET /api/exam/paper/page`、`GET /api/exam/paper/{id}` | 试卷列表 / 卷面（教师带答案，学生不带） |
| `POST /api/exam/paper` | 组卷：`subjects:[{type,id}]` 或 `randomCount` |
| `POST /api/exam/paper/{id}/publish` | 发布（未发布不能作答） |
| `POST /api/exam/answer/start/{examId}` | 开始或续答，返回卷面 + deadline + 已存答案 |
| `POST /api/exam/answer/save` | 自动保存单题（`recordId,subjectId,type,answer`） |
| `POST /api/exam/answer/submit/{recordId}` | 交卷判分：客观题立即出分，简答 `markStatus=0` 待复核 |
| `GET /api/exam/answer/my-records`、`/stats` | 我的成绩 |
| `GET /api/exam/answer/record/{recordId}` | 答卷复盘（学生只能看自己） |

> 关键约定：题目主键只在各自题型表内唯一，任何跨表引用都必须带 `type`，即 `(type, id)` 成对出现。

## 六、和底座 sg-exam 的差异（改造清单）

| 底座 | 现在 | 说明 |
|---|---|---|
| Gradle 6 模块 | Maven 7 模块 | 版本统一由父 POM 管 |
| Spring Boot 2.7.1 / JDK 17 | **Spring Boot 3.3.5 / JDK 21** | `javax.*` → `jakarta.*` |
| 单体 jar | Spring Cloud Alibaba 微服务 | Nacos 注册 + Gateway 路由 |
| tk.mybatis 4.2.1 + PageHelper | **MyBatis-Plus 3.5.9** | `@TableName/@TableId`，分页 `IPage`（3.5.9 需额外引 `mybatis-plus-jsqlparser`） |
| Undertow | Tomcat 10.1 | 少一个兼容变量 |
| H2 内嵌 / 单库 | MySQL 三 schema | 逻辑分库，禁止跨库 JOIN |
| Vue2(web) + AntDV(admin) + Taro | **Vue3 + Element Plus 单应用** | 角色驱动菜单 |
| 无 AI | Python FastAPI + 模型适配（cloud/local/mock） | 不用 Spring AI |
| 无网关鉴权 | 网关统一 JWT + 伪造头剥离 | 越权第一道闸 |

## 七、AI 服务怎么切模型

`ai\.env` 里三个开关：

| 变量 | 取值 | 作用 |
|---|---|---|
| `LLM_PROVIDER` | `cloud` / `local` / `mock` | 对话走云端、本机 Ollama、还是不发网络请求 |
| `LLM_MODEL` | `glm-4-flash` | 云端模型（智谱，注册 https://open.bigmodel.cn → API Keys） |
| `LOCAL_MODEL` | `qwen3:4b` | 本机 Ollama 模型 |
| `LLM_FALLBACK_LOCAL` | `true` | 云端超时/断网/欠费时**自动降级**到本机，接口不报错 |
| `EMBED_MODEL` | `qwen3-embedding:4b` | 向量化固定走本机（不花钱、课件不外发） |

接口：`GET /api/ai/health`、`POST /api/ai/v1/chat`、`/v1/qa`、`/v1/score`、`/v1/embed`、`/v1/index`（网关路径前缀 `/api/ai`，转发时剥掉两层）。

## 八、常见问题

| 现象 | 原因 | 处理 |
|---|---|---|
| 启动即 `NacosException: failed to req API` | 虚拟机没开 / Nacos 没起 | 先确认 `http://192.168.100.128:8848/nacos/v1/ns/operator/metrics` 返回 UP |
| 注册成功但网关 503 | 服务注册的是虚拟网卡 IP | 已加 `spring.cloud.nacos.discovery.ip=127.0.0.1`，仍异常就改这个值 |
| 登录返回 500，日志 `Public Key Retrieval is not allowed` | MySQL 8+/9 认证插件 | JDBC URL 已带 `allowPublicKeyRetrieval=true&useSSL=false` |
| 8080 被占用 | 本机有 tomcat9 | 网关用 8899，不要改回 8080 |
| 前端 401 | token 过期（默认 720 分钟） | 重新登录 |

## 九、目录

```
kexiaomiao/
├── backend/         # Maven 多模块（IDEA 打开这个）
├── web/             # Vue3 + Vite + Element Plus
├── ai/              # FastAPI + LangChain（.venv 已建好）
├── sql/             # 三 schema 脚本 + 拆分脚本
└── docs/            # 启动/停止/自检脚本、日志、验收记录
```