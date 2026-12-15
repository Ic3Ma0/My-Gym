# My Gym 肌群视图预览

在项目内用支持 WebGL 2 的浏览器打开 [index.html](index.html)。运行时完全离线，入口使用项目现有男性正反面底图并按首页提亮。点击人物进入模型，左右拖动环绕，上下拖动俯仰，点击肌群查看示例记录。看原色可隐藏分级。返回可对照原图。

这是独立交互样机，未接入 Flutter 或个人数据。参考 OpenGym 的肌群覆盖场景，沿用 Home 的主练一组、协同半组和目标比例。仅演示男性形象。运动装以网格表面分色表现，肌群用模型坐标近似分区，肩臂和衣物边界仍有分界，形体与原图有差异。与原图并非同一网格。

## 复测

安装了 Python Playwright 和 Chromium 的环境中在本目录运行 `python3 verify.py`。触控模拟检查展开、正侧背切换、俯仰、环绕、点选记录与返回。未在真机验证。

## 模型来源和复现

[MakeHuman 社区](https://github.com/makehumancommunity/makehuman/tree/master/makehuman/data) 的 hm08 网格及两个目标文件均在文件头明确标注 CC0。原作者包括 Data Collection AB、Joel Palmius、Jonas Hauquier 和 Manuel Bastioni。用 Blender 5.3 调整姿势、简化头部、增加鞋和细分曲面，按首页轮廓调整体型并烘焙环境遮蔽，导出量化顶点、法线、环境可见度和索引至 mesh.js。

需要重新制作时，将下列三个文件从上述 data 目录下载到本目录，保留文件名，备份 mesh.js 后运行 `/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P build.py`。

- 3dobjs/base.obj
- targets/macrodetails/caucasian-male-young.target
- targets/macrodetails/universal-male-young-maxmuscle-averageweight.target

本次输入 SHA-256

```
8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c  base.obj
70e228ba7164737dae664454394536fc5935fa48d333c1a97d77e2dc6eacc5f5  caucasian-male-young.target
c171ff9cc95e96273beb3e3b1969a01988c2d4982ebc6fe04bf81cf72ee3b295  universal-male-young-maxmuscle-averageweight.target
```
