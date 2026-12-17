# 站姿肌群图

在仓库根目录运行。生成需要本地 Git 中已验收的精细人体提交、Node、Python、Playwright Chromium、Pillow、NumPy 和 OpenCV。应用运行时只用打包的资源。

```sh
node tools/muscle_orbit/standing.js
python3 tools/muscle_orbit/render.py
python3 tools/muscle_orbit/check.py
flutter test --no-pub test/body_map_test.dart test/home_muscles_test.dart test/muscle_orbit_test.dart test/muscle_orbit_motion_test.dart
```

- 原始 mesh.js 仍供动作演示使用。站姿使用动作骨架的静止绑定点，恢复原手掌，复用 1ac8719 的细分、短裤、放松态肌腹与曲杆弯举修形，跳过握杆腕口。复测前侧三角面截线和两侧五个肘部截面。面积仅为椭圆近似。
- standing.js 保存姿势、法线和明暗两套材质亮度。全屏只转动相机。render.py 用正交视图离线导出同一着色器的明暗图、光照图和肌群编号轮廓。热区随 552 × 1320 的逻辑坐标缩放。肌群编号遵循 Muscle 枚举顺序，WebGL 以 1 为起点，0 表示背景。
- 修改划区后重新运行生成器，检查十组前后覆盖及短裤边缘，复测缩放、侧面、点击、离线回退和换周。保留女性原图及报告导出图。
