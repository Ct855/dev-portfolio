# 无人机维修保养与健康管理平台

微服务架构 + 前后端分离的课程项目完整实现。基于《软件建模技术》实验一（用例模型）与实验二（顺序图与协作图）的设计落地：**7 个 Spring Boot 微服务 + Vue3 前端 + MySQL + nginx API 网关（含 JWT 统一鉴权），Docker Compose 一键启动**。

## 架构

```
┌───────────────────────────────────────────────┐
│        Vue3 前端 (nginx :3000)                 │
│   登录页 → 路由守卫（无 token 强制回登录）        │
└───────────────────┬───────────────────────────┘
                    │ 统一走 nginx 网关 + JWT 鉴权
        ┌───────────┴────────────┐
        │  ① /auth/*  公开（登录/注册）│
        │  ② 其余接口 auth_request 子请求鉴活 │
        └───────────┬────────────┘
                    │
┌──────────┬────────┼─────────┬──────────┬──────────┬──────────┬──────────┐
│ 认证服务  │ 档案服务│ 飞行数据 │ 维保计划  │ 电池管理  │ 备件库存  │ 成本统计  │
│ :8107    │ :8101  │ :8102   │ :8103    │ :8104    │ :8105    │ :8106    │
│ UC11/12  │UC01/07  │ UC02  │UC03/04/06│ UC05     │ UC09     │ UC08/10  │
└────┬─────┴───┬────┴────┬────┴─────┬────┴─────┬────┴─────┬────┴─────┬────┘
     │         │         │          │          │          │          │
  uav_auth  uav_archive uav_flight uav_maintenance uav_battery uav_inventory uav_cost
                    （MySQL 8 一实例七库，database per service）

鉴权链路（UC11 登录 → 网关统一拦截）：
  前端 POST /auth/api/login ──▶ 认证服务校验 BCrypt 口令 ──▶ 签发 JWT
  之后每次请求带 Authorization: Bearer <token>
  nginx auth_request ──▶ GET /auth/api/verify ──▶ 200 放行 / 401 拒绝并返回 JSON

跨服务调用（OpenFeign，对应实验二通信图的 remote 消息）：
  飞行数据 ──审核──▶ 档案服务（原子累计）+ 维保计划（触发重算）
  维保计划 ──创建工单──▶ 备件库存（预占）  ──关闭──▶ 备件库存（出库）+ 成本统计（费用归集）+ 档案（维修次数）
  维保计划 ──作废──▶ 备件库存（释放预占）
  备件库存 ──预占──▶ 维保计划（远程查工单配件需求）
  成本统计 ──归集/评估──▶ 维保计划 + 档案 + 电池（三路远程指标）
  档案服务 ──变更状态──▶ 维保计划（校验未闭环工单）
```

每个微服务内部均为 **Controller → Service → DAO → Bean** 四层（与实验二通信图一致）。

## 登录与权限

打开 http://localhost:3000 会先进入登录页，未登录无法访问任何业务页面（前端路由守卫 + 网关双重拦截）。

**内置演示账号**（首次启动由认证服务的 DataSeeder 注入）：

| 账号 | 密码 | 角色值 | 实验一参与者 | 说明 |
|---|---|---|---|---|
| `admin` | `admin123` | `ADMIN` | 系统管理员 | 可见「用户管理」，可授权/停用/删除用户 |
| `fleet` | `fleet123` | `FLEET` | 机队管理员 | 保养计划、工单审批、成本与健康度报表 |
| `engineer` | `eng123` | `ENGINEER` | 维修工程师 | 工单执行、故障登记、可靠性分析 |
| `operator` | `op123456` | `OPERATOR` | 无人机操作员 | 飞行记录提交、审核、飞控日志导入 |
| `battery` | `bat123456` | `BATTERY` | 电池与备件管理员 | 电池评估、报废审批、备件库存 |

