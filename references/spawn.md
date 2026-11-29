# 专属同事启动与绑定

适用：用户已确认本次任务、模型及并发方案后创建同事；恢复另须核对原进程已停止、会话记录存在及有效恢复许可。不是后台调度器，不安装 daemon，不绕过 Fog/项目信任/环境授权。

## 1. 准备与隔离

- 读取项目规则及本票将执行的脚本，完成状态表中的资源分配；本机其他会话的资源不归本专项支配。未知归属的数据库/容器/端口不 reset、drop、rm 或抢占。
- 先执行 [worktree 生命周期](worktree-lifecycle.md)的只读盘点，将新建/复用方案列入确认单。批准后：无安全复用候选才 `git worktree add -b <功能分支> <独立目录> <完整已提交SHA>`；安全复用目录则按生命周期规则新建分支和新会话。同票恢复保留原分支与会话。失败即停，不覆盖。
- 每票固定 agent/session ID（ASCII 字母数字和短横线，首尾为字母数字），每次启动分配新的 attempt ID。状态根目录位于主协调 tracker 的私有 runtime 目录，确认不会被提交；每票 session-dir 固定且独占，每次 attempt-dir 新建，权限 700。bootstrap、诊断信息不含密钥。
- 新建会话要求 session-dir 内没有旧会话记录。恢复要求原 session 文件可读且其 ID/cwd 与登记一致；只有终端进程消失但会话记录不存在时，记 blocked，不用 `--session-id` 悄悄新建。启动器锁只能防止遵循本入口的并发启动，仍须核查旧 pi 与其子任务是否存活。
- 创建 `<worktree>/.pi/remote-pi/` 并用 write 写入新配置：`{"agent_name":"<本票agent名>","auto_start_relay":true}`。仅经生命周期核查和本次批准的目录复用可更新已知旧票的 mesh 身份配置；其他不同配置先停，不复制主仓库整个 `.pi` 或 `.env`。确认 `.pi`、运行记录及会话文件不进入提交。
- 本机 remote-pi 的该开关同时控制自动加入与 relay；使用既有网络策略，不自行换 relay。需要仅本机 mesh 的环境须另确认受支持方式，不能擅自打开网络连接。
- `nodebin` 是 node 所在的 **bin 目录**（`dirname "$(command -v node)"`；启动器兼容误传二进制全路径，会自动取 dirname）、`pi_bin` 是 pi 二进制全路径（`command -v pi`）；终端依赖 `setsid/alacritty/bash/flock/ps` 缺失或图形会话不可用即 blocked；不替换为后台 print/RPC 会话。

## 2. 开新终端

两形态启动参数速查（详细配方见下）：

| | worktree 形态 | 同目录形态 |
|---|---|---|
| 命令 | `terminal-session.sh`（强制 linked worktree，主树拒跑） | `setsid -f alacritty … exec pi`（spawn.md 同目录配方） |
| nodebin | **bin 目录**（脚本校验 `$nodebin/node`） | 不适用（PATH 直接 export） |
| mesh 身份 | worktree 内 `.pi/remote-pi/config.json`（**启动前必须先建**） | `REMOTE_PI_DIRECT_CONFIG` env 逐会话注入 |
| 地址形态 | worktree 路径 `@` agent 名 | 主仓路径 `@` agent 名 |

worktree 形态启动前置清单（缺一即被启动器拒，2026-11-17 票10 实战教训）：

```text
[ ] git worktree add -b <分支> .mesh-worktrees/<票号>-<slug>/ <完整SHA>
[ ] printf '{"feature":…}' > <worktree>/.mesh-worktree.json
[ ] mkdir -p <worktree>/.pi/remote-pi && printf '{"agent_name":"<本票agent名>","auto_start_relay":true}\n' > <worktree>/.pi/remote-pi/config.json
[ ] mkdir -m 700 -p <runtime>/<票>/session <runtime>/<票>/att-N
[ ] bootstrap.md 写入 att-N
[ ] nodebin=bin 目录、pi_bin=全路径
```

