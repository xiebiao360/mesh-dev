# Changelog

本文件记录 mesh-dev 技能的显著变更。格式参照 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，版本遵循 [Semantic Versioning](https://semver.org/lang/zh-CN/)。

## [Unreleased]

## [0.1.0] - 2026-11-18

### Added

- 初始导入：从运行中的 `~/.agents/skills/mesh-dev/` 快照（skill-snapshot@2026-11-18）整体仓库化，含第一轮已实施的改进。
- `SKILL.md`：mesh 开发协调主入口——单一协调入口、并行范围划分（worktree/同目录两形态）、spawn 派工、开工门禁、异步执行与断线恢复、交付核验（台账对账）、单点集成收口。
- `references/contracts.md`：mesh.md 状态表契约与全套消息模板（BIND/HELLO/PRECHECK/READY/START/STARTED/PAUSE/RESUME/DELIVERY/ENDED）、同目录四步简化链、bootstrap 与 ready.json 规范。
- `references/spawn.md`：专属同事启动规程——worktree 与同目录两形态配方、启动前置清单、环境隔离与清洗、失败诊断表、已获批测试凭证传递规范。
- `references/worktree-lifecycle.md`：worktree 留存/复用/清理生命周期与 `/skill:mesh-dev cleanup` dry-run 入口。
- `references/verification.md` + `verification-2026-11-12.md`：验收矩阵（确定性检查 + 真实协作 E2E 场景）与一次完整真实验收记录。
- `references/retrospective.md`：首轮协作复盘（历史记录）。
- `scripts/terminal-session.sh`：终端内启动器（强制 linked worktree、父环境清洗、session-dir 锁、attempt 证据留存）。
- `scripts/test-terminal-session.py`：启动器单测（一次性临时仓库 + PTY + 假 pi，7 用例）。
- `scripts/mesh-log.sh`：状态表行级更新器（add/set/stamp/list/spawn-add）。
- 仓库基建：README（定位/架构/安装/使用/参与开发）、CHANGELOG、MIT LICENSE、.gitignore、install.sh。

[Unreleased]: https://github.com/xiebiao360/mesh-dev/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/xiebiao360/mesh-dev/releases/tag/v0.1.0
