# 离线动作演示

[55 项覆盖和接触提示](coverage.md) · [上游固定版本](https://github.com/cihataykas/talktofit-3d-exercises/tree/f28f0b3bc43bdb826dd366a48aceba1b00261d20)

MotionLab.html 的 B 由 web/src/player/ExercisePlayer 读取男女独立骨架、皮肤、器械及关节轨迹。对照 MyGym-ABC.mp4、app.js 和 video.cjs，采用 B 的人物、器械、原周期、肌群份额和三项参考视角。使用 My Gym 的 gold（#D6BB87）。其他动作采用片段相机，少数调整方位或距离以减少遮挡。静态缩略图、原 3D、GIF 和训练数据均保留。未扩充内置动作。

源模型由上游通过付费 Tripo 生成，动作是关节参数和逆向运动学求解的结果。部分器械来自 gym3d（6d4d3183bb5e8739a1fef5063fe048bd7049dfdf）。随包保留原 LICENSE、PROVENANCE.md、gym3d-LICENSE.txt、Three.js 和 fflate 的 MIT 文本。归属仅在资源内。播放器未提供错误动作对比，打包时剔除错误轨迹。每个资源独立压缩，以同目录脚本加载为本地 Blob，避免 WKWebView 跨目录读取和运行时联网。每次只加载当前片段及依赖，关闭时释放 URL 与渲染器。

## 重建

在独立副本根目录运行，保留 assets/motion-b 中手写的 index.html、player.js、FFLATE-LICENSE.txt，使用空的生成目录，防止打入已弃用的资源。SRC 指向上述固定版本，OUT 是未使用的临时路径。Python 3.12.13、NumPy 2.3.5。MODULES 指向含 three 0.170.0、esbuild 0.28.2 的 node_modules。离线检查另需可从 NODE_PATH 解析的 Playwright、three-mesh-bvh 0.8.3，CHROME 可指定 Chromium 可执行文件。BVH 只用于测试。

```sh
python3 tools/motion_b/angles.py "$SRC" "$OUT"
python3 tools/motion_b/pack.py "$SRC" "$OUT" "$MODULES"
flutter test test/motion_clips_test.dart
node tools/motion_b/check.cjs
node tools/motion_b/shoulder.cjs
node tools/motion_b/mesh.cjs
node tools/motion_b/mesh.cjs --thumbs
node tools/motion_b/mesh.cjs --pads
node tools/motion_b/mesh.cjs --all > contacts.jsonl
node tools/motion_b/mesh.cjs --verify contacts.jsonl
```

angles.py 在临时副本中生成 50 个候选片段。弓步蹲双侧上臂横向分量由 0.14 调到 0.32，保留 168 帧交替步法和器械。其余修正见覆盖表。女版平板及上斜杠铃卧推、坐姿哑铃推举将求解后的手臂和杠位按胸部坐标变换回原动作，保留原凳架、躯干和下肢。八个非默认凳角由 Gear.bench 适配支架。弯举在 ebcd295 的女第 14 帧、男第 16 帧均复现两侧铃片穿腿。对双版上臂横向分量使用起落 0.365、顶端 0.30，顶端肘方向横向分量改为 −0.48，起始旋转改为 80°，重新求解轨迹。保留双手握点、器械尺寸、屈肘幅度、相机及每周期 102 帧、30 fps。pack.py 根据 ids.txt 和 exceptions.txt 同步生成 Dart 映射和离线清单。独立目录再打包后 237 个文件及 Dart 映射与工作树一致。

## 第 30 项器械推肩

上游 s_machines.py 的 shoulder 将折角把手作为整体取握点。旧掌轴斜穿折角，即使手和器械网格有交点，俯视仍会露出脱手。pack.py 调用 shoulder.py，在 gym-shoulder-press-2 刚体坐标内取直握段两个端环中心，随推臂变换后以中点为目标，拇指朝折角。男版根据握拳网格将握点相对手部枢轴偏移 (0, −7, −9) mm。女版将两肘的求解参考方向绕肩掌轴镜像调节 10°，并用 122 个三角面连接两个手腕各自的 30、31 点边界环。保留旧顶点、肩位、器械、非手臂轨迹、镜头、时序及高亮。共享该女版骨架的站姿杠铃推举和坐姿哑铃推举仅同步 rigHash，动作缓冲区不变。

离线运行 shoulder.cjs，或在命令后附旧版 motion-b 目录验证反例。男女各 102 帧包含插值及末首步长。逐侧检查握点、拇指方向、腕部两种关节变换的偏差、焊接边界、腕弯曲及五个手臂关节的转角。取直杆中央 70 mm 范围内距轴 12–32 mm、握掌权重大于 0.9 的蒙皮点，12 个角扇区至少覆盖 11 个。结合 mesh.cjs 的双手、机架连接和全身相交检查，仍无法证明每根手指与橡胶表面没有微小交叠。手指随握掌整体运动。

男版 body-overhead-male 的两拇指原始表面压扁并与相邻手指相交。thumb.py 在握掌局部空间从指尖沿网格邻接取区，按弯曲中心线重塑，再用表面法线和拉普拉斯平滑恢复厚度，固定外围，保留所有原三角面、UV 和骨权重，共修改 621 个绑定位置。右拇指跨 UV 岛的小孔另补两面，使用原顶点和独立 UV。第 26、30 项男版共用，片段仅更新 rigHash。其他骨架不变。新增动作若引用此骨架须从原始上游数据重新 pack，不能混用旧片段与新骨架。

mesh.cjs --thumbs 逐帧检查这两个片段的双手。沿焊接面从指尖走 7 圈测多方向投影宽度，走 15 圈测拇指到器械的最短距离及与不共享顶点的人体三角面相交。宽度为采样方向的最小跨度，距离为整个拇指区域的最短距离，不要求指尖也压在杆上。共用者清单变化时先按实际握持部件和周期补齐测试。

## 验证范围

- 原审查的 28 条提示中，2 条仅检查跨步脚部，漏报的弓步蹲穿腿本轮已修正，5 条为活动脚或承重接触，女弯举修复，20 条按性别回退。另修正原抽样漏报的男弯举。原有 8 个回退组合保留。详见覆盖表。
- mesh.cjs 从离线播放器读取蒙皮后的三角面，按顶点主权重归属划分区域，边界混合面计入。逐帧执行 seek 并更新器械世界矩阵，检查实际渲染的插值帧。--all 扫描全目录并校验自由重量握持和全身接触，--verify 可复查合并的 JSONL。supports.json 记录支撑面与主骨集合，另对头部接触高度、肩垫承重、手柄及配重轴连接逐帧断言，详见覆盖表。弯举男女各 102 帧，非手掌区域与两只哑铃均无交点，左右手各自始终接触对应器械。男、女左右掌最大采样距离分别为 3.1/2.0、1.5/1.5 mm。另以三个视角各检查五个姿势。相交检查不证明每根手指均自然包握，也不覆盖播放器帧之间的连续时间。
- check.cjs 离线检查 76 个默认片段及 32 个调角变体的全周期有限值、肌群高亮、40 档凳角、快速切换、暂停缩放与尺寸变化、恢复、上下文丢失及缺资源。六个 Flutter 测试文件共 31 项通过，定向 Dart 分析无问题。
- Python 3.9.6 与 NumPy 2.0.2 构建男骨架时复现 6 次 matmul 警告。Python 3.12.13 与 NumPy 2.3.5 使用相同输入为 0 次，两个环境的 bind、rest、weight 均为有限值，rest 最大差值为 0。上轮新环境将 RuntimeWarning 视为错误，生成及含回退候选的 134 组合检查完成。尚未定位底层警告根因。

## 历史 Release 体积与录屏（器械推肩修正前）

对 ac49c6df61cd1b5236489feb765b3db61255861b 与本轮代码分别运行 `flutter build apk --release --target-platform android-arm64 --no-pub` 和 `flutter build ios --release --no-codesign --no-pub`。两端各 237 个资源逐文件与当前源码一致。下表为本地制品大小，商店下载量未知。

|制品|基线字节|本轮字节|增量 MiB|
|---|---:|---:|---:|
|Android arm64 APK|69,404,492|90,990,277|20.59|
|iOS 未签名 Runner.app 文件总和|74,682,728|104,025,676|27.98|

pads.mp4 为 9853a80 与本轮站姿提踵的 WebGL 同帧对照。lunge.mp4 为 52a2117 和 9853a80离线 WebGL 播放器同帧导出，左右分别为修正前后，男女各展示一周期。MyGym-review.mp4 复用上轮新建 iPhone 13 mini 模拟器（iOS 27.2）实际应用训练页。上方为 ac49c6d，下方为 52a2117（这三个男版资源本轮逐字节未变，更新了尾卡），依次为平板杠铃卧推、杠铃深蹲、哑铃弯举，末尾单列牧师凳弯举 GIF 回退。两次独立录制后裁剪拼接加标，未做逐帧对齐。录制用模拟器调试构建，未使用性能探针。未测真机。本轮未操作任何设备，基线沿用上轮 release 制品。

此前 ebcd295 调试探针九次 B 加载的首帧中位数 iOS 853 ms、Android 417 ms，每秒不同姿势帧 29.9–30.3、29.2–30.5，宿主 RSS 采样峰值 510.1、553.9 MiB。仅作历史参考，未计 WebView 独立进程，本轮未复测性能或长期内存。
