# P1-4 题库五题型 CRUD / 编辑 PUT / 越权 / 试卷引用保护 验收

- 日期：2026-12-17
- 结论：**PASS=49 FAIL=0**（连续 2 次全绿，`docs/logs/p1-4-green2.log`、`docs/logs/reg-p14b-question-p1.log`）；先红灯 `PASS=14 FAIL=34`（`docs/logs/p1-4-red.log`）
- 测试脚本：`docs/question-p1.ps1`（覆盖创建/详情/分页关键词/统计/编辑/选项替换/删除/重复删/错题型删/草稿卷与已发布卷引用保护/student/preview/无 token 越权/admin 允许/编辑后 inner 与组卷生效）
- 前端：`vite build` 成功（27.53s），P1-3 前端 35 项回归 PASS=35 FAIL=0

## 0. 为什么做「题目编辑 PUT」（依据任务书 + 开题 + 后续功能）

- **任务书**（四、功能要求 · 教师端）明确写：
  - 「题库管理：可手动创建选择、判断、填空、主观四种题型题目，标注**知识点标签与难度等级**；利用 AI 辅助出题（输入知识点、题型、难度、数量，生成题目与解析，教师二次编辑后入库）；**对 AI 生成题目进行审核、修改与入库操作**。」
- **开题报告**同一段也写了「对 AI 生成题目进行审核、**修改**与入库」「支持自动评分与学习分析」。
- 结论：**「修改」是任务书明确要求，不只是锦上添花**；而且不是只改 AI 草稿——教师手动建题后改错字/改分值/改选项也是题库基本能力。
- 后续功能依赖（为什么现在要做成可原地编辑 + 题型不可改）：
  - **F5 AI 评分**：判分参考标准答案通过 `inner/question` 读取题库当前内容，编辑答案/解析后判分标准同步变化（E1/E2 已验证）。
  - **F6 错题本 / 学情分析**：错题按 subjectId 关联，编辑必须保留原 id，不能「删了再建」。
  - **F7 AI 出题审核入库**：审核后要能先修改再入库/入库后继续校正，前端编辑弹窗直接复用本次实现的 `GET 单题 + PUT 编辑`。
  - **难度等级与知识点标签**：任务书要求标注，本次把 `level`（1-5）与 `categoryId`（知识点目录）纳入新增/编辑接口与题库 UI。
  - **试卷引用一致性**：一旦题目已被任意未删除试卷（草稿或已发布）引用，**PUT 编辑与 DELETE 删除都拒绝**，避免卷面/参考答案中途变化；需要修改时先删卷或以后做「复制新题」。F7 草稿题入库前未被试卷引用，可自由编辑。

