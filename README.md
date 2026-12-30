<p align="center">
  <img src="docs/readme/app-icon.png" width="108" alt="My Gym 浅金色哑铃图标">
</p>

<h1 align="center">My Gym</h1>

<p align="center"><strong>杠铃归架，一键记组。</strong></p>
<p align="center">记下重量和次数，自动开始组间倒计时。<br>练完看成绩单，周末回看各肌群练了几组。</p>

<p align="center">
  <a href="https://github.com/Ic3Ma0/My-Gym/releases/latest"><img src="docs/readme/platforms.svg" alt="v1.0.17 · Android 安装包 · iOS 源码" width="274"></a>
</p>

<p align="center">
  <strong><a href="https://github.com/Ic3Ma0/My-Gym/releases/download/v1.0.17/My-Gym-18.apk" title="下载最新版 Android 安装包">下载 APK</a></strong> ·
  <a href="#快速上手">快速上手</a> ·
  <a href="#训练回顾与加重建议">训练回顾</a> ·
  <a href="https://github.com/Ic3Ma0/My-Gym/issues">反馈</a>
</p>

<p align="center">
  <picture>
    <source media="(max-width: 680px)" srcset="docs/readme/find-mobile.webp">
    <img src="docs/readme/find-wide.webp" alt="680 个内置动作。浅色图鉴按两列展示动作，炭灰图鉴点选人体背部后筛出 72 项，底部可继续搜索。">
  </picture>
</p>

