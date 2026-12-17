# My Gym

**上一组做了多少，下一组练多少。** My Gym 是一款 iOS 和 Android 力量训练记录工具。训练记录、计划和偏好保存在设备上，离线也能记组、看动作和回顾进度。

[下载 Android 通用 APK](https://github.com/Ic3Ma0/My-Gym/releases/latest) · [1.0.3 更新说明](docs/releases/1.0.3.md) · [全部版本](https://github.com/Ic3Ma0/My-Gym/releases)

## Floor · 从第一组到下一组

<p align="center">
  <img src="docs/readme/press-light.png" width="31%" alt="浅色训练页，站姿杠铃推举的动作演示和记组按钮">
  <img src="docs/readme/rest-light.png" width="31%" alt="第二组后的休息计时和右侧跳过按钮">
  <img src="docs/readme/press-dark.png" width="31%" alt="深色训练页，返回站姿杠铃推举准备下一组">
</p>

1. 选动作，调好重量和次数。上方分段条每段代表一组，点它就能改目标组数。
2. 做完点一次「第 1 组」。休息自动计时，可以暂停、加减 15 秒，或点右侧跳过。跳过后直接回到动作演示和下一组，不再闪出加载提示和上一组的完成反馈。
3. 刚记错可以点撤销。稍后展开「今日训练」，也能逐组修正、删除或补记。也可从 Floor 首页点开今天已练的动作，修改重量和次数、删除单组，或移除今天这个动作的全部记录。移除后可撤销。
4. 达标后点「加练一组」，进度条会多一个灰色段。做完再点记组，灰色才变金，原目标不变。

Android 可在通知栏查看休息进度。暂停、继续和调整时间会同步，倒计时自然结束时提醒一次，跳过则不提醒。声音、振动与提醒时机受通知权限和系统后台策略影响。

训练页保留「看指导」，撤掉了右上角的三点菜单和器械设置弹窗。在 **Me** 仍可管理可用器械和自定义器械。

## 看动作，也看训练进度

<p align="center">
  <img src="docs/readme/library-light.png" width="31%" alt="动作指导中的部位分类和动作列表">
  <img src="docs/readme/guide-light.png" width="31%" alt="动作指导与中文步骤">
  <img src="docs/readme/update-dark.png" width="31%" alt="Android 深色主题下的版本和检查更新入口">
</p>

- **动作指导** 支持按部位浏览、搜索和器械筛选。男性示范形象目前有 **17 个离线 3D 动作**，包括站姿杠铃推举、杠铃俯身划船、卧推、深蹲和引体向上。可拖动旋转、双指缩放。[完整动作清单](lib/exercise_motion.dart)以外的动作、女性形象及不支持 3D 的环境使用常规示范。动作和肌群高亮仅作示意。
- **Home** 显示近 7 天的训练次数、时长和容量。点人体图查看肌群记录，点下次目标了解建议。
- **Week** 按日期和场次回看每组重量、次数。**Progress** 比较同一动作的工作重量，重量和组数没变时再看总次数。
- **Me** 可切换浅色、深色或跟随系统。离开训练页或重启后仍可继续训练。

## Android 安装与更新

首次安装请从本仓库的 [最新稳定版](https://github.com/Ic3Ma0/My-Gym/releases/latest) 下载 APK，按系统提示确认安装。旧调试版与正式版签名不同，无法直接覆盖。**卸载或清除数据会丢失本地记录，请先保存需要的资料。**

使用 1.0.1 正式版或更新版本时，打开 **Me → 检查更新**，查看说明和大小，点「下载更新」。校验通过后点「安装更新」，在系统中确认。若提示授权，请允许 My Gym 安装应用，返回后再点「安装更新」。同签名升级保留本地记录和偏好。

1.0.1 和 1.0.2 升级时仍用单连接下载通用包。从 1.0.3 开始，后续更新优先匹配设备架构，支持分段下载和断点续传，也可切换到通用包。手动安装请选择唯一的 .apk，其他 .bin 文件供应用自动选择。

启动时低频检查 GitHub Releases，有新版时入口显示红点。检查和下载需要网络，不上传训练内容。iOS 没有 APK 更新入口。

## 本地运行

需要 Flutter、Dart 和目标平台的开发环境。iOS 构建需要 macOS 和 Xcode。

```sh
git clone https://github.com/Ic3Ma0/My-Gym.git
cd My-Gym
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter run
```

默认运行调试版。正式版需要维护者的签名文件，仓库不包含私钥。

## 素材与许可

自有代码使用 [MIT 许可证](LICENSE)。图片、动图、品牌素材和第三方内容按各自授权使用。

- 卧推场景源自[本地原型](design/bench-motion/form/README.md)，复用 Home 的 [MakeHuman CC0 网格](design/muscle-orbit/README.md)，随包提供 [Three.js MIT 许可](assets/bench-motion/THREE-LICENSE.txt)。
- 动作指导包含自编内容和根据 [Exercises Dataset](https://github.com/hasaneyldrm/exercises-dataset) 整理的文字，保留上游编号，离线打包。上游图片和 GIF 未包含在该文字许可内，也未纳入此功能。详见[来源说明](assets/exercise-guides/SOURCE.md)和[随附许可](assets/exercise-guides/LICENSE.txt)。
- 字体使用 [Manrope](assets/fonts/manrope/OFL.txt) 和 [Barlow](assets/fonts/barlow/OFL.txt)，均附 SIL Open Font License。
