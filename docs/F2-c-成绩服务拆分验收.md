# F2-c 验收：成绩服务 `kxm-score` 拆分

> 日期：2026-12-15　｜　端口：**9006**　｜　库：`kxm_exam`（只碰 `exam_answer`、`exam_examination_record`）
> 结论：**通过**。`F2c-check.ps1` 21/21；`smoke` 15/15、`auth-check` 22/22、`F2b-check` 19/19 无回归；前端构建 OK；4 张浏览器截图。

---

## 1. 为什么还要拆一次

F2-b 把题库搬出去之后，`kxm-exam` 里还剩两块东西性质完全不同：

| 关注点 | 谁在用 | 写什么表 | 结论 |
|---|---|---|---|
| 试卷：组卷、发布、卷面 | 教师、管理员 | `exam_examination`、`exam_examination_subject` | 留在 `kxm-exam` |
| 作答：开始、自动保存、交卷判分、成绩、复盘 | 学生 | `exam_answer`、`exam_examination_record` | 搬去 `kxm-score` |

不拆的后果很具体：成绩服务要做判分，就得**直连题库表**取标准答案；要做学情统计，就得直连试卷表。任务书里"服务自治、不跨库读写"这条就守不住了。拆完以后 `kxm-score` 一行 SQL 都不落到别人的表上——试卷问 `kxm-exam`、题目问 `kxm-question`，全部走内部 HTTP 接口。

---

## 2. 结构调整

```
kxm-exam  (:9004)  exam_examination / exam_examination_subject
  ├─ ExamController / PaperController / PaperService
  └─ InnerExamController  GET /inner/exam/{id}      GET /inner/exam/batch   ← 新增，给 score 用

kxm-score (:9006)  exam_answer / exam_examination_record
  ├─ AnswerController  /exam/answer/**（start / save / submit / my-records / record / records / stats）
  ├─ AnswerService     判分规则在这里，但"标准答案"来自 Feign
  ├─ client/ExamClient      → lb://kxm-exam     /inner/exam/**
  ├─ client/QuestionClient  → lb://kxm-question /inner/question/**
  └─ service/{ExamGateway,QuestionGateway}  ← 把 Feign 返回值收敛成领域对象，业务层不直接见 HTTP
```

`ExamGateway` 多做了两件顺手事：

1. **批量**：成绩册一页 20 条记录，只发 1 次 `/inner/exam/batch`，不是 20 次单查。
2. **降级**：试卷被删（软删）时返回 `null`，成绩页显示"已删除的试卷"而不是 500。截图 09 里能看到这个兜底。

判分时的取题也做了同样的收敛：一页卷子按题型分组，每种题型只发一次 `/inner/question/load`，避免 N 题 N 次 HTTP。

---

## 3. 网关与启动顺序（顺序是硬要求）

```yaml
- id: kxm-question   Path=/api/exam/subject/**   # 必须排在 exam 前
- id: kxm-score      Path=/api/exam/answer/**    # 必须排在 exam 前
- id: kxm-exam       Path=/api/exam/**
```

Spring Cloud Gateway 按声明顺序匹配，`/api/exam/**` 是通配，一旦排在前面，`/api/exam/answer/**` 会被它先吃掉 → 打到 exam 上 404。F2-b 已经踩过一次，这次直接照抄顺序。

`start-all.ps1` 现为：auth → system → course → question → **exam → score** → gateway → ai（共 8 个 Java 进程 + 1 个 Python）。`stop-all.ps1` 的 targets 同步加了 `kxm-score`。

---

## 4. 验收证据

### 4.1 接口断言 `docs\F2c-check.ps1` → **21 passed, 0 failed**

| 组 | 断言 | 结果 |
|---|---|---|
| 1 服务边界 | score health UP；`exam:9004/exam/answer/my-records` 已 404 | ✅ |
| 2 网关路由 | 经 8899 调 `my-records`/`stats` 通 | ✅ |
| 3 三角色权限 | 学生看全班成绩 403；无 token 401；**教师不能参加考试** 403 | ✅ |
| 4 全链路 | 建卷 → 开始作答（卷面来自 exam）→ 续答复用记录且答案回填 → 逐题存 → 交卷 15/15 → 重复交卷被拒 → 教师复盘 3 题 | ✅ |
| 4 编码 | 中文卷名经 exam → score 两跳不变形（`examName.len=11` 且逐字相等） | ✅ |
| 5 成绩册 | 教师分页看到本次答卷；学生读他人答卷 403 | ✅ |
| 6 配置中心 | score 日志出现 `NacosConfigDataLoader` 且读到 `kxm-score.yaml` | ✅ |
| 7 数据自愈 | 脚本跑完删除自己造的答卷，库内 `rows=0` | ✅ |

