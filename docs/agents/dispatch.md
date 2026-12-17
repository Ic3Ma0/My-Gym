# My Gym 调度接入

继续在主目录运行 `python3 tools/dispatch.py`，执行会话在绑定工作树按启动词调用主目录脚本认领。共享核心和[调度手册](../../../Super-Codex/GUIDE.md)位于主仓库同级的 `Super-Codex` 仓库。独立工作树可通过 Git 公共目录定位主仓库，再从其父目录查找手册。缺少共享仓库时先恢复，勿新建台账或复制旧核心。

项目策略在 `tools/dispatch_project.py`。沿用 Git 公共目录内的 `45lb-dispatch.sqlite3`、`45lb-delivery.lock`、`45lb-patrol.lock` 和 `GYM_` 交付环境，保持心跳暂停。总指挥按 `CLAUDE.md` 和通用手册接单，项目需求仍遵循[任务管理约定](issue-tracker.md)。

原单补充用 `supplement <id>` 核实后追加。新需求看 plan 的 route，空闲复用原独立工作树，忙碌按 `request.arguments` 分叉新工作树并凭 ticket 绑定，无匹配新建会话和独立工作树。所有写任务含小改均适用。只读用 `--readonly`。文件重叠并行开发，只有真实依赖使用 `--after`。

复用时自动同步范围内有主线或连续验收证据的版本，同步提交不计入交付。来源不明或并发变化先停，不能用 `--reason` 跳过。使用[桌面补查与回执](../../../Super-Codex/GUIDE.md#桌面补查与回执)的 desktop 入口，cwd 指向 My Gym 主目录，script 设为 cwd + '/tools/dispatch.py'。先查 candidates，来源未加载时指定 --follow 自动补查只读元数据。空闲可省略 activeFlags，队列、审批和上轮仍须核实。双端状态未知先保留原会话，待状态明确再查，不强制唤醒。

仅在用户明确授权后执行带 --send 的 plan、activate、bind 或已绑定的 send。入口从当前预留核对目标、刷新状态、发送一次并自动登记原生回执。按[原生回执判定表](../../../Super-Codex/GUIDE.md#原生回执判定表)合并所有来源，冲突一律记 unknown，保留迟到认领。不手填结论，不重用旧线程变量。先认领的任务保留 claimed，结果不明只查台账，回执登记失败只补登记，禁止重发。交付锁内直接运行 `python3 tools/test_dispatch.py`，测试夹具自行隔离外层交付环境，保留真实交付锁和本地核对要求。

执行端在独立工作树提交，主目录 review 后用 `deliver <id> bash -eu` 持锁增量整合和复测。中断先用 `recover <id>` 核查已整合状态与断点，已整合的用 `deliver --resume <id> bash -eu`。同文件不同位置可串行整合，真实冲突保留双方并 blocked。任何端未核验须 blocked。

## 应用交付检查

每次产品开发（含新功能、修复、界面调整和小改）均按[产品设计](../../CLAUDE.md#my-gym-产品设计)验收。仅文档、工具、设计预览可用 `done <id> '<整合与验证>' --exempt tools`（按实际选 docs、tools、design）。只读任务无需选项。

1. 在主目录的 `deliver` 锁内核对原有记录，执行 `flutter analyze --no-pub` 和 `flutter test --no-pub`。需要时先按预览脚本离线准备依赖。
2. 运行 `python3 tools/dispatch.py simulator <id>`。命令沿用交付锁，独立调用时也会取锁。它检查本轮差异已整合，使用 `.worktrees/双端预览.command --check` 定位模拟器，从主目录构建两端调试包。核对包名、iOS 独立容器和 Pixel 后，依次原位安装、启动并截图。体验版只改临时副本的标识和显示名后重签，Android 使用 `install -r`。禁止卸载或清数据。容器 UUID 迁移可接受，按包名比对训练数据、偏好、锁定记录、bench-collapsed.txt 和 today-plan.json。
3. 成功后从输出或 `watch <id>` 取本轮 `run` 和 `captures`。在 iOS 普通版、体验版和 Android 上逐端按派单场景实操，对照预期反馈核验功能体验和 UI/UX，逐一打开截图实看。无可见变化也要确认受影响路径的两类体验均无回退。任一项未通过或未核验须登记具体阻塞，全部通过才执行 `python3 tools/dispatch.py done <id> '<交付记录>' --simulators <run> --viewed`。截图只能证明已采集，不能代替人工核验。交付记录与 `done` 证据共用以下模板。

   `整合与测试 <结果>｜场景 <操作 → 预期反馈>｜功能体验 <结果及依据>｜UI/UX <结果及依据>｜三端实看 <各端结果及截图位置>`
4. 回执绑定任务、验收轮次、提交、主目录源码指纹、设备及截图文件。再次运行会使先前回执失效，即使本次中断。缺图、文件变化、返工或源码变化均须重新交付。失败按上节登记具体阻塞，勿使用旧截图结项。

## 本地交付核对

在绑定工作树自测并提交后，从主目录执行 `python3 tools/dispatch.py review <id> '提交与自测证据'`。所有任务均由共享核心在本地核对，独立模型 Reviewer 已停用，无自动模型调用、审批或三轮限制。详见[共享手册](../../../Super-Codex/GUIDE.md#本地交付核对)。

`watch <id>` 可查本轮 local_review 和已有历史 panel。旧阻塞不会自动解除。验收期间提交变化时，先 resume，再自测并重新 review。交付锁、整合复测和三端安装、截图、实看与回执要求不变。仅文档、工具或设计预览可按原条件使用 --exempt。