- 登录页可直接**注册新账号**，注册即登录，默认角色为「机务人员」
- 顶栏右侧头像下拉：**个人信息 / 修改密码 / 退出登录**
- 令牌有效期 8 小时（`JWT_TTL` 可配），过期或伪造一律 401 并自动跳回登录页
- 后端兜底校验：不能停用/降级/删除自己，系统至少保留一个启用的管理员

## 一键启动（Docker）

> 前置：安装 [Docker Desktop](https://www.docker.com/products/docker-desktop/) 并保持运行。

### 国内环境安装与加速（推荐步骤）

```powershell
# 1) 下载安装包（官方源 612MB；国内镜像站版本过旧，务必用官方直链）
#    https://desktop.docker.com/win/main/amd64/Docker%20Desktop%20Installer.exe
# 2) 以管理员身份安装（会自动启用 WSL2，需重启一次）：
#    "Docker Desktop Installer.exe" install --quiet --accept-license --backend=wsl-2
# 3) 配置国内镜像加速（写入 %USERPROFILE%\.docker\daemon.json，需 UTF-8 无 BOM）
#    已实测可用：docker.1panel.live / dockerproxy.net / docker.m.daocloud.io / hub.rat.dev
# 4) 启动 Docker Desktop，然后进入 deploy 目录一键启动：
```

### 启动

**进入 `deploy/` 目录后，用标准 Compose 命令即可**（编排文件集中在此，路径已指向 `../backend` 与 `../frontend`）：

```bash
cd uav-platform/deploy
docker compose up --build -d     # 首次构建约 5~15 分钟（Dockerfile 内已配 Maven/npm 国内镜像）
```

启动完成后：

| 服务 | 地址 |
|---|---|
| **前端（主入口）** | http://localhost:3000 |
| 认证服务 | http://localhost:8107/auth/api/me |
| 档案服务 | http://localhost:8101/archive/api/drones |
| 飞行数据 | http://localhost:8102/flight/api/records |
| 维保计划 | http://localhost:8103/maintenance/api/plans |
| 电池管理 | http://localhost:8104/battery/api/batteries |
| 备件库存 | http://localhost:8105/inventory/api/parts |
| 成本统计 | http://localhost:8106/cost/api/costs |

> 除 `/auth/api/login`、`/auth/api/register` 外，直接访问上述业务接口需带 `Authorization: Bearer <token>`，否则网关返回 401。

```bash
docker compose ps                # 查看 9 个容器状态
docker compose logs -f archive   # 看某服务日志
docker compose restart archive   # 重启单个服务
docker compose down              # 停止（数据保留在 mysql-data 卷）
docker compose down -v           # 停止并清数据（重新种子化演示数据）
```

首次启动自动注入演示数据（2 个账号、3 架无人机、2 块电池、3 条保养计划、5 种备件、历史工单等）。

## 前端开发模式（改前端代码热更新）

后端继续用 Docker 跑（见上），前端单独起 Vite 开发服务器即可热更新：

```powershell
cd frontend
npm install          # 首次
npm run dev          # Vite 起服务，已配好代理到 8101-8107
```

> 注意：Docker 的前端容器已占用 3000，若要同时跑开发服务器，先停掉它：
> `docker compose stop frontend`（在 `deploy/` 目录下执行），或换端口 `npm run dev -- --port 3100`。

生产构建（Docker 镜像内会自动执行，一般无需手动）：

```powershell
cd frontend
npm run build        # 产出 dist/，由 nginx 容器托管
```

## 技术栈

| 层 | 技术 |
|---|---|
| 前端（**独立工程**） | Vue 3 + **Vite 5** + vue-router 4 + Element Plus + axios；12 条路由按需分包；nginx 托管 `dist/` 并反向代理 7 个微服务、统一 JWT 鉴权 |
| 微服务 | Spring Boot 3.2.5 + Spring Cloud OpenFeign（REST 跨服务调用） |
| 数据 | Spring Data JPA + MySQL 8（docker）/ H2（local profile） |
| 构建 | 后端 Maven 多模块（父子 POM，一次构建 7 jar）；前端 npm + Vite；Docker 多阶段构建 |

### 前端工程（frontend/，独立搭建）

```
frontend/
├── package.json / vite.config.js / .npmrc     # Vite 工程配置（npmmirror 加速）
├── index.html                                 # 应用入口
├── nginx.conf                                 # 生产：静态托管 + API 网关 + JWT 鉴权
├── Dockerfile                                 # 多阶段：node:20 构建 → nginx:alpine 运行
└── src/
    ├── main.js                                # 装配 Element Plus / 路由 / 图标 / 共享组件
    ├── App.vue                                # 主布局 + 用户下拉（个人信息/改密/退出）
    ├── auth.js                                # 登录态存储（token / 用户信息 / 角色判断）
    ├── router/index.js                        # 12 条路由 + 登录守卫 + 管理员路由守卫
    ├── api/index.js                           # 7 个 axios 实例（自动带 Bearer，401 回登录页）
    ├── utils.js                               # 金额/日期/状态标签工具
    ├── assets/style.css                       # 全局样式（与界面原型一致）
    ├── components/                            # StatCard / BarChart / HBarChart
    └── views/                                 # 12 个页面视图（含 LoginView / UsersView）
```

前端独立命令：

```bash
cd frontend
npm install          # 依赖安装（已配 npmmirror 镜像）
npm run dev          # 开发：Vite 起 :3000，自带代理到 8101-8107（热更新）
npm run build        # 生产：产出 dist/（12 页懒加载分包）
npm run preview      # 预览构建产物
```

### 鉴权实现要点

| 环节 | 做法 |
|---|---|
| 口令存储 | BCrypt 加盐散列（`spring-security-crypto`），数据库不存明文 |
| 令牌 | 自实现 HS256 JWT（JDK `HmacSHA256` + Jackson，无第三方库），载荷含 uid/账号/姓名/角色/过期时间 |
| 签名校验 | `MessageDigest.isEqual` 常量时间比较，防时序侧信道；过期令牌直接判无效 |
| 网关拦截 | nginx `auth_request` 对 6 个业务前缀发起子请求 `/auth/api/verify`，200 放行、401 拒绝 |
| 前端拦截 | axios 请求自动加 `Authorization`；响应 401 清空登录态并跳回登录页 |
| 路由守卫 | 未登录访问任何业务路由 → 重定向 `/login?redirect=…`；`/users` 额外校验 ADMIN |
| 权限兜底 | 后端二次校验（非仅前端限制）：非管理员调管理接口 403；不能停用/降级/删除自己；至少保留一个启用管理员 |

## 功能 ↔ 用例 ↔ 微服务

| # | 用例 | 功能入口（前端侧栏） | 微服务 | 核心操作 |
|---|---|---|---|---|
| UC11 | **用户注册与登录** | 登录页 | 认证 8107 | BCrypt 校验口令 → **签发 JWT**；网关据此统一拦截 |
| UC12 | **用户与角色管理** | ⑪ 用户管理 | 认证 8107 | 用户列表/停用启用/授权管理员/删除；至少保留一个启用管理员 |
| UC01 | 无人机档案管理 | ① 无人机档案 | 档案 8101 | 查询/新增/变更状态（状态机+跨服务校验未闭环工单） |
| UC02 | 飞行时长自动累计 | ② 飞行数据 | 飞行 8102 | 提交→审核→**原子累计回写档案 + 通知维保重算** |
| UC03 | 保养周期与到期提醒 | ③ 维保计划 | 维保 8103 | 双门限重算（日历/飞行小时先到为准）、提醒转工单 |
| UC04 | 维修工单与配件更换 | ④ 维修工单 | 维保 8103 | 创建→**预占库存**；关闭→**出库+费用归集+维修累计**；作废→**释放预占** |
| UC05 | 电池健康度评估 | ⑤ 电池管理 | 电池 8104 | 充放电登记；SOH=实测/额定，分级优/良/注意/差，达阈值停用 |
| UC06 | 故障统计与可靠性 | ⑥ 故障统计 | 维保 8103 | 登记（同设备同分类 90 天≥2 次自动判重复）；MTBF/MTTR；故障状态机 待确认→已确认→已关联→已闭环 |
| UC07 | 保险与年检 | ⑦ 保险与年检 | 档案 8101 | 保单按到期日算状态；年检算剩余天数、合格恢复飞行资格 |
| UC08 | 费用与全寿命成本 | ⑧ 成本统计 | 成本 8106 | **远程归集**人工/配件；全寿命=购置+维保；导出 CSV 台账 |
| UC09 | 备件库存联动 | ⑨ 备件库存 | 备件 8105 | 预占（**远程查工单需求**）/出库（安全库存建议）/释放；缺件登记 |
| UC10 | 机队健康度报表 | ⑩ 健康报表 | 成本 8106 | **三路远程指标**；评分=档案20%+保养30%+故障25%+电池25% |

## REST 接口速查

| 微服务 | 主要接口 |
|---|---|
| 认证 | POST `/api/login`、`/api/register`（公开）、GET `/api/me`、GET `/api/verify`（网关内部）、POST `/api/password`、PUT `/api/profile`、GET `/api/users?keyword`、GET `/api/stats`、PUT `/api/users/{id}/status?status`、`/role?role`、DELETE `/api/users/{id}` |
| 档案 | GET/POST `/api/drones`、POST `/api/drones/{code}/status`、POST `/api/drones/{code}/accumulation`（远程）、`/repair`（远程）、POST/GET `/api/policies`、`/api/inspections`、GET `/api/indicators`（远程） |
| 飞行 | GET/POST `/api/records`、POST `/api/records/{id}/audit?approved` |
| 维保 | GET `/api/plans`、POST `/api/plans/recalc`、POST `/api/plans/{id}/to-order`、GET/POST `/api/orders`、POST `/api/orders/{no}/close`、`/cancel`、GET `/api/orders/{no}/requirements`（远程）、GET `/api/orders/open?droneCode`（远程）、GET `/api/metrics`（远程）、GET/POST `/api/faults`、`/api/faults/stats?from&to`、`/api/notices` |
| 电池 | GET/POST `/api/batteries`、POST `/api/batteries/{no}/cycles`、`/assess` |
| 备件 | GET `/api/parts`、`/reserves`、POST `/api/parts/reserve`、`/dispatch?orderNo`、`/release?orderNo` |
| 成本 | GET/POST `/api/costs`、POST `/api/costs/aggregate?from&to`、GET `/api/export`（CSV）、POST `/api/assessments/fleet?from&to`、GET `/api/assessments` |

> 各微服务的 context-path 即前缀：`/auth`、`/archive`、`/flight`、`/maintenance`、`/battery`、`/inventory`、`/cost`。
> 认证服务的 HTTP 状态码约定：401 未登录/令牌无效，403 权限不足，400 业务校验失败（纯文本消息）。

## 目录结构

按用途分层：**代码（backend / frontend）、部署（deploy）、数据脚本（db）、文档（docs）**。

```
uav-platform/
├── README.md                     # 本文件（项目说明）
├── docs/
│   └── DOCKER-安装状态.md         # Docker 安装/迁移/502 修复完整记录
├── backend/                      # ===== 后端代码（7 个微服务）=====
│   ├── pom.xml                   # Maven 父 POM（一次构建出 7 个 jar）
│   ├── settings.xml              # 阿里云 Maven 镜像（构建加速）
│   ├── Dockerfile                # 多阶段：maven 编译 7 jar → temurin JRE 运行
│   ├── .dockerignore
│   ├── auth/                     # 认证授权微服务（UC11/12）：JWT + BCrypt + 用户角色
│   ├── archive/                  # 无人机档案微服务（UC01/07）
│   ├── flight/                   # 飞行数据微服务（UC02）
│   ├── maintenance/              # 维保计划微服务（UC03/04/06）
│   ├── battery/                  # 电池管理微服务（UC05）
│   ├── inventory/                # 备件库存微服务（UC09）
│   └── cost/                     # 成本统计微服务（UC08/10）
│       每个服务内部：Controller → Service → DAO → Bean 四层
├── frontend/                     # ===== 前端代码（独立 Vue3 + Vite 工程）=====
│   ├── package.json / vite.config.js / .npmrc
│   ├── index.html
│   ├── Dockerfile                # 多阶段：node 构建 → nginx 托管
│   ├── nginx.conf                # 静态托管 + API 网关路由（运行时动态解析上游）
│   └── src/
│       ├── main.js / App.vue     # 装配 Element Plus / 路由 / 图标 / 主布局
│       ├── router/index.js       # 12 条路由（懒加载，含登录与用户管理）
│       ├── api/index.js          # 7 个 axios 实例（每微服务一个）
│       ├── utils.js              # 金额/日期/状态标签工具
│       ├── assets/style.css      # 全局样式（与界面原型一致）
│       ├── components/           # StatCard / BarChart / HBarChart
│       └── views/                # 12 个页面视图（*.vue）
├── deploy/
│   └── docker-compose.yml        # ===== 部署：9 容器编排（唯一启动入口）=====
└── db/
    └── init.sql                  # 七库初始化 + 授权
```

> 说明：两个 `Dockerfile` 分别放在各自模块目录下（`backend/`、`frontend/`），因为 Docker 要求
> `.dockerignore` 必须位于构建上下文根目录；`deploy/docker-compose.yml` 通过
> `context: ../backend`、`context: ../frontend` 引用它们。

## 已验证的跨服务链路（本地 E2E 实测）

1. **UC02 审核**：提交 2.5h/3 架次 → 审核通过 → 档案 326.5→329.0h、215→218 架次 ✅ + 维保计划自动重算 ✅
2. **UC04 全链路**：创建工单（电机×1+桨叶×2）→ 预占 RS00001 ✅ → 关闭（4.5h）→ 出库金额 1960 元 ✅ → 成本台账人工 360 + 配件 1960 ✅ → 档案维修次数 +1 ✅
3. **UC08 归集**：远程取 2 张已关闭工单 → 人工 880 + 配件 5160 + 购置 354000 → 全寿命成本 360040 ✅
4. **UC10 评估**：三路指标（机队 3 架/故障 3 重复 1/计划 3 逾期 0/电池 SOH 均值 89.5%）→ 评分 82.4（良）✅
5. **UC01 状态机**：有未闭环工单 → 拒绝变更 ✅；作废释放后 → 允许 ✅；报废不可逆 ✅
6. **UC09 缺件**：飞控模块要 10 件可用 6 → 拒绝预占 + 缺件登记 + 补货建议 ✅

### 鉴权链路验证（两轮全部通过：27 项 + 23 项）

| 场景 | 期望 | 结果 |
|---|---|---|
| 无令牌访问 `/archive/api/drones` | 401 | ✅ |
| 错误密码登录 | 400 | ✅ |
| `admin/admin123` 登录 | 200 + JWT（有效期 8h） | ✅ |
| 带令牌访问业务接口 | 200 | ✅ |
| 注册新用户 | 200 + 令牌，角色自动为 USER | ✅ |
| 重复账号 / 密码过短注册 | 400 | ✅ |
| 普通用户调管理员接口 | 403 | ✅ |
| 管理员列出用户 / 统计 | 200 | ✅ |
| 停用后该用户登录 | 400（已停用） | ✅ |
| 重新启用后可登录 | 200 | ✅ |
| 管理员停用自己 | 403 | ✅ |
| 外部访问 `/auth/api/verify` | 403（仅网关内部） | ✅ |
| 伪造签名 / 非法格式令牌 | 401 | ✅ |
| 7 个微服务带令牌经网关访问 | 全部 200 | ✅ |
| 带令牌创建工单（写操作） | 200 | ✅ |
