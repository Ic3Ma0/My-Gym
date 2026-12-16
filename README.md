<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/hero-dark.png">
    <source media="(prefers-color-scheme: light)" srcset="docs/readme/hero-light.png">
    <img src="docs/readme/hero-light.png" width="100%" alt="My Gym · 下一组，练多少？离线力量训练记录">
  </picture>
  <p><strong>练前看目标，组间一键记录，练后和上次比。</strong></p>
  <p>iOS · Android · Flutter · 本机存储</p>
  <p><a href="#训练流程">训练流程</a> · <a href="#进阶规则">进阶规则</a> · <a href="#本地运行">本地运行</a> · <a href="design/muscle-orbit/">3D 实验室</a></p>
</div>

## 训练流程

### 练前 · 今天该加重吗？

打开 **Home** 看下次目标。图中平板杠铃卧推已用 80 kg 做满 24 次，下次可以试着加重。点人体图，还能查看近 7 天各肌群练了几组。

<p align="center">
  <img src="docs/readme/home.png" width="400" alt="首页的平板杠铃卧推目标已达成，右侧人体图突出显示胸肌">
</p>

### 组间 · 一键记下一组

在 **Floor** 调好重量和次数，做完点「记下」。按钮随即显示刚完成的重量和次数，休息倒计时自动开始。记错了，点「撤销」。

<p align="center">
  <img src="docs/readme/floor.png" width="400" alt="第 1 组完成，20 kg × 8 次，休息 1 分 30 秒，准备第 2 组">
</p>

### 练后 · 重量没变，也能看出进步

**Progress** 先比较工作重量。图里平板杠铃卧推涨了 14%。如果重量和组数都没变，就看总次数，多做一次也算进步。

<p align="center">
  <img src="docs/readme/progress.png" width="400" alt="平板杠铃卧推升至 80 kg，上斜杠铃卧推保持 50 kg，总次数持平">
</p>

### 页面速查

| 页面 | 在健身房怎么用 |
| --- | --- |
| **Home** | 看近 7 天的训练次数、时长和容量。点统计进入 Week，点日期查看当天记录，点下次目标看建议，点人物查看肌群。 |
| **Floor** | 选择今天要练的部位，按现有器械挑动作。热身后调整重量、点选次数，记下一组。 |
| **Week** | 右滑看前 7 天，左滑返回近期。点月份打开训练月历，点日期按场次看每组重量和次数。 |
| **Progress** | 默认比较同一动作近 8 周的工作重量，可切换到近 1 个月、3 个月、半年、1 年或全部。重量和组数相同时，看总次数有没有增加。 |
| **Me** | 管理器械、照片和示范形象，查阅 55 个动作的中文分步指导。 |

离开训练页或重启应用后仍可继续。结束训练时，成绩单会标出重量新高或次数突破，并列出每个动作的上次表现和下次目标。可通过系统分享 **1080 × 1350** 的训练卡。

## 进阶规则

假设卧推目标是 **50 kg × 3 组，每组 8–10 次**，默认增重步长为 5 kg。

| 这次完成 | 下次建议 |
| --- | --- |
| 10、10、10 | 每组都达到上限，加到 **55 kg**。 |
| 10、9、8 | 保持 **50 kg**，争取从合计 27 次做到 **28 次**。 |
| 连续两场每组都不足 8 次 | 降一档到 **45 kg**。 |

其余情况沿用原重。步长和实际负重都能手动调整，也可以给动作记下座椅高度等设置。

<details>
<summary><strong>肌群覆盖与进度怎么算？</strong></summary>

- 时长按场次累加。缺少完整起止时间时，用该场首末记组间隔估算，无法计算时显示「—」。容量是每组重量乘次数的总和。
- 每组给主练肌群计 1 组，给已标注的协同肌群计半组。每周显示目标为胸、背各 6 组，其余肌群各 4 组。
- 进度图取每场该动作最后一组的工作重量。仅在工作重量和组数都相同时比较总次数。
- 同一天的多场训练分别保存。旧版记录按本地日期归入历史训练。

</details>

<details>
<summary><strong>数据保存在哪里？锁屏时能记组吗？</strong></summary>

训练记录保存在应用私有目录，卸载可能导致数据丢失。启用通知后，可通过锁屏通知按当前重量和次数记组，回到应用后同步。训练日提醒按设备当地时间早上 8 点安排，Android 的省电策略可能影响送达时间。

</details>

## 本地运行

准备 Flutter 和对应平台的开发环境。iOS 需要 macOS 与 Xcode，Android 可使用 Android Studio 的模拟器。

```sh
git clone https://github.com/Ic3Ma0/My-Gym.git
cd My-Gym
flutter pub get
flutter devices
flutter run
```

连接多台设备时用 `flutter run -d <设备 ID>` 指定目标。运行中按 `r` 热重载，按 `R` 热重启。改动原生代码后需重新运行。

```sh
flutter analyze --no-pub
flutter test --no-pub
```

### 3D 肌群预览

[独立交互样机](design/muscle-orbit/README.md) 支持环绕、俯仰和肌群点选。克隆项目后，用支持 WebGL 2 的浏览器打开 `design/muscle-orbit/index.html` 即可体验。样机使用示例数据。移动应用独立打包同一男性网格和着色器，按本机近 7 天记录分级。点首页单个正面人物展开，单指旋转、双指缩放（1–2.5 倍）和平移，点肌群看逐组记录。肌群边界为近似分区。女性形象或 WebGL 2 加载失败时可缩放原正反面图，未注册 WebView 的平台也可展开正反面图查看明细。

## 哑铃卧推试用

在 Floor 选择平板或上斜哑铃卧推。横滑重量、次数或目标组数，点重量中央可精确输入。每次点「记下」只写入一组，目标组数和已完成组数分开。动作名旁的箭头收起或展开演示，两项动作共用本机折叠偏好。Me → 动作指导始终提供独立演示和中文步骤。Home 人物仍显示近 7 天肌群覆盖。

男性形象使用离线 3D，拖动旋转，双指缩放 1–2.5 倍，复位恢复初始视角和凳角。平板默认 0°，上斜默认 30°，调角仅用于演示，不切换动作或写入记录。女性形象和不支持 3D 的环境保留相应形象的原有动图。动作与肌群高亮为视觉示意，未获教练验收。

## 素材与许可

自有代码使用 [MIT 许可证](LICENSE)。图片、动图、品牌素材和第三方内容按各自授权使用。

- 卧推场景源自[本地原型](design/bench-motion/form/README.md)，复用 Home 的 [MakeHuman CC0 网格](design/muscle-orbit/README.md)，随包提供 [Three.js MIT 许可](assets/bench-motion/THREE-LICENSE.txt)。
- 动作指导包含自编内容和根据 [Exercises Dataset](https://github.com/hasaneyldrm/exercises-dataset) 整理的文字，保留上游编号，离线打包。上游图片和 GIF 未包含在该文字许可内，也未纳入此功能。详见[来源说明](assets/exercise-guides/SOURCE.md)和[随附许可](assets/exercise-guides/LICENSE.txt)。
- 字体使用 [Manrope](assets/fonts/manrope/OFL.txt) 和 [Barlow](assets/fonts/barlow/OFL.txt)，均附 SIL Open Font License。