**Android** 点顶部「下载 APK」安装，老用户先看[升级与备份](#升级与备份)。**iOS** 目前提供[源码](ios/)，需自行编译。

## 快速上手

### 今天练背，从高位下拉开始

在 **Home** 点「开始训练」，进 **Floor** 后点放大镜。搜 `高位下拉` 或 `pulldown` 都能找到。忘了动作名？点底部「肌群」，再点人体图上的背部。收起人体图，筛选仍然保留。

1. **选练法**　点卡片沿用上次的练法，图中是宽握。想换回普通高位下拉，点卡片右上角「5 种」，再选「高位下拉」。
2. **记一组**　做完 40 kg × 10 次，确认重量和次数后点「第 1 组」。休息倒计时自动开始，下一组沿用刚才的数字。需要再歇一会儿就点「+15 秒」。

<p align="center">
  <picture>
    <source media="(max-width: 680px)" srcset="docs/readme/log-mobile.webp">
    <img src="docs/readme/log-wide.webp" alt="上次高位下拉 40 kg × 10 次，宽握高位下拉 35 kg × 12 次。记下第一组后，休息还剩 1 分 29 秒，可增减 15 秒或跳过。">
  </picture>
</p>

- **记错了**　展开「今日训练」，点开动作，找到那一组修改或删除。
- **换动作**　点右上角的放大镜，选下一个动作，继续同一场训练。也可以把器械和部位一起搜，比如 `哑铃 胸`。
- **练完了**　点「结束训练」看成绩单。同样是 40 kg 做 3 组，上次共 30 次，这次 31 次，多做的那一次也能看见。

### 下次还练这套？

在 **Floor → 计划** 里点「新建计划」，选好动作、顺序和目标组数。已经排好今天的训练，直接点「保存今日安排」。下次从最近计划里点「使用」，可以追加缺少的动作，或替换待练动作。已练的组会保留，选错了可以立即撤销。

## 训练回顾与加重建议

**下次还用 35 kg 吗？** 图里的宽握高位下拉做了 10、11、12 次，合计 33 次。目标是 3 组，每组 12 次，所以 **Home** 显示 **33/36**。下次仍用 35 kg，先争取合计 34 次。达标后再看加重建议。

<p align="center">
  <picture>
    <source media="(max-width: 680px)" srcset="docs/readme/week-mobile.webp">
    <img src="docs/readme/week-wide.webp" alt="Week 显示本周背部 9 组、二头 4.5 组。Home 显示近 7 天训练容量和宽握高位下拉的下次目标，35 kg 做 3 组，争取合计 34 次。">
  </picture>
</p>

**为什么二头有 4.5 组？** 在 **Week** 点肌群就能看明细。主练每组算 1 组，协同每组算 0.5 组。图里 9 组背部动作都用到了二头，所以折算为 4.5 组。实际训练仍是 9 组。

**练法换了，进步怎么算？** 在 **Progress** 选时间范围，点开动作看每场记录。高位下拉的 40 kg 和宽握高位下拉的 35 kg 分开统计。练辅助引体时，同样的次数用更少的辅助也是进步，辅助配重不计入训练容量。

<sub>以上界面使用示例数据。Week 按自然周统计，Home 显示最近 7 天，两处的容量可能不同。</sub>

## 升级与备份

点 **Home 右上角齿轮 → 个人中心 → 数据管理 → 导出完整备份**，保存好 JSON 文件。升级时直接覆盖安装，**请勿先卸载或清除数据**。

<details>
<summary><strong>Android 怎么检查更新？下载页的 .bin 文件要装吗？</strong></summary>

在「个人中心 → 检查更新」下载新版，按系统提示确认安装。手动升级只需在[发布页](https://github.com/Ic3Ma0/My-Gym/releases/latest)选通用的 `.apk` 文件，`.bin` 文件供应用内更新使用。

</details>

<details>
<summary><strong>换手机怎么恢复？JSON 和 CSV 选哪个？</strong></summary>

在旧手机导出完整备份，把 **JSON** 传到新手机。结束训练后进入「数据管理 → 导入备份」，预览内容再决定如何恢复。

- **安全合并** 保留本机配置和计划库，补入新记录，跳过冲突。
- **完整恢复** 会用备份中的数据替换本机数据，包括计划库。若选错，可到「找回导入前数据」查看最近一次自动备份。
- **CSV** 适合用表格查看训练记录，不能用于恢复。

</details>

<details>
<summary><strong>旧备份提示「锁屏记录发生变化」怎么办？</strong></summary>

请保留原文件，升级后按[备份与恢复说明](docs/releases/1.0.14.md#备份与恢复)重试。使用 1.0.14 以前的版本导出时，先确认锁屏记录已合入训练日志。含计时或测量等新单位的备份，请用 1.0.15 或更新版本恢复。

</details>

## 常见问题

<details>
<summary><strong>能在 Android 锁屏上直接记下一组吗？</strong></summary>

允许通知，在「个人中心 → 训练偏好」开启「锁屏记组」。支持速记的动作会在休息通知里显示「下一组」。练完再点，应用会按当前重量和次数记一组。重量或次数变了，或者在练计时、测量类动作，请回应用记录。

</details>

<details>
<summary><strong>怎么切换深色模式、改休息时间或只看动作指导？</strong></summary>

长按首页齿轮切换外观。轻点齿轮进入个人中心，在「训练偏好」改组间休息时间，或打开「动作库与器械图鉴」查看动作指导。

</details>

<details>
<summary><strong>训练数据存在哪里？</strong></summary>

训练记录保存在本机。完整备份可能包含训练备注和器械照片，文件未加密，请妥善保管。开启休息通知后，锁屏可能显示训练信息。分享成绩单前请核对内容和接收方。

</details>

<details>
<summary><strong>代码、动作素材与许可</strong></summary>

自有代码使用 [MIT 许可证](LICENSE)。图片、动图、品牌素材和第三方内容按各自授权使用。

- 动作演示与器械模型见[素材来源](assets/motion-b/PROVENANCE.md)、[动作许可](assets/motion-b/LICENSE)和 [gym3d 许可](assets/motion-b/gym3d-LICENSE.txt)。
- 卧推场景源自[本地原型](design/bench-motion/form/README.md)，复用 [MakeHuman CC0 网格](design/muscle-orbit/README.md)，随包提供 [Three.js MIT 许可](assets/bench-motion/THREE-LICENSE.txt)。
- 动作指导包含自编内容和根据 [Exercises Dataset](https://github.com/hasaneyldrm/exercises-dataset) 整理的文字，保留上游编号，离线打包。上游图片和 GIF 未包含在该文字许可内，也未纳入此功能。详见[来源说明](assets/exercise-guides/SOURCE.md)和[随附许可](assets/exercise-guides/LICENSE.txt)。
- 字体使用 [Manrope](assets/fonts/manrope/OFL.txt) 和 [Barlow](assets/fonts/barlow/OFL.txt)，均附 SIL Open Font License。

</details>

---

<p align="center">
  <a href="https://github.com/Ic3Ma0/My-Gym/releases/latest">下载最新版</a> ·
  <a href="https://github.com/Ic3Ma0/My-Gym/issues">反馈问题</a> ·
  <a href="#my-gym">回到顶部</a>
</p>