### 4.2 回归

| 脚本 | 结果 |
|---|---|
| `smoke.ps1` | **15 passed, 0 failed** |
| `auth-check.ps1` | **PASS=22 FAIL=0** |
| `F2b-check.ps1` | **19 passed, 0 failed**（题库拆分没被这次改动破坏） |
| `mvn -DskipTests package` | BUILD SUCCESS，`kxm-score-1.0.0.jar` 66.4 MB |
| `npm run build` | `✓ built in 1m 8s` |

### 4.3 浏览器实测（`docs\screenshots\`）

| 文件 | 证明了什么 |
|---|---|
| `07-学生-交卷结果25分(kxm-score判分).png` | 学生答 5 题交卷，弹窗 25/25、5 题全对，逐题列出"我的答案/正确答案/得分" |
| `08-学生-我的成绩(经网关调kxm-score).png` | 学生的"我的成绩"只有自己的 1 条，统计卡 1/25/25 |
| `09-教师-成绩管理(全班含李同学).png` | 教师看到全班 3 条（含刚交卷的"李同学 示例考试 25/25"），学生看不到这一页 |
| `10-教师-答卷复盘(题目来自kxm-question).png` | 复盘弹窗逐题显示题干、我的答案、正确答案——题干与答案都是 score 通过 Feign 从 question 取的 |

> 顺带把"学生账号没有任何交卷记录"这个答辩隐患解决了：截图 08 里的记录是真实走完 开始→作答→交卷 的，不是 SQL 种的。

### 4.4 边界测试：`docs\F2c-boundary.ps1` → **38 passed, 0 failed**

主链路测试（4.1）只证明"正常流程通"，不证明"乱输入不炸"。所以另写了边界脚本，覆盖六类：

| 组 | 断言 | 关键期望 |
|---|---|---|
| 0 造数据 | 2 项 | 建判断/多选/填空/简答四道题，组一份混合卷（不限次） |
| A 开始作答 | 5 项 | 不存在的试卷 / 草稿卷 / 空卷全部拒；未交卷再点开始 = 续答同一条记录（不新建）；返回截止时间 |
| B 自动保存 | 3 项 | 存别人答卷 403；不存在的答卷拒；**不属于本卷的题目拒** |
| C 判分规则 | 15 项 | 单选大小写、多选乱序+逗号、判断"对/1"等价、填空逐空比对（带空格 / 全角竖线 / 少填一个空）、多选少选 0 分、简答待判不计分、交卷后不可改、限次卷不可重考 |
| D 查询分页 | 5 项 | 不存在的答卷拒；pageSize=1000 被夹到 500；页码越界返回空列表；按不存在试卷过滤 = 0 条；学情只算本人 |
| E 角色 | 3 项 | preview 不能看全班成绩、不能参加考试，但能看自己的 |
| F 考试时长 | 3 项 | 把 `start_time` 用 SQL 前移 2 小时模拟超时 → **超时不能再改答案**，但**仍允许交卷**（按已答计分） |

> F 组为什么用 SQL 改时间：等 60 分钟不现实，改 `start_time` 是唯一能真实复现"时长用完"的办法；这也说明了为什么超时判断必须放在服务端——前端倒计时可以被绕过。

### 4.5 边界测试查出的 4 个真问题（已修）

这一轮不是"写完就算通过"，边界脚本第一次跑就是 **30/35**，失败的都是真 bug：

