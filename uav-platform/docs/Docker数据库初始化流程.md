# Docker 数据库初始化流程（对照手册）

> 目标：用 `deploy/docker-compose.yml` 里的 `mysql` 服务初始化七个业务库，并确认建库、建表、种子数据都到位。
> 目录约定：`D:\工作间\26无人机维修保养与健康管理平台\uav-platform\deploy`

## 0. 执行前状态核对

| 检查项 | 命令 | 预期结果 |
|---|---|---|
| Docker 引擎是否在跑 | `docker info --format "{{.ServerVersion}}"` | 打印版本号（如 `29.9.2`）。报 `failed to connect to the docker API at npipe://...` 就是引擎没起 |
| Compose 版本 | `docker compose version` | `Docker Compose version v2.x` 或更高 |
| 本机端口是否被占 | `netstat -ano \| findstr ":8101 :8103 :3000"` | **应为空**。若 IDEA 里起着服务/前端，先停掉，否则后面 `up` 会报 `port is already allocated` |

> 本机当前 8101、8103、3000 被我之前起的一轮服务占着。执行前先在 PowerShell 里跑：
> `foreach ($p in 8101..8107+3000) { (Get-NetTCPConnection -LocalPort $p -State Listen -ErrorAction SilentlyContinue).OwningProcess | ForEach-Object { Stop-Process -Id $_ -Force } }`
> 或者直接在 IDEA 里按红色方块停掉「全部服务」和「frontend」。

## 0.5 本机当前状态（2026-11-30 16:25 实查，供对照）

跑之前先知道现在是什么样，免得分不清“我这次做的”和“之前留下的”：

| 观察项 | 实际值 | 说明 |
|---|---|---|
| `docker ps` | 9 个容器全在：uav-mysql（healthy）、uav-archive…uav-auth、uav-frontend | 之前已经用本目录 compose 起过一栈 |
| 数据卷 | `uav-platform_mysql-data` 已存在 | 所以 `init.sql` **不会再自动执行**，要重走初始化必须 `docker compose down -v` |
| 库 | 7 个 uav_ 库齐全 | 上一轮初始化成功过 |
| 表 | archive 4、auth 1、battery 2、cost 2、flight 1、inventory 4、maintenance 5 = 19 | 与第 9 步预期一致 |
| 种子/历史数据 | `uav_archive.drone` 有 3 条 | 全新卷即 3 条种子；若见到更多，说明卷里还有之前联调的数据，重跑 `down -v` 即可 |
| 宿主端口 | 8101、3000 **连不上**，`docker ps` 只显示 `8101/tcp` | 容器是早期配置创建的，没带端口发布；重新 `docker compose up -d` 会按当前文件重建并映射 |

结论：想“从零初始化”，走第 2 步 `docker compose down -v`；只想让端口通，直接第 8 步 `docker compose up -d`（compose 会重建容器）。

## 1. 进入目录并核对 compose 解析结果

```powershell
cd "D:\工作间\26无人机维修保养与健康管理平台\uav-platform\deploy"
docker compose config --services
```

**预期**：依次列出 9 个服务名

```
mysql
archive
flight
maintenance
battery
inventory
cost
auth
frontend
```

再看数据卷声明：

```powershell
docker compose config --volumes
```

**预期**：`mysql-data`（实际卷名会被 compose 项目名加上前缀，即 `uav-platform_mysql-data`，因为文件第一行是 `name: uav-platform`）。

## 2. 清空旧数据（首次初始化可跳过）

初始化脚本 `db/init.sql` **只在 `/var/lib/mysql` 为空时执行一次**。若之前已经起过 mysql，想重新走一遍初始化，必须先删卷：

```powershell
docker compose down -v
```

**预期**：

```
[+] Running 2/2
 ✔ Container uav-mysql  Removed
 ✔ Volume uav-platform_mysql-data  Removed
```

如果本来就没起过，输出可能是 `no such volume`，同样算通过。

## 3. 只启动数据库容器

```powershell
docker compose up -d mysql
```

**预期**：

```
[+] Running 2/2
 ✔ Network uav-platform_default  Created
 ✔ Container uav-mysql           Started
```

首次会先拉 `mysql:8.0` 镜像（几百 MB，慢一点），日志里能看到 `Pulling mysql ...`。

## 4. 确认容器健康

```powershell
docker ps --filter "name=uav-mysql" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
```

**预期**：状态列显示 `Up (healthy)`。刚启动时可能是 `Up (health: starting)`，等 10–30 秒再查。

也可以直接看健康检查字段：

```powershell
docker inspect -f "{{.State.Health.Status}}" uav-mysql
```

**预期**：`healthy`

## 5. 确认初始化脚本真的执行了

```powershell
docker compose logs mysql | Select-String "init process done|ready for connections"
```

**预期**：出现类似两行

```
... [Server] /usr/sbin/mysqld: ready for connections. Version: '8.0.x'
... [Entrypoint]: MySQL init process done. Ready for use.
```

`MySQL init process done` 是官方镜像执行完 `/docker-entrypoint-initdb.d/*.sql` 的标志。**这一行没有，说明 init.sql 没跑**，多半是数据卷不为空——回到第 2 步删卷重来。

## 6. 核对七个库

```powershell
docker compose exec mysql mysql -uuav -puav123 -e "show databases;"
```

**预期**：列表里必须包含这 7 个库（其余 `information_schema / mysql / performance_schema / sys` 是系统库）：