按 contracts.md 的 bootstrap 模板写入绝对路径文件。调用前记录已批准的 provider、完整 model ID、thinking、session-dir、attempt-dir；不凭新会话默认模型猜测，也不加 `--approve` 自动越过项目确认。

下面各变量必须已经核实且属于本次确认单。不要把用户文本拼进 shell 命令。启动器只负责环境/锁/进程证据，不代表已经接受任务。

```bash
setsid -f alacritty --working-directory "$worktree" \
  -e env -u BASH_ENV -u ENV bash --noprofile --norc \
  "$skill_dir/scripts/terminal-session.sh" \
  "$attempt_dir" "$worktree" "$nodebin" "$pi_bin" \
  "$agent_name" "$session_id" "$provider" "$model" "$thinking" \
  "$session_dir" "$bootstrap_file" \
  >"$attempt_dir/terminal.log" 2>&1
```

- pi 的 stdin/stdout 保持终端；不要把 pi 输出重定向或 tee 到文件，否则可能变成 print 模式。`terminal.log` 只收终端模拟器自身的诊断，不是完整 pi 会话日志。
- 启动器清除父进程的 mesh 身份、daemon 标记、会话元数据及 Git 定位覆盖，显式传入 session-dir 和模型。保留图形环境、正常 provider 认证与网络策略；不得整份打印环境或把认证写进 bootstrap。
- `REMOTE_PI_DIRECT_CONFIG` 优先于磁盘配置，必须清除后使用本票配置；`PI_CODING_AGENT_SESSION_DIR` 也不能让同事误用父会话存储。
- 锁位于本票固定 session-dir；重复调用会退出且不结束旧进程。每次 attempt 都保留 wrapper/pi PID、cwd、session ID、正常退出码。收到信号/机器退出可能没有 exit-code；没有退出记录绝不等于进程已停止。

### 同目录启动配方（串行同分支链；terminal-session.sh 拒跑根目录时用）

`terminal-session.sh` 校验 linked worktree（`commondir`），主仓库根目录会拒跑。同目录形态用下述配方（2026-11-17 员工管理考勤专项四个同事实战验证）：env 清单与启动器一致，mesh 身份靠 `REMOTE_PI_DIRECT_CONFIG` 逐会话注入独立 agent 名——**不改根目录 `.pi/remote-pi/config.json`**（那是主协调会话的身份，改文件有覆盖风险，env 优先级高于磁盘且不落盘）：

```bash
setsid -f alacritty --working-directory "$repo" \
  -e env -u BASH_ENV -u ENV \
  REMOTE_PI_DIRECT_CONFIG='{"agent_name":"<本票agent名>","auto_start_relay":true}' \
  bash --noprofile --norc -c '
    unset PI_SESSION_ID PI_SESSION_FILE PI_PROVIDER PI_MODEL PI_REASONING_LEVEL \
          PI_CODING_AGENT_SESSION_DIR REMOTE_PI_DAEMON
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
          GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS
    export PATH="<nodebin目录>:$PATH"
    cd "<仓库绝对路径>"
    exec <pi绝对路径> --name <本票agent名> --session-id <本票sessionID> \
      --session-dir "<本票session-dir绝对路径>" \
      --provider <provider> --model <model> --thinking <level> "@<bootstrap绝对路径>"
  ' >"$attempt_dir/terminal.log" 2>&1
```

attempt 证据至少保留：`launch-at`（启动时间）、`terminal.log`、同事写的 `ready.json`；无启动器锁，靠串行纪律（同一 session-dir 同时只开一个 attempt）。同目录形态读写纪律见 SKILL.md §2：读可并发、写串行（一次只一个会话写仓库），分支切换由主协调仲裁。

## 凭证传递规范（已获批的测试环境凭证，如 E2E 账号）

生产凭证一律走项目 hush 授权流程，不适用本节。本节管已获批场景下把凭证安全交给同事：

