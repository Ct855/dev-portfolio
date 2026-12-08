# 2D 动作 RPG 游戏原型（Unity）

基于 Unity `2022.3.62f3c1`（Unity 2022.3 LTS）开发的 2D 横版动作 RPG 原型，包含角色状态机、多技能战斗体系与敌人动画事件联动。

## 核心脚本模块（`Assets/Scripts/`）

- **角色与状态管理**：`player/player.cs`、`player/PlayerManager.cs`、`player/Playeranimationevent.cs`、`Entity.cs`、`EntityFx.cs`
- **技能系统**：`player/Skill.cs`、`player/SkillManager.cs`、`player/CloneSkill.cs`、`player/CloneSkillController.cs`、`player/ThrowSwordSkill.cs`、`player/SwordSkillController.cs`
- **敌人与战斗表现**：`Enemy/Enemy.cs`、`Enemy/Enemy_Skeleton.cs`、`Enemy/Enemy_Skeleton_animationevent.cs`、`AttackStateBehaviour.cs`、`parallaxbackground.cs`
- **开发辅助桥接**：`Assets/Editor/UnityCopilotBridge.cs`、`Assets/Editor/CopilotSceneOpener.cs`（配合 `../unity-copilot` 使用，无需时可直接移除）

## 打开方式

1. 使用 Unity 2022.3 LTS 打开 `unity-rpg/` 目录（`Library/` 由本地首次打开时自动生成）。
2. 如在非团结引擎环境下打开且提示 `cn.tuanjie.*` 本地扩展路径缺失，可在 `Packages/manifest.json` 中移除前两条 `file:../.codely*` 依赖。
