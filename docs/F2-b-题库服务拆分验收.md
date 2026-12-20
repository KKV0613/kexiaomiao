# F2-b · 题库服务（kxm-question）拆分验收

> 日期：2026-12-15 ｜ 结论：**通过**（19/19 接口断言 + 15/15 冒烟 + 22/22 权限 + 前端构建 OK + 2 张浏览器实测截图）
> 服务清单从 7 个变 8 个：网关 + auth + system + course + **question(新)** + exam + score(待 F2-c) + AI

---

## 1. 为什么要拆（不是为拆而拆）

任务书研究内容写的是"用户 / 课程 / 题库 / 测验 / 成绩"五个业务域。拆题库的真实动机有两个：

1. **题库被两边读**：组卷（exam）要取题干和分值，判分（exam）要取标准答案，将来 AI 评分（score）还要把标准答案喂给模型当评分依据。留在 exam 里，等于成绩服务必须直连 `kxm_exam` 库的题目表——那就是"分布式单体"，白拆。
2. **题库写操作权限更严**：只有管理员/教师能改题，学生连读都不该读（要读只能读自己卷面）。独立服务后这条边界由网关 + 角色拦截器两头卡。

## 2. 拆完的结构

| 服务 | 端口 | 库 | 职责 | 是否持有题库表 |
|---|---|---|---|---|
| kxm-question | **9005** | kxm_exam | 五类题型 CRUD、分类、统计、随机抽题 | ✅ 独占 |
| kxm-exam | 9004 | kxm_exam | 组卷、卷面、发布、作答、判分、成绩 | ❌ 已清空 |

**内部契约**（`/inner/question/**`，不在网关路由里，只能集群内访问）：

| 方法 | 路径 | 用途 |
|---|---|---|
| GET | `/inner/question/{type}/{id}` | 取单题（判分取标准答案） |
| POST | `/inner/question/batch` | 按题型批量取（装卷面，可指定是否带答案） |
| POST | `/inner/question/load` | 按 id 混合取（索引表反查题型） |
| GET | `/inner/question/random?type=&count=` | 随机抽题 id（组卷用） |
| GET | `/inner/question/stats` | 题库概览 |

**外部契约不变**：`/api/exam/subject/**` 经网关仍打到原来的 URL，前端一行没改。

## 3. 网关路由顺序（一个必须记住的坑）

```
1) /api/exam/subject/**  → lb://kxm-question   ← 必须先声明
2) /api/exam/**          → lb://kxm-exam
```

Spring Cloud Gateway **按声明顺序匹配**。如果把 `/api/exam/**` 放前面，题库请求会被 exam 抢走并返回 404。

## 4. 验收结果

### 4.1 接口断言 `docs\F2b-check.ps1`（19 项）

| 组 | 项 | 结果 |
|---|---|---|
| 服务独立 | question health / exam 已无题库接口 | ✅ UP / ✅ code=404 |
| 网关路由 | 题库统计、分页、分类 | ✅ single=5 total=8 |
| 权限 | student 访问题库 403、无 token 401 | ✅ / ✅ |
| 写操作 | 新增判断题、统计随之 +1 | ✅ id 落库 |
| 组卷 | 随机组卷、卷面 3 题 15 分、教师见答案、学生不见答案 | ✅ 全部 |
| 判分链路 | 开始作答 → 保存 → 交卷 → **15/15 全对** → 教师复盘 3 条 | ✅ |
| 清理 | 测试题删除、统计回落 | ✅ |

### 4.2 三闸

| 闸 | 结果 |
|---|---|
| `docs\smoke.ps1` | **15 / 15 PASS**（含前端 5173） |
| `docs\auth-check.ps1` | **22 / 22 PASS** |
| `docs\F2b-check.ps1` | **19 / 19 PASS** |
| `npm run build` | ✅ `built in 30.91s` |

### 4.3 浏览器实测

| 图 | 内容 |
|---|---|
| `screenshots\05-教师-题库页(经网关调kxm-question).png` | 教师登录 → 题库管理：单选 5 / 判断 1 / 简答 1 / 共 7 题，表格正常出数据（数据来自新服务） |
| `screenshots\06-学生-答题页(题目经Feign取自kxm-question).png` | 学生 → 试卷与考试 → 开始答题：判断题 5 分 + 简答题 10 分正常渲染（题目由 exam 通过 Feign 从 question 取回） |

另：学生直访 `/subjects` 仍被重定向到 `/403`（前端路由守卫），菜单里也没有"题库管理"。

## 5. 本轮踩到的坑（可直接写进论文"问题与解决"）

**坑 1：拆服务后"题目表"删了，但代码还在 select**
`PaperService.randomPick()` 原来直接 `choiceMapper.selectList(...)` 抽单选题。表搬走后编译不过。改成向题库服务要 id（`/inner/question/random`），随机逻辑留在题库侧——**不要把"随机抽题"实现成"拉全表再洗牌"**，那是把数据库搬到网络上。

**坑 2：路径不存在会被全局异常处理器吞成 500**
`Result` 风格下，`Exception.class` 兜底把 404 变成了 `code=500`，排查时极误导（"接口搬走了"和"服务内部炸了"看起来一样）。已在 `GlobalExceptionHandler` 加 `NoResourceFoundException → 404`。

**坑 3：`@RefreshScope` 的 bean 哈希不变 ≠ 刷新失败**
F2-a 里想用 `identityHashCode` 证明热更新，实测不变：Spring 重建的是被代理的目标对象，代理本身稳定。判断依据只能是**字段值变了**。

**坑 4（工程细节，省下次的半小时）**
- 用 PowerShell 正则替换 pom 时，`$anchor` 里带了 `\s*` 字面量被写进 XML，导致 `Non-parseable POM`；改 `String.Replace` 精确替换。
- `.ps1` 脚本改写后必须保留 **UTF-8 BOM**，否则 `powershell.exe`（5.1）按 GBK 读，中文把字符串引号吃掉，报"字符串缺少终止符"。
- 测试脚本里别把函数命名成 `H`：PowerShell 里 `H` 是 `Get-History` 的别名，`-Headers (H $token)` 会变成历史查询报错。
- Vite 默认只监听 `localhost`（本机解析成 `::1`），`127.0.0.1` 连不上；给脚本加 `--host 127.0.0.1`。

## 6. 自检脚本自身也要幂等

`auth-check.ps1` 以前每次运行都会往题库塞一道"权限自检：地球是圆的"、往试卷列表塞一张"权限自检卷（可删）"，跑十次就多十行垃圾。已改为**创建后用 `DELETE` 删掉**，并清理了历史遗留的 4 道题 + 4 张卷。演示数据恢复为：2 张试卷（25 分 / 15 分）、2 条答卷（25/25、5/15）、题库 7 题。

## 7. 复现

```powershell
# 一键起（顺序：auth → system → course → question → exam → gateway → ai）
powershell -File .\docs\start-all.ps1

powershell -File .\docs\smoke.ps1        # 15 项
powershell -File .\docs\auth-check.ps1   # 22 项
powershell -File .\docs\F2b-check.ps1    # 19 项

# IDEA 里跑：新增 Run Configuration → Maven/Spring Boot → 主类
# com.kexiaomiao.question.KxmQuestionApplication（:9005）
```

## 8. 下一步（F2-c）

拆 `kxm-score`（:9006）：把 `AnswerController` + `AnswerService` + 答卷/作答实体迁出 exam，exam 只保留组卷与卷面。判分改成"score 拿卷面 + 向 question 要标准答案"。同样先跑 19 项 + 三闸再报。