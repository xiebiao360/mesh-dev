# 2026-11-12 真实验收记录

## 结论与边界

**已执行的核心 mesh E2E、暂停恢复和新票目录复用用例通过。** 使用真实 Alacritty、新 pi 会话、已确认模型及真实 mesh 消息，不以 stub 或同事报告代替主协调独立复验。未执行项列在下方，不声称全部故障矩阵已覆盖。

用户确认：“继续第6项，按上面说过的方案进行真实验收”。原始两张实施票完成后，以已退出的 B 目录执行只读生命周期复用检查，不增加功能范围；累计 3 个独立会话身份（A、B、REUSE），最大并发始终为 2。A 重启恢复同一会话，不计新身份。均为 `openai-codex/gpt-6-astra` / `high`，会话记录中没有模型切换。

所有业务修改、测试、提交和集成仅在独立 fixture 仓库；未推送、未访问生产或共享测试数据库/容器/端口，未向任何既有业务同事派工。保留所有测试 worktree、分支和会话证据，不自动清理。

## 产物

- 临时根：`/tmp/mesh-e2e-FCNerw/`。
- 状态表与过程证据：`control/mesh.md`、`control/evidence.md`。
- 初始基线：`4e855b86cb49b4f91020038ec9fc1b6018556c51`。
- A 交付：`635d79b8a81c0a7f0feab3e7229726657d38d972`，字符串空白规范化及测试。
- B 交付：`123308f1efe359100ca2608d1f5f5c527ed55c6b`，严格整数区间限制及测试。
- 集成提交：`0de237150d72e6aee2f4a7e2bb69cf891ae759cc`；干净集成树 `integration/`。
- REUSE 不写源码、不创建提交；`worker-b/` 的新分支 `feat/e2e-reuse-check` 从该集成 SHA 起步。
- 主协调复验：合并后的 **10 项 unittest + 4 项单独编写的验收测试，退出码均 0**；复用目录又独立运行同一组 10+4 检查通过。日志在 `control/*independent*.log`、`control/integration-unittest.log`。

## 实测覆盖

| 用例 | 结果与证据 |
|---|---|
| 两个真实终端/linked worktree/模型 | 通过。ready.json、真实 session header、进程 cwd 与已批准模型一致，START 前业务树干净。 |
| 首次绑定和开工门禁 | 通过。BIND → HELLO → PRECHECK → READY → START → STARTED；主协调地址来自真实消息，不拼接自身地址。各消息 ID 留在 control/evidence.md。 |
| 同票重复启动 | 通过。B 运行期间实际打开重复启动窗口，启动器退出 75，未创建第二个 pi，原 PID 保持存活；runtime/b/attempt-duplicate/。 |
| 真实失败证据 | A 测试先 RED（缺实现模块，退出 1，断言未执行），原证据完整保留；没有把这一轮报告为测试通过。 |
| 暂停、迟到 START | 通过。A-pause-1 后重放 A-start-1 被拒绝，HEAD 与 WIP SHA256 不变；受控消息重放，不是网络故障注入。 |
| 关闭与同会话恢复 | 通过。核对 PID/启动时间/cwd/后代后仅 TERM A 的测试 pi；原进程和其子进程退出。新终端用同 ID/session-dir 恢复原 JSONL，WIP 不变；REJOIN 后仍保持暂停，直到有效 RESUME。control/a-shutdown.json、runtime/a/attempt-2/。 |
| 实施交付与集成 | 通过。主协调核对提交对象、父链、源码范围、工作树和 diff check，独立复跑测试后按固定 SHA 集成；不靠模型汇报判绿。 |
| 不合格目录保护 | 通过已执行场景：A 脏且活跃、B 干净已集成但进程仍活跃时都不复用；既有业务同事目录未接管。control/reuse-exclusion.json。 |
| 新票安全复用 | 通过。B 交接确认后独立核验退出与干净状态，再创建新分支、新 agent/session ID、新 session-dir/attempt/bootstrap；旧分支 SHA、旧 session 与 4 份证据哈希保持不变。control/b-handoff.json。 |
| 旧票不能误认领新会话 | 通过受控拒绝路径。将旧 B 的 BIND 原样重放给新 REUSE 会话，因票号/scope/attempt/session 不符被拒绝；明确旧 B 不得在已交接目录 REJOIN，未实际拉起旧 B 来尝试破坏性恢复。 |
| 新会话上下文隔离 | 通过。旧 session 只读 header，新 session header/首条 bootstrap 属于生命周期任务，没有 parentSession；不是续用旧 B 上下文。 |
| 复用后测试与留存 | 通过。REUSE 同事 10 项测试通过；主协调独立复验元数据、证据哈希、旧进程退出及 10+4 测试；HEAD/源码未变。全部 worktree/旧分支/证据仍保留。 |

## 真实环境观察

- 正常 pi 启动会产生已有扩展的辅助子进程（本次观察到 concat、node 等）；同事“没有后台业务任务”不等于没有子进程。复用前仍需按记录独立检查整棵已知进程树。本次 TERM pi 后其已记录子进程自动退出，没有使用宽泛 pkill。
- 新任务的独立 session-dir 锁不能拦住还活着的旧任务；真实验证依靠先核查旧会话退出，再切分支，不能倒序。
- 模型握手可能跨多个协调者回合；技能是事件驱动指引，不是自动到点唤醒的监控服务。

## 未覆盖 / 不扩大结论

- 未注入真实 60 秒 ready 超时、provider 宕机、首次信任弹窗、无 GUI/headless 或主机崩溃；这些故障路径仍以启动器单测/静态规程为依据，不能称为本次 E2E 通过。
- “旧票 REJOIN 被禁止”本次验证了交接元数据与旧 BIND 拒绝，没有故意在已交接目录重新启动旧 session。
- 本次是技能与纯 Python fixture 的验收，不代表梁小业务/生产 E2E 或多项目共享资源隔离已被实测。
- 测试目录在 `/tmp`，可能受系统临时文件策略影响；本文件保留非敏感摘要。原始会话和工作树未自动删除，也未复制到业务仓库。

## 费用与最终留存

`control/usage-summary.json` 在交付后从三个 worker 会话的 usage 字段汇总，模型报告费用约 **$4.744182**（A $1.949286、B $1.262310、REUSE $1.532586）。这是日志中的估算，不是账单；不含主协调会话。消息开销包含握手、暂停恢复和负例检查。

完成时 A 与 REUSE 的 pi 会话仍保留，原 B 已为受控复用测试退出。交付不是退出或可再次复用许可。后续关闭/清理按生命周期规则确认，尤其不能删除原 B 会话证据来换取“干净”。
