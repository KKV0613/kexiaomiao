# F2-a · Nacos 配置中心接入验收

> 日期：2026-12-15 ｜ 结论：**通过**（配置下发 + 热更新 + 全服务接入 + 回归 22/22）
> 这一项此前是计划里唯一"未拍板"的技术决策（T4），因为任务书技术要求原文写了"基于 Nacos 完成统一配置管理"，不做就是漏一条硬指标。

---

## 1. 做了什么

| 层 | 改动 |
|---|---|
| Nacos 服务端（VM `192.168.100.128:8848`） | 新建 `DEFAULT_GROUP` 下 6 个配置：`kxm-common.yaml`（全平台共享）+ `kxm-auth/course/exam/gateway/system.yaml`（各服务私有） |
| `kxm-common` | 新增 `KxmCommonProperties`（`@ConfigurationProperties(prefix="kxm.common")` + `@RefreshScope`）；pom 显式引入 `spring-cloud-context` |
| 5 个服务 pom | 引入 `spring-cloud-starter-alibaba-nacos-config` |
| 5 个 `application.yml` | 加 `spring.config.import: optional:nacos:kxm-common.yaml` + `optional:nacos:<自身>.yaml`，加 `spring.cloud.nacos.config.*` |
| `kxm-system` | 新增 `GET /system/config/demo` 自检端点 |

**配置分工口径**（写进论文也说得通）：

- 地址、密码、JWT 密钥、API Key → **环境变量**（敏感 + 环境相关，不落库不进配置中心，对应任务书"API 密钥由环境变量注入不落库"）
- 分页上限、AI 服务地址、超时、AI 开关 → **Nacos**（改了要立刻生效的业务参数）

本地 `application.yml` 里**故意不写** `kxm.common.*`，这样"接口能读到值"本身就等于"配置中心生效了"。

---

## 2. 验收证据

### 2.1 配置真的下发到了每个服务（不是只有 system 一个能用）

5 个服务的启动日志里都出现 `NacosConfigDataLoader`（拉取配置）与 `NacosContextRefresher`（注册监听）：

| 服务 | 配置加载 | 刷新监听 |
|---|---|---|
| kxm-auth | ✅ | ✅ |
| kxm-system | ✅ | ✅ |
| kxm-course | ✅ | ✅ |
| kxm-exam | ✅ | ✅ |
| kxm-gateway | ✅ | ✅ |

### 2.2 配置项在生效链上

`GET http://127.0.0.1:9002/system/config/demo`：

```json
{
  "welcome": "课小喵 · 配置中心已生效（Nacos 下发）",
  "pageSizeMax": 100,
  "aiBaseUrl": "http://127.0.0.1:8000",
  "aiTimeoutMs": 30000,
  "aiEnabled": true,
  "nacosOnChain": true,
  "propertySourceNames": ["DEFAULT_GROUP@kxm-system.yaml", "DEFAULT_GROUP@kxm-common.yaml", ...],
  "beanClass": "com.kexiaomiao.common.config.KxmCommonProperties$$SpringCGLIB$$0"
}
```

`propertySourceNames` 里能看到两个 dataId 都在 PropertySource 链上，`beanClass` 是 CGLIB 代理（`@RefreshScope` 生效）。

### 2.3 热更新：改 Nacos，不重启，接口值就变

| 动作 | welcome | pageSizeMax | aiTimeoutMs |
|---|---|---|---|
| 初始（v1） | Nacos 配置中心已生效 v1 | 100 | 30000 |
| 改 Nacos 为 v2，**不重启**，等 8 秒 | …已生效 v2（热更新测试） | **200** | **45000** |
| 再改回正式文案 | 课小喵 · 配置中心已生效（Nacos 下发） | **100** | **30000** |

三个字段三次全部跟着变 ⇒ 热刷新链路（Nacos 长轮询 → RefreshEvent → `@RefreshScope` 重建）是通的。

### 2.4 没破坏已有功能（回归）

| 闸 | 结果 |
|---|---|
| 冒烟 `docs\smoke.ps1` | **14 passed / 1 failed**（唯一失败是 `frontend 5173`，本项未启动前端，非缺陷） |
| 权限 `docs\auth-check.ps1` | **22 passed / 0 failed** |
| 编译 | `mvn -DskipTests package` BUILD SUCCESS（JDK 21） |

---

## 3. 踩到的坑（写论文"问题与解决"可直接用）

**坑 1：Nacos 3.0 的旧版控制台 API 已 410，但配置读写 API 仍可用**

`GET /nacos/v1/console/server/state` 返回 `410 Gone`，提示改用 `/v3/console/server/state`；但 `GET/POST /nacos/v1/cs/configs` 仍然 200 正常。所以 **nacos-client 2.x 连 Nacos 3.0.2 服务端没有问题**（注册发现早就验证过，配置这次也验证了）。不必因为 410 就以为必须升级客户端。

**坑 2：`namespace: public` 与"不传 tenant"是同一份配置**

两种写法读出来内容一致。所以客户端写 `${NACOS_NAMESPACE:public}`、curl 发布时不带 `tenant` 参数，能对得上；不需要为"public 到底是不是空串"纠结。

**坑 3：`@RefreshScope` 刷新的是目标对象，代理对象的 `identityHashCode` 不变**

一开始想用 `beanHash` 变化来证明"刷新真的发生了"，实测不变——Spring 重建的是被代理的目标实例，代理 bean 本身稳定。**正确的判据是"字段值变了"**，不是"对象换了"。这条已写进端点注释，避免以后误判。

---

## 4. 复现方式

```powershell
# 1) 看配置是否在链上 + 当前值
curl http://127.0.0.1:9002/system/config/demo

# 2) 改配置（VM 上）
curl -X POST http://192.168.100.128:8848/nacos/v1/cs/configs `
  --data-urlencode dataId=kxm-common.yaml --data-urlencode group=DEFAULT_GROUP `
  --data-urlencode type=yaml --data-urlencode "content@kxm-common.yaml"

# 3) 等 5~10 秒，再调 1)，字段值应已变化且服务未重启
```

控制台：`http://192.168.100.128:8080`（`nacos/nacos`）→ 配置管理 → `DEFAULT_GROUP`，一眼能看到那 6 个 dataId。

---

## 5. 给后续功能的约定

- 新增业务参数：**加到 `kxm-common.yaml`**（共享）或 `kxm-<服务名>.yaml`（私有），Java 侧加字段到 `KxmCommonProperties` 或各自 Properties 类，不加 `application.yml`。
- 新增服务（F2-b 的 `kxm-question`、F2-c 的 `kxm-score`）：照抄 `spring.config.import` 两行 + `spring.cloud.nacos.config` 块，并在 Nacos 建 `kxm-question.yaml` / `kxm-score.yaml`。
- 敏感项（数据库密码、JWT secret、智谱 Key）：**一律环境变量**，不进 Nacos。
