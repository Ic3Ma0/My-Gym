<div align="center">
  <img src="assets/brand/one-more-set.png" alt="" width="84">
  <h1>My Gym</h1>
  <p><strong>上次推了多少？今天再多做一次。</strong></p>
  <p>离线力量训练记录 · iOS &amp; Android · Flutter</p>
  <p><a href="#训练流程">训练流程</a>　·　<a href="#进阶规则">进阶规则</a>　·　<a href="#本地运行">本地运行</a>　·　<a href="design/muscle-orbit/">3D 实验室</a></p>
</div>

<p align="center">
  <img src="docs/screenshots/home.png" width="24%" alt="首页显示近七天训练次数、肌群覆盖和日历">
  <img src="docs/screenshots/set.png" width="24%" alt="高位下拉训练中，记录 50 公斤 9 次">
  <img src="docs/screenshots/week.png" width="24%" alt="一周训练日历与各肌群训练量">
  <img src="docs/screenshots/progress.png" width="24%" alt="近八周各动作的工作重量与次数变化">
</p>

## 训练流程

**练前看目标，组间记重量，练后看进步。** 打开 My Gym 就能看到最近练过哪些肌群。点一下人体图查看具体动作，或者直接接着上次没做完的训练。

| 页面 | 在健身房怎么用 |
| --- | --- |
| **Home** | 看近 7 天的训练次数，点日期回看当天记录，点肌群查看近期训练量。 |
| **Floor** | 选择今天要练的部位，按现有器械挑动作。热身后调整重量、点选次数，记下一组。 |
| **Week** | 切换肌群图和场次记录。一天练两次，两场独立计组。 |
| **Progress** | 比较同一动作近 8 周的工作重量。重量和组数相同时，看总次数有没有增加。 |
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

[独立交互样机](design/muscle-orbit/README.md) 支持环绕、俯仰和肌群点选。克隆项目后，用支持 WebGL 2 的浏览器打开 `design/muscle-orbit/index.html` 即可体验。样机使用示例数据，尚未接入移动应用。

## 素材与许可

自有代码使用 [MIT 许可证](LICENSE)。图片、动图、品牌素材和第三方内容按各自授权使用。

- 动作指导包含自编内容和根据 [Exercises Dataset](https://github.com/hasaneyldrm/exercises-dataset) 整理的文字，保留上游编号，离线打包。上游图片和 GIF 未包含在该文字许可内，也未纳入此功能。详见[来源说明](assets/exercise-guides/SOURCE.md)和[随附许可](assets/exercise-guides/LICENSE.txt)。
- 字体使用 [Manrope](assets/fonts/manrope/OFL.txt) 和 [Barlow](assets/fonts/barlow/OFL.txt)，均附 SIL Open Font License。
