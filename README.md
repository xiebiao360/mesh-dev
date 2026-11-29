# mesh-dev

面向多会话 AI 编码代理（Pi coding agent）的 **mesh 开发协调技能**：把一个已获准实施的任务拆成边界明确的票，通过专属 worktree 或同目录串行会话 spawn 出「同事」会话异步交付，由唯一主协调者统一核验与集成。

> 本技能以**主协调者（coordinator）**视角工作；被 spawn 的同事一律是按票生成的专属交互式终端会话，不是后台守护进程、workflow 或子代理池。

## 一图看懂 mesh-dev

![mesh-dev 协作原理泳道图：用户定义目标与授权；主协调拆票、协调并验收；专属执行会话在各自边界内工作，带证据交付。](docs/mesh-dev-overview.png)

横向看一个任务怎样从目标走到验收，纵向看责任怎样在三种角色之间传递。票 A、票 B 示例的是**按票分工**，不是固定岗位：适合并行才并行，不值得拆的任务留在当前会话。

[查看高清原图](docs/mesh-dev-overview.png) · [下载可编辑的 Obsidian Canvas](docs/mesh-dev-overview.canvas?raw=1)

## 与 DSH SuperAgent 的对比

![mesh-dev 与 DSH SuperAgent 对比：两者在工作方式、优势、不足与适用场景上的并排对照。](docs/mesh-dev-vs-superagent.png)

两者是同一问题的两种解法——用异步多代理换人的注意力，差别在于判断权放在哪里：mesh-dev 由主协调会话拆票派工、人裁决业务取舍，任意 VCS 与模型可用；SuperAgent 把判断形式化成策略，由常驻服务监听 GitHub/飞书自动接单。按仓库托管平台与合规约束选型即可。

[查看高清原图](docs/mesh-dev-vs-superagent.png) · [下载可编辑的 Obsidian Canvas](docs/mesh-dev-vs-superagent.canvas?raw=1)

## 定位

- **拆票派工**：用户已允许本地实施、且任务可拆为 ≥2 张边界明确、可独立验收、当前可并行的票时，自动建议 worktree 并行派工；纯串行链或上下文卫生需要时，免确认单使用同目录串行会话（一票一会话）。
- **协作通信**：基于 remote-pi agent mesh（`list_peers` / `agent_send`），完整握手协议（BIND → HELLO → PRECHECK → READY → START → STARTED，同目录形态可用四步简化链）。
- **状态台账**：单一 `mesh.md` 状态表锚定每票的执行/代码/集成/验收四维状态，git 提交是锚，台账是被锚定方。
- **不做的事**：不借用既有在班会话、不递归派工、不启动 workflow/子代理/守护进程、不授予环境访问/生产操作/推送发布权限。

## 架构

```text
mesh-dev/
├── SKILL.md                    # 主入口：7 节流程（协调入口→划票→spawn→门禁→异步控制→交付→集成）
├── references/
│   ├── contracts.md            # 状态表契约 + 消息模板（BIND/HELLO/PRECHECK/READY/START/…/DELIVERY/ENDED）+ bootstrap/ready.json 规范
│   ├── spawn.md                # 启动规程：worktree/同目录两形态配方、环境隔离、失败诊断表、凭证传递规范
│   ├── worktree-lifecycle.md   # worktree 留存/复用/清理生命周期 + cleanup 专门入口
│   ├── verification.md         # 验收矩阵：确定性检查 + 真实协作 E2E 场景
│   ├── verification-2026-11-12.md  # 一次真实验收的完整记录（证据/费用/未覆盖边界）
│   └── retrospective.md        # 首轮复盘（历史记录，非当前规则）
└── scripts/
    ├── terminal-session.sh     # 终端内启动器（强制 linked worktree，环境清洗+锁+进程证据）
    ├── test-terminal-session.py # 启动器单测（临时仓库+PTY+假 pi，7 用例）
    └── mesh-log.sh             # mesh.md 状态表行级更新器（add/set/stamp/list/spawn-add）
```

两种同事形态：

| | worktree 会话（并行） | 同目录会话（串行） |
|---|---|---|
| 隔离 | git linked worktree，互不干扰 | 共享主仓分支与构建产物 |
| 并发 | 确认单批准（建议 2） | 读可并发，同一时刻只有一个写入者 |
| 确认单 | 需要（任务/模型/并发） | 免（模型默认随主协调） |
| 握手 | 完整六步链 | 四步简化链（BIND+→READY+→START→STARTED） |
| mesh 身份 | worktree 内 `.pi/remote-pi/config.json` | `REMOTE_PI_DIRECT_CONFIG` 环境变量注入 |

## 安装

依赖：bash、git、[pi coding agent](https://github.com/)、remote-pi mesh（`agent-network` 技能）、Alacritty 终端、`setsid`/`flock`/`ps`、node、python3（仅测试需要）。

```bash
git clone git@github.com:xiebiao360/mesh-dev.git
cd mesh-dev
./install.sh          # 安装/更新到 ~/.agents/skills/mesh-dev
```

或手动复制：把 `SKILL.md`、`references/`、`scripts/` 整体放入 `~/.agents/skills/mesh-dev/`。

## 使用

技能按其 frontmatter 描述自动触发（无需手动 `/skill:mesh-dev`），也保留手动入口：

```text
/skill:mesh-dev <规格或票据路径>          # 准备分工，先确认接手者和开工条件
/skill:mesh-dev start <规格或票据路径>    # 在已获准范围内 spawn 派工
/skill:mesh-dev status <状态表路径>       # 读取状态
/skill:mesh-dev integrate <状态表路径>    # 核验交付并按批准方式集成
/skill:mesh-dev pause|resume <状态表路径> <票号或all>
/skill:mesh-dev rejoin <状态表路径> <票号或coordinator>
/skill:mesh-dev cleanup [状态表路径]      # 默认 dry-run 三级清理清单
```

典型流程：读规格 → 建 `mesh.md` 状态表 → 划票并出确认单（worktree 形态）→ spawn 同事（写 bootstrap → 启动器/配方开终端 → ready.json → BIND…）→ STARTED 后异步等待 → 交付核验（台账对账）→ 单点集成收口。

修改启动、握手或恢复规则后，按 `references/verification.md` 的验收矩阵验证（确定性检查必须全绿，真实协作验收单独确认模型后执行）。

## 参与开发

- 提交信息用 conventional commits（`feat:` / `fix:` / `docs:` …）。
- 改动 `scripts/` 后运行：`bash -n scripts/terminal-session.sh && python3 scripts/test-terminal-session.py`。
- 改动流程/协议文本后做 verification.md §A 的静态走查，并在 CHANGELOG.md 记录。
- 复盘类内容进 `references/`，注明日期与证据指针；历史记录不得当作当前规则。

## 仓库状态

- 本仓为 mesh-dev 技能的**权威源**（authoritative source）。
- `~/.agents/skills/mesh-dev/` 是当前运行中的安装位置；**同步切换到本仓管理待原使用中的专项收口后执行**（运行中会话依赖旧路径，避免中途换脚手架）。

### 已知 TODO

- **SIGINT 演练**：`references/spawn.md` 失控干预阶梯第 2 步（`kill -INT <pi_pid>` 中止回合/steer 冲刷）的行为预期**未实测**——下次有可牺牲会话时实测并更新该节标注（详见 CHANGELOG 0.2.0 TODO）。