- **存放**：专项 runtime 目录（如 `.scratch/<feature>/runtime/e2e-credentials.txt`，gitignored），权限 600/700；内容为结构化账号（phone/password/name），不存 token（同事自行登录换取短期令牌）。
- **原子性**：改密/发凭证与写 600 文件必须同一步原子完成——权限正确的文件落地与对外公布路径/告知同事不得分离，否则不准改。
- **传递**：bootstrap/BIND+/PRECHECK 只写**绝对路径**，永不写值；两形态通用（worktree 同事也用主树绝对路径读，不复制文件过去）。
- **禁合**：同事读后不得回显到任何消息、日志、验证报告（报告只引用 hush 名称或文件路径）；不得写入仓库/票据正文/worktree。
- **收尾**：专项结束由主协调删除或向用户明示保留；老板可随时要求清理。

## 3. 一次性启动检查与首次握手

`list_peers` 不返回调用者自身，因此状态表先登记协调者 cwd、实际 `PI_SESSION_ID` 和会话文件，mesh 地址允许 pending；从握手消息确定实际地址，不按 cwd/name 拼接。

1. 执行者收到 bootstrap 后先只读核对身份、cwd、会话 ID、基线、实际模型与批准值；读取 agent-network 并确认 mesh 工具可用。只允许提前写本 attempt 的 `ready.json`（不属于业务写操作），内容见 contracts.md。发现模式/信任/工具或模型问题写 blocked；之后等待 BIND，不主动挑选其他同事发消息。
2. 主协调执行一次**有期限的本地就绪检查**：最多 60 秒，只检查本 attempt 的 `ready.json`、`exit-code`、`error`。这是启动健康检查，不查询 mesh/LLM 回复，不做无限 sleep/定时心跳。ready 必须匹配 attempt、session、cwd、基线、实际模型；异常退出优先处理，存在 ready 也不表示仍在线。
3. ready 合格后只调用一次 `list_peers`。**BIND 发送前必须持有本 attempt 的 list_peers 完整地址行**：同目录=主仓路径@名，worktree=worktree 路径@名——两形态地址形态不同，禁止沿用上一次会话的地址模式或按 cwd/name 自行构造。**候选筛选口径**：worktree 形态按登记目录匹配；同目录形态所有会话共享 cwd，目录不能区分目标，按**登记 agent 名**（地址 `@` 后的名称部分全等，识别用途；broker 碰撞后缀 `#N` 不作甄别依据，但一旦选定，路由必须原样回显完整地址）筛选唯一候选。出现未登记的同 cwd peer 时：若按 agent 名仍唯一命中则照常，命中不唯一或无命中则退回六步链或记 blocked。候选确定后原样发送 BIND：worktree 形态走完整链（BIND→HELLO→PRECHECK），同目录串行形态可用 contracts.md 的四步简化链（BIND+→READY+）。BIND/BIND+ 正文不要求协调者自报地址（信封 from 是唯一权威，冷启动拼装必错）；如填写，只能取 audit.jsonl 自送记录实测值。执行者回执与协调者核验都以信封 from 为唯一权威：逐字复制、禁拼装。候选信息仅用于发现，不作为授权证明。
4. 执行者核对 BIND 与 bootstrap/状态表里的本次身份及批准范围一致，以真实消息 `from` 为协调者地址原样回复 HELLO，设置 `re` 为 BIND 的消息 ID。HELLO 回显绑定的协调者地址、双方 session ID、attempt 和实际工作树/模型信息。
5. 主协调核对 HELLO 与启动记录、会话文件头、进程归属，登记双方真实地址，发送 PRECHECK；核验含把 HELLO/READY+ 回显的协调者地址与原信封 from 比对，不一致立即纠正并要求重发（地址错误不修复则后续全部回执不可达）。READY → START → STARTED 后才能业务实施。attempt 是关联标识，不是密码或身份认证替代品；冲突就阻塞，不按“先到消息”抢归属。

协议顺序：`local ready → BIND → HELLO → PRECHECK → READY/BLOCKED → START → STARTED`。恢复使用已有绑定和 REJOIN；协调者地址变化时重新 BIND 核对，旧 START 不自动生效。

## 4. 失败、期限与诊断

