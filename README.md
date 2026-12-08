# 个人开发作品集（Full-Stack · AI Agent · Game Dev）

本仓库汇集个人核心软件开发与游戏工程项目，涵盖**前后端分离微服务全栈系统**、**多模态 AI 开发辅助 Agent** 以及 **Godot / Unity 游戏工程**。

## 项目一览

| 目录 | 项目名称 | 核心技术栈 | 项目定位与亮点 |
|---|---|---|---|
| [`uav-platform/`](uav-platform/) | **无人机维修保养与健康管理平台** | Vue 3 · Vite · Element Plus · Spring Boot 3 · OpenFeign · MySQL 8 · Nginx · Docker Compose | 7 微服务一实例七库 + 12 个前端路由；Nginx `auth_request` + 自实现 HS256 JWT 统一鉴权；工单/备件/成本/飞行时长跨服务闭环 |
| [`unity-copilot/`](unity-copilot/) | **Unity Copilot（本地多模态 AI Agent）** | Python (`http.server`) · 原生 HTML/CSS/JS · OpenAI 兼容多模态 API · Windows GDI · C# Editor · PyInstaller | 零第三方 Web 框架打包 ~15MB 单文件桌面工具；Unity Editor 状态桥接 + 窗口截图；事件触发、设计档案去重与 `Ctrl+K` Diff 安全改写 |
| [`craft-spire/`](craft-spire/) | **铸融工匠 FN（2D 卡牌合成游戏）** | Godot 4.6.3 · GDScript · GLSL Shaders · Python 工具链 | 完整 Rougelike 卡牌构筑与材料熔铸玩法；包含 14 层地图路由、宝物/淬炼/熔合系统、音频管线及完整设计规格文档 |
| [`unity-rpg/`](unity-rpg/) | **2D 动作 RPG 游戏原型** | Unity 2022.3 LTS · C# | 角色战斗状态机、分身/投剑多技能系统、敌人骨骼动画事件与视差背景原型 |

---

## 各项目快速查看

### 1. [无人机维修保养与健康管理平台](uav-platform/README.md)
- 进入 `uav-platform/deploy/` 执行 `docker compose up --build -d` 可一键启动 MySQL + 7 个微服务 + 前端 Nginx 网关（9 容器）。
- 详见 [`uav-platform/README.md`](uav-platform/README.md)。

### 2. [Unity Copilot](unity-copilot/README.md)
- 复制 `unity-copilot/config.example.json` 为 `config.json` 并填入你的 API Key 与 Unity 项目路径即可源码运行（`python app.py`）或通过 `build.py` 打包为单文件 `.exe`。
- 详见 [`unity-copilot/README.md`](unity-copilot/README.md)。

### 3. [铸融工匠 FN](craft-spire/README.md)
- 使用 **Godot 4.6.3** 打开 `craft-spire/project.godot` 按 `F5` 运行；完整数值与系统设计文档已整理至 [`craft-spire/design-docs/`](craft-spire/design-docs/)。
- 详见 [`craft-spire/README.md`](craft-spire/README.md)。

### 4. [2D 动作 RPG 游戏原型](unity-rpg/README.md)
- 使用 **Unity 2022.3 LTS** 打开 `unity-rpg/` 目录即可查看场景与脚本实现。
- 详见 [`unity-rpg/README.md`](unity-rpg/README.md)。