## 1. 接口契约（新增/调整）

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/exam/subject/{type}/{id}` | 新增：取单题详情（含选项/答案/解析/难度/知识点），不存在报 1000「题目不存在」，非法题型 1000「不支持的题型」 |
| PUT | `/api/exam/subject/{type}/{id}` | 新增：编辑题目。题型不可改（body.type 必须等于 path type → 1000「不能修改题目题型」）；选择题 `options` 为 null 表示保留原选项，传数组则整体替换（旧选项逻辑删除）；成功后维护索引表分类 |
| DELETE | `/api/exam/subject/{type}/{id}` | 调整：不存在/重复删/错题型删 → 1000「题目不存在」；被任意未删除试卷引用 → 1000「题目已被试卷引用，不能删除」；选择题级联逻辑删除选项；索引只删 `(subject_id,type)` 对应行；加事务与影响行数校验 |
| POST | `/api/exam/subject` | 加固：分值 1-100、难度 1-5 校验；选择题显式空选项/空选项内容拒绝；题干/答案 trim |
| 内部 | `GET /inner/exam/subject-referenced?type=&id=` | kxm-exam 新增，仅服务间 Feign 调用（网关不可达），判断是否被未删除试卷引用 |

服务边界：kxm-question 通过 OpenFeign 调 kxm-exam 内部接口检查引用，不跨库查 exam 表；若 kxm-exam 不可用则**失败关闭**（报「无法校验题目引用关系，请稍后重试」，不允许盲删/盲改）。

## 2. 测试覆盖（49 项）

| 组 | 数量 | 验证点 |
|---|---|---|
| A 新增与读取 | 15 | 五题型 POST + GET 单题逐项（单选/多选带选项、判断、填空多空、简答）；分页关键词单选/多选/判断/填空/简答均按题干过滤；统计五题型各 +1 总数 +5；异常输入：type=5、空白题干、空答案、分值 0/101、缺题型、显式空选项、选项内容空全部拒绝且非 5xx；GET 不存在→题目不存在；GET type=9→不支持；GET 单选 id 走多选接口→题目不存在（不串题） |
| B 编辑 PUT | 13 | 五题型逐项编辑生效（题干/答案/分值/难度/解析/知识点分类）；单选选项 4→5 整体替换（旧 4 行 is_deleted=1、可见 5、索引 category_id 同步）；不传 options 保留原选项；请求体改题型拒绝；不存在题目拒绝；非法题型拒绝；空白题干/空白答案/分值 0/显式空选项拒绝且原题不变 |
| C 删除与引用保护 | 15 | 造草稿卷与已发布卷各引用 1 道新题：被草稿卷引用 PUT 拒绝、DELETE 拒绝且题目仍在；被已发布卷引用 PUT/DELETE 均拒绝且试卷卷面仍正常；删除草稿卷后原题可编辑再删除；删除已发布卷（无作答）后可删除；五题型删除成功且 GET 报题目不存在；单选删除后主表 is_deleted=1、选项可见 0、索引可见 0；重复删/不存在删→题目不存在；type=9→不支持；单选 id 走多选接口删→题目不存在且原单选仍在；正确题型再删成功 |
| D 权限越权 | 4 | student 对 GET/PUT/DELETE/POST 全 403 且原题未被改；preview 全 403；无 token GET/PUT/DELETE 全 HTTP 401；admin GET/PUT/DELETE 全部允许且改动生效 |
| E 下游衔接 | 3 | 编辑后 `inner/question` 返回新题干/答案 C/新选项/新分值；用编辑后的题建卷，教师卷面显示新内容；学生卷面不泄露答案/解析 |
| 清理 | - | 前缀 `P1Q-` 数据物理清理，残留 0 行 |

## 3. 红灯暴露的问题与修复

1. **GET 单题 / PUT 编辑接口不存在**（405）→ 新增接口与服务层 `require/update`。
2. **填空题、简答题分页忽略 keyword**（A8 红：搜 `P1Q-简答` 返回全部 2 条）→ 两种题型补 `.like(subjectName, keyword)` + id 倒序。
3. **分值越界照收**（score=0 / 101 返回 200）→ DTO 加 `@Min(1) @Max(100)`，难度等级加 `@Min(1) @Max(5)`；选项显式空数组/空内容后端补业务校验（1000 明确文案）。
4. **删除不校验存在/题型**：重复删、不存在删、错题型删都返回 200「操作成功」；删除选择题不清理选项；索引表按 `subject_id` 全删会误删同 id 其他题型的索引 → `require(type,id)` 校验存在；删除加 `@Transactional` + 影响行数校验；选项级联逻辑删除；索引按 `(subject_id,type)` 精确删。
5. **单选/多选同 id 串题**：`loadOfType` 对 0/3 都 `selectBatchIds(id)` 不看 `choices_type`，GET/PUT/DELETE 用 type=3 可命中同 id 单选 → 按请求 type 过滤 `choices_type`，分页调用传真实 type。
6. **无试卷引用保护**：被草稿/已发布卷引用的题可被删掉导致卷面缺题（红测 C4 卷面变 0 题）→ kxm-exam 新增内部 `/subject-referenced`，kxm-question 通过 Feign 在 PUT/DELETE 前检查（草稿卷也拦，失败关闭）。
7. **前端题库页没有编辑入口、没有难度/知识点字段** → `SubjectBank.vue` 新增行内「编辑」按钮 + 复用弹窗（编辑时题型禁用、回填详情、选项整体提交）、难度等级 1-5、知识点分类下拉；`api/index.ts` 新增 `fetchSubjectDetail/fetchSubjectCategories/updateSubject`；删除确认与保存补 catch 避免未捕获拒绝。

## 4. 变更文件

- `backend/kxm-question/.../service/QuestionService.java`：新增 `require/update`、校验、type 精确匹配、引用保护、事务删除、分页 keyword、索引/选项修复
- `backend/kxm-question/.../controller/SubjectController.java`：新增 `GET /{type}/{id}`、`PUT /{type}/{id}`
- `backend/kxm-question/.../dto/SubjectSaveRequest.java`：分值/难度范围校验
- `backend/kxm-question/.../client/ExamRefClient.java`（新增 Feign 客户端）
- `backend/kxm-question/src/main/java/com/kexiaomiao/question/KxmQuestionApplication.java`：`@EnableFeignClients`
- `backend/kxm-question/pom.xml`：新增 openfeign + loadbalancer 依赖
- `backend/kxm-exam/.../controller/InnerExamController.java`：新增 `/inner/exam/subject-referenced`
- `web/src/api/index.ts`、`web/src/views/SubjectBank.vue`：编辑/详情/分类接口与题库编辑 UI、难度/知识点
- `docs/question-p1.ps1`（新增 49 项验收脚本）
- `docs/logs/p1-4-red.log`、`p1-4-green2.log`、`p1-4-build.log`、`p1-4-web-build.log`、`reg-p14*`（日志）

## 5. 回归结果

| 脚本 | 结果 |
|---|---|
| question-p1.ps1（P1-4） | 49/49（连续 2 次） |
| smoke.ps1 | 15/15 |
| auth-check.ps1 | 22/22 |
| auth-edge.ps1 | 57/57 |
| rbac-matrix.ps1 | 146/146 |
| course-paper-boundary.ps1 | 66/66 |
| gateway-isolation.ps1 | 35/35 |
| F2b-check.ps1 | 19/19 |
| F2c-check.ps1 | 21/21 |
| F2c-boundary.ps1 | 38/38 |
| F2c-consistency.ps1 | 12/12 |
| fault-java.ps1 | 32 PASS / 0 FAIL / 1 SKIP（MySQL 停机需管理员） |
| F3-check.ps1 | 21/21 |
| F3-boundary.ps1 | 33/33 |
| F3-fault.ps1 | 21/21 |
| concurrency-p1.ps1 | 36/36 |
| frontend-p1.py（P1-3） | 35/35 |
| ai-p1.ps1 | 40/40（`docs/logs/reg-p14c-ai-p1.log`；含真实断网降级本机与 AI 宕机 503） |

## 6. 后续注意点

- 历史兼容：旧客户端若调用 POST 选择题不传 options（null）仍允许（保持老脚本/老数据兼容）；显式传空数组 `[]` 会被拒。
- 若未来需要修改被试卷引用的题目：推荐新增「复制为新题」或「试卷快照」能力，而不是放开直接编辑，否则历史答卷/卷面口径会变。
- 题目知识点目前落在 `categoryId`（exam_subject_category 单级目录），任务书要求「知识点标签」若后续要一题多标签，需另建 subject_tag 关联表，放到 F6/F7 一并做。
- 旧「AI 出题审核入库」实现时应先用草稿表/任务暂存，审核修改后调用 POST 入库，再用 PUT 做入库后未被引用前的校正。