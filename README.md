<p align="center">
  <img src="docs/readme/app-icon.png" width="108" alt="My Gym 浅金色哑铃图标">
</p>

<h1 align="center">My Gym</h1>

<p align="center"><strong>杠铃归架，一键记组。</strong></p>
<p align="center">记下重量和次数，自动开始组间倒计时。<br>练完看成绩单，周末回看各肌群练了几组。</p>

<p align="center">
  <a href="https://github.com/Ic3Ma0/My-Gym/releases/latest"><img src="docs/readme/platforms.svg" alt="v1.0.16 · Android 安装包 · iOS 源码" width="274"></a>
</p>

<p align="center">
  <strong><a href="https://github.com/Ic3Ma0/My-Gym/releases/download/v1.0.16/My-Gym-17.apk" title="下载最新版 Android 安装包">下载 APK</a></strong> ·
  <a href="#快速上手">快速上手</a> ·
  <a href="#训练回顾与加重建议">训练回顾</a> ·
  <a href="https://github.com/Ic3Ma0/My-Gym/issues">反馈</a>
</p>

![平板杠铃卧推 20 kg × 8 次，记下第一组后开始 90 秒休息。Week 显示本周训练容量 12,760 kg，较上周同期下降 26.5%。](docs/readme/training-flow.png)

## 快速上手

Android 用户在[最新发布页](https://github.com/Ic3Ma0/My-Gym/releases/latest)中选择 `My-Gym-17.apk`。升级前到「个人中心 → 数据管理 → 导出完整备份」保存 JSON 文件，然后**直接覆盖安装，请勿先卸载**。

用旧版导出完整备份前，请先确认锁屏记录已合入训练日志。从 1.0.14 起可直接导出。若旧备份因同场备注错位而无法恢复，请保留原文件，升级后按[备份与恢复说明](docs/releases/1.0.14.md#备份与恢复)重试。

### 今天练胸

从 **Home** 开始训练，选「胸部」。在 **Floor** 按手边的器械挑动作，卡片上就能看到上次卧推的重量和次数。进入记组页，点动作演示就能全屏查看。

<p align="center">
  <img src="docs/readme/floor-chest.png" width="420" alt="今日训练筛出 9 个胸部动作，平板杠铃卧推上次为 20 kg × 8 次">
</p>

### 原定三组，再来一组

调好重量和次数，练完点「第 1 组」。下一组沿用刚才的数字。三组做完还有余力，点「加练一组」。记错了，展开「今日训练」里的动作就能逐组修改。

<p align="center">
  <img src="docs/readme/floor-sets.png" width="420" alt="四组卧推，每组 20 kg × 8 次，可单独调整或删除">
</p>

**同样是 20 kg，上次 31 次，这次 32 次。** 练完看成绩单，多做一次也看得见。

## 训练回顾与加重建议

本周练了 2 天、33 组，训练容量 12,760 kg，比上周同期少了 26.5%。在 **Week** 点日期或「按天看」，动作默认收起。点开某个动作，就能逐组核对重量和次数。

<p align="center">
  <img src="docs/readme/review-week.png" width="316" alt="Week 本周容量 12,760 kg，较上周同期下降 26.5%。肌群分布中胸部 13 组、肩部 9 组、二头 8.5 组">
  <img src="docs/readme/review-target.png" width="316" alt="Home 显示平板杠铃卧推 80 kg 已完成 24 次目标，Progress 显示工作重量提升 14%">
</p>

**Home** 把肌群图放在中间，下方横向显示训练目标。点首页时长可查看近 7 天的时长，精确到秒。点有训练的日期看当天成绩单，同一天练了多场，还能分别查看每场时长。

**下次卧推，要加重吗？** 图中卧推用 80 kg 累计做满了 24 次，**Home** 提示「可尝试加重」。**Progress** 显示卧推工作重量提升了 14%。

截图取自 My Gym 预览版，使用示例数据，界面可能与安装版略有不同。

---

<details>
<summary>数据与隐私</summary>
<p>训练记录保存在这台设备上。卸载应用前请先导出备份，以免丢失记录。</p>
<p>开启休息通知后，锁屏可能显示训练信息。分享训练卡前，请核对卡片内容和接收方。</p>

</details>

<details>
<summary>素材与许可</summary>
<p>自有代码使用 <a href="LICENSE">MIT 许可证</a>。图片、动图、品牌素材和第三方内容按各自授权使用。</p>
<ul>
<li>卧推场景源自<a href="design/bench-motion/form/README.md">本地原型</a>，复用 Home 的 <a href="design/muscle-orbit/README.md">MakeHuman CC0 网格</a>，随包提供 <a href="assets/bench-motion/THREE-LICENSE.txt">Three.js MIT 许可</a>。</li>
<li>动作指导包含自编内容和根据 <a href="https://github.com/hasaneyldrm/exercises-dataset">Exercises Dataset</a> 整理的文字，保留上游编号，离线打包。上游图片和 GIF 未包含在该文字许可内，也未纳入此功能。详见<a href="assets/exercise-guides/SOURCE.md">来源说明</a>和<a href="assets/exercise-guides/LICENSE.txt">随附许可</a>。</li>
<li>字体使用 <a href="assets/fonts/manrope/OFL.txt">Manrope</a> 和 <a href="assets/fonts/barlow/OFL.txt">Barlow</a>，均附 SIL Open Font License。</li>
</ul>
</details>