| 观测 | 动作 |
|---|---|
| 无 wrapper.pid，终端命令报错 | blocked: terminal，检查本 attempt 的 terminal.log |
| 同路径 ≥2 个 LISTEN（`ss -xlp \| grep broker.sock`） | broker 脑裂：remote-pi `leader_election.js` 500ms 探测超时会 unlink 活 leader（源码 ~/.pi/agent/npm/node_modules/remote-pi/dist/；audit.jsonl 只记消息收发，勿当注册表；诊断先 diff 成功/失败 peer 的 remote-pi 事件）。恢复：受影响会话 `/remote-pi stop` + `/remote-pi`（单发在已入网时空转）；重负载（全量测试/db-doc）窗口缓 spawn |
| error 或 exit-code 出现 | blocked: startup/exit，报告错误与实际退出码；0 也不代表交付 |
| 60 秒无合格 ready | blocked: startup-timeout，核实 PID/启动时间/cwd/会话文件及终端提示，可能是信任弹窗、模型或 mesh 不可用；不自动重开 |
| ready 合格但 peer 不存在/歧义 | blocked: mesh，保留进程与证据，不向无关会话发消息 |
| started/ 有目录但无任何产物且 terminal.log 空、无 error/exit-code | alacritty 层静默失败（set -e/trap 未及触发）：先 `pgrep -af alacritty` 确认窗口是否真的开了，再原样重发一次；再失败按 blocked: terminal 处理 |
| BIND 已送达但未回 HELLO | binding-pending，不当作成功；记录下一次状态检查期限，默认 60 秒 |
| 握手或模型/身份不符 | blocked: identity/model，禁止 START，不自动改批准配置 |
| PID 存在但 cwd/启动时间不符 | 身份未知，不能凭 PID kill 或认为旧进程仍在 |
| 宿主机/WSL 重启后全部 peer 消失（本机 pi 进程全灭） | **批量复活**：所有同事会话记录在 session-dir 完好——逐个以**同 session-id + 同 session-dir** respawn（同目录配方，wake prompt 代替 bootstrap），会话恢复完整上下文；wake prompt 不嵌协调者地址（以消息信封 from 为准）。主协调自身也可能被重启恢复——`list_peers` 后逐个 BIND+ 重绑（地址可能已变，以当前信封为准）。

握手检查期限到达时，在协调者下一次有执行机会（处理当前工作或用户 status）单次检查并转 blocked/报告；技能没有常驻定时器，不能声称到点自动唤醒。可继续处理其他独立工作，不轮询消息。用户需要修改批准的模型/并发时重新确认；若只是解除信任或模式阻塞，先核查原进程再在原会话继续。

清理/重启只针对登记且已核实归属的进程和资源。`terminal.log` 可能含敏感错误，检查/汇报时脱敏；不要复制原始会话日志到业务仓库。不以宽泛 pkill、删除锁文件、强制移除 worktree 处理不明状态。

## 5. 失控干预阶梯（楔死会话）

同事 running 但长期无产出时按以下顺序升级，每级仅凭证据行动：

1. **探测楔死签名**：会话文件 mtime 冻结 **且** 存在 0-CPU 子进程——两者同时成立才算楔死；任一不成立则回到等待，不升级。
2. **`kill -INT <pi_pid>`**：等价于终端按 Esc——中止当前回合、会话上下文保留、排队中的 steer 在新回合可达。**steer 优先重锚**：被中止的同事以最新 steer 为准，不续跑旧计划。（2026-11-18 演练实测：SIGINT 确能中止运行中工具调用，会话日志记录 Command aborted；**会话存活与否未定论**——两次演练 pi 均随后退出且与 alacritty 静默夭折环境干扰混杂；保守假设：SIGINT 后会话可能退出，应预备 rejoin 恢复而非假设存活。）
3. **杀挂死子进程**：这不冲刷 steer，同事回合会续跑旧计划——仅当 SIGINT 无效时使用。
4. **kill pi**（会话记录保留）→ rejoin 或换会话。

护栏：升级仅凭楔死签名证据，不凭不耐烦；发信号前核实进程归属（PID/cwd/启动时间与登记一致）。