| 问题 | 现象 | 根因 | 修法 |
|---|---|---|---|
| **越卷塞答案** | 提交一个不属于本卷的 `subjectId`，接口返回 200，脏答案直接入库 | `save` 只校验"是不是我的答卷"，没校验"这题是不是这卷的" | 保存前取卷面比对 `subjectId`，不在卷面就抛"该题目不属于本试卷" |
| **多空填空永判错** | 填空答案 `北京\|上海`，学生答 ` 北京 \| 上海 ` 被判 0 分 | 原实现把学生答案整体 `trim` 后，拿整串去和每个空比，多空题型必然不等 | 学生答案也按 `\|` 拆分，逐空 `trim` + 忽略大小写比对，空数不一致直接判错；顺带容忍全角 `｜` |
| **考试次数限制没实现** | `exam_examination.max_exam_cnt` 字段存在、`PaperService` 还硬编码 `setMaxExamCnt(1)`，但成绩服务从不读它 → 学生可以无限次重考 | 拆分时漏了这条业务规则 | `ExamInnerDTO` 透出 `maxExamCnt`；`start` 时统计已交卷次数，达到上限拒绝；`PaperSaveRequest`/`PaperVO` 补该字段，建卷可传 `maxExamCnt`（0 = 不限次，不传默认 1） |
| **考试时长不校验** | 卷面有 `durationMinute`、也返回了 `deadline`，但过了截止时间仍能继续改答案 | 时长只在前端倒计时，服务端没校验，改下系统时间或直接调接口就绕过了 | `save` 时拿 `record.startTime + durationMinute` 与 `now()` 比，超时只允许交卷不允许改；`submit` 不拦（保证"超时也能交"） |

修完再跑：**38/38**，且 `F2c-check` 21/21、`F2b-check` 19/19、`auth-check` 22/22、`smoke` 15/15 全部无回归；库内回到基线（2 份试卷 / 3 条答卷 / 7 道题）。

> 另外补了三个测试脚本自身的卫生问题：① `auth-check`（`$ErrorActionPreference='Stop'`）里直接调 `mysql.exe`，它往 stderr 打一行密码警告就被当成终止错误，清理整段被跳过，导致每次自检都往学生"我的成绩"里留一条"作答中"记录；② `F2b-check` 的 `Test-Path $mysql -and $rid` 把 `-and` 当成了参数；③ 函数名不能叫 `Del`（`Remove-Item` 的别名，会把参数吃掉）。现在统一用 `Start-Process` + 显式引号传 SQL，跑完库里是干净的。

---

1. **PowerShell 5.1 发中文会变 `?`**：`Invoke-RestMethod -Body $jsonString` 按 ISO-8859-1 编码，库里存成 `F2C ???????`。改成写 UTF-8 文件 + `curl --data-binary @file` 才对。
2. **PowerShell 5.1 收中文也会乱**：Spring 返回 `application/json` 不带 charset，`Invoke-RestMethod` 按 ISO-8859-1 解码，`成绩服务校验卷` 变 `æç»©...`、长度从 11 变 25。同样改走 curl + 显式 `UTF8.GetBytes`/`ReadAllText`。
   → **这两条差点让我误判成"服务端有编码 bug"**，实际是测试客户端的锅。所以断言里专门留了"中文经两跳服务不乱码"这一条，否则以后有人改配置就会悄悄回归。
3. **`-Body` 传 `byte[]` 也不可靠**：PS 5.1 不保证原样发送，别指望它。
4. **日志文件被服务进程占用**：`[IO.File]::ReadAllText` 直接抛 IOException，要 `FileStream + FileShare.ReadWrite` 打开。
5. **测试造的答卷会污染演示数据**：学生"我的成绩"里冒出"已删除的试卷"。脚本末尾必须连 `exam_answer` 一起删；这次还清了 4 条历史遗留。

---

## 6. 复现

```powershell
cd E:\大学论文\code\repo_check\kexiaomiao
$env:JAVA_HOME="C:\Program Files\Java\jdk-21.0.11"
cd backend; mvn -B -DskipTests package
cd ..; .\docs\start-all.ps1          # 8 个 Java + AI，最后自动跑 smoke
.\docs\F2c-check.ps1                 # 期望 RESULT: 21 passed, 0 failed
```

---

## 7. 下一步

F3：把 `ai/app/llm.py` 的 httpx 手写调用换成 **LangChain**（`langchain-openai` 打智谱兼容接口、`langchain-ollama` 做本地降级、`langchain-qdrant` 做检索、LCEL 串 `retriever | prompt | llm | parser`），FastAPI 六个接口签名不变。验收：grep 到真实 langchain import、同题答案带可核对引用、伪引用拦截仍生效、断网自动降级、记录改造前后延迟。