```
uav_auth
uav_archive
uav_flight
uav_maintenance
uav_battery
uav_inventory
uav_cost
```

授权也应是通的，用业务账号连其中一个库试试：

```powershell
docker compose exec mysql mysql -uuav -puav123 -e "select schema_name from information_schema.schemata where schema_name like 'uav_%';"
```

**预期**：7 行，顺序不限。

## 7. 此刻表是空的（正常）

```powershell
docker compose exec mysql mysql -uuav -puav123 -e "select count(*) as tables_now from information_schema.tables where table_schema like 'uav_%';"
```

**预期**：`tables_now = 0`。

表不是 init.sql 建的，而是各服务启动时由 JPA 的 `ddl-auto: update` 建。所以这一步看到 0 是对的，不是失败。

## 8. 启动全部服务，让表结构和种子数据落地

```powershell
docker compose up -d
```

**预期**：7 个后端容器 + 1 个前端容器启动，`docker ps` 里共 8 个 `Up`（mysql 加上这 8 个 = 9 个）。

后端首次启动要等 40–70 秒（Spring Boot 初始化 + 建表）。判断是否就绪：

```powershell
docker ps --format "table {{.Names}}\t{{.Status}}"
```

**预期**：`uav-archive` 等 7 个都是 `Up (healthy)` 或 `Up`；`uav-frontend` 是 `Up`。

## 9. 核对表结构

```powershell
docker compose exec mysql mysql -uuav -puav123 -e "select table_schema, count(*) from information_schema.tables where table_schema like 'uav_%' group by table_schema;"
```

**预期**（表名由实体类推导，以下为应有结果）：

| 库 | 表 | 数量 |
|---|---|---|
| uav_auth | sys_user | 1 |
| uav_archive | drone、policy、policy_renewal、inspection_record | 4 |
| uav_flight | flight_record | 1 |
| uav_maintenance | maintenance_plan、notice、work_order、order_part_line、fault_record | 5 |
| uav_battery | battery、charge_cycle | 2 |
| uav_inventory | part、reserve_line、reserve_record、stock_movement | 4 |
| uav_cost | cost_record、fleet_assessment | 2 |

合计 18 张。少一两张说明对应服务还没起来或启动失败，用 `docker compose logs <服务名>` 看。

## 10. 核对种子数据

```powershell
docker compose exec mysql mysql -uuav -puav123 -e "select count(*) from uav_archive.drone; select count(*) from uav_auth.sys_user; select count(*) from uav_inventory.part;"
```

**预期**：

| 查询 | 结果 |
|---|---|
| `uav_archive.drone` | 3（UAV-001 / UAV-002 / UAV-003） |
| `uav_auth.sys_user` | 5（admin、fleet、engineer、operator、battery） |
| `uav_inventory.part` | 5（P-001 ~ P-005） |

数据是各服务 `DataSeeder` 在启动时写入的，重启容器不会重复插入（有存在性判断）。

## 11. 从界面/接口确认整条链路

```powershell
curl.exe -s http://localhost:3000/archive/api/drones
```

**预期**：返回 JSON 数组，3 条无人机记录，字段含 `code`、`model`、`status`、`totalHours`。

浏览器打开 `http://localhost:3000`，用 `admin / admin123` 登录，档案页应显示 3 架无人机。

## 12. 停与清理

```powershell
docker compose stop        # 停止容器，保留数据
docker compose down        # 停止并删除容器/网络，保留数据卷
docker compose down -v     # 连数据卷一起删（下次启动会重新执行 init.sql）
```

**预期**：`down` 输出的 `Removed` 项里**不含** `Volume uav-platform_mysql-data`；`down -v` 才有这一行。

## 附 A：常见报错对照

| 报错 | 原因 | 处理 |
|---|---|---|
| `failed to connect to the docker API at npipe:////./pipe/dockerDesktopLinuxEngine` | Docker Desktop 没启动 | 启动 `D:\Docker\Docker Desktop.exe`，等托盘变绿 |
| `Bind for 0.0.0.0:8101 failed: port is already allocated` | 本机已有服务占端口 | 停掉 IDEA 里的服务再 `up` |
| `Access denied for user 'uav'@'%'` | init.sql 没执行（卷非空） | `docker compose down -v` 后重来 |
| 库里只有 `uav_archive`，缺另外 6 个 | 同上，init 脚本没跑 | 同上 |
| 表数量为 0 | 后端还没启动或启动失败 | `docker compose logs archive` 看异常 |
| 后端容器反复重启 | 连不上 mysql 或 JWT 配置 | `docker compose logs auth` / `mysql` |

## 附 B：想让 IDEA 里的服务也连这个 MySQL

compose 里的 mysql **没有映射宿主端口**（只在 `uav-platform_default` 网络内可见）。要连就加一行：

```yaml
  mysql:
    ports: ["3306:3306"]     # 新增
```

然后 `docker compose up -d mysql`。IDEA 里把运行配置的启动参数改成连本机 3306：

- 环境变量：`DB_HOST=localhost`
- 或加程序参数：`--spring.datasource.url=jdbc:mysql://localhost:3306/uav_archive?...`（各服务库名不同）

账号：`uav / uav123`，root：`root123`。注意本机 3306 若被已安装的 MySQL80 占用，要么先停那个服务，要么把映射改成 `"3307:3306"` 并用 `DB_PORT=3307`。
