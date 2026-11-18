# Changelog

本文件记录 mesh-dev 技能的显著变更。格式参照 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，版本遵循 [Semantic Versioning](https://semver.org/lang/zh-CN/)。

## [Unreleased]

### Fixed（2026-11-18 考勤专项两起事故）

- **BIND 正文地址改为可缺省**：信封 from 是唯一权威。冷启动无 audit 自送记录时按 config 推导必错（斜杠等非法 agent_name 被 broker 弃用回退 cwd 叶名，实例：`meining/liangx` 实际注册为 `@liangx`）。保留 af22830 的回执核验，正文有值时仍与信封比对。
- **spawn.md §4 新增 broker 脑裂行**：remote-pi `leader_election.js` 500ms 探测超时会 unlink 活 leader，同路径 ≥2 LISTEN 即确诊（`ss -xlp | grep broker.sock`）；恢复=受影响会话 `/remote-pi stop` + `/remote-pi`（单发空转）；重负载窗口缓 spawn；audit.jsonl 只记消息收发勿当注册表。

### Changed
- SIGINT 干预阶梯标注按 2026-11-18 演练实测更新：中止工具调用已证实，会话存活未定论（预备 rejoin）。

## [0.2.0] - 2026-11-18

### Added

- 回合纪律（SKILL.md §5 + contracts.md spawn 初始指令模板）：pi 会话结束回合后无自醒机制——阶段内自主执行；每阶段边界必须结束回合并发 [PROGRESS]（保 steer 可达）；阶段闸门保留，由协调者秒回 GO 兜底；同事停转等待的消息必须显式写「等待裁定/等待 GO」，否则视为简报、协调者不回执。
- 失控干预阶梯（spawn.md 新 §5）：楔死签名探测（会话文件 mtime 冻结 + 0-CPU 子进程两者同时成立）→ SIGINT 中止回合（steer 优先重锚）→ 杀挂死子进程 → kill pi 后 rejoin/换会话；升级仅凭证据、不凭不耐烦，发信号前核实进程归属。
- 协调者分诊（contracts.md）：收到 running 同事消息先分诊——含「等待裁定/等待 GO/选项」同回合必回，纯简报只记账不回执。
- 轻量巡检（SKILL.md §5）：协调者每个活动回合至多一次 ls 扫描 running 票会话 mtime；仅对楔死签名（冻结>15min 且 0-CPU 子进程）行动；禁止演变为轮询/守护进程。
- timeout 强制（contracts.md spawn 初始指令模板铁律）：可能堵死事件循环的调用（UI 自动化/ws/native 客户端）必须 shell 级 timeout 包裹，尺寸按操作预算；不覆盖编译类长操作。
- 凭证落盘原子性（spawn.md 凭证传递规范）：改密/发凭证与写 600 文件必须同一步原子完成，否则不准改。

### TODO

- SIGINT 演练：下次有可牺牲会话时实测 `kill -INT <pi_pid>` 对 pi 回合中止/steer 冲刷的实际行为，并更新 spawn.md 失控干预阶梯 §5 第 2 步的「未实测」标注。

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

[Unreleased]: https://github.com/xiebiao360/mesh-dev/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/xiebiao360/mesh-dev/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/xiebiao360/mesh-dev/releases/tag/v0.1.0
