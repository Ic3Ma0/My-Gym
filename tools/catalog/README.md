# TalktoFit 增量目录

以 ac571e1 的 55 项为基线。[上游固定版本](https://github.com/cihataykas/talktofit-3d-exercises/tree/f28f0b3bc43bdb826dd366a48aceba1b00261d20) 的 680 个 ID 按原顺序列在 [exercises.tsv](exercises.tsv)。男女形象、镜头、重复别名共用同一项。固定目录的 SHA-256 见 generate.py。重新求解会改写上游目录，先保存原件。

- `machine-neutral-row` 和 `hammer-strength-iso-lateral-row` 在 s_machines.py 最终使用同一求解，男女各自的二进制逐字节一致，保留两个检索名。自重与哑铃单腿提踵、引体与负重引体、弹力带与绳索推举即使姿态一样也分别保留。
- 679 项独立动作中，原 B 对应 52 项，另有跪姿绳索卷腹和器械卷腹沿用旧项。旧的曲杆弯举单独保留。净增 625，总计 680。新增 ID 用 55 加原行序号（从 1 开始），跳过复用项，不重新编号。新增别名只供检索。自建同名保留原名，内置入口追加「（内置）」。备份合并遇到自建与内置身份冲突时保留本机并报告冲突。
- 535 项按次，75 项按秒，9 项按米，厘米和度各 3 项。新增实记组保存 exerciseId。旧次数继续使用 reps。测量组保存 quantity 和 measure，CSV 标明单位。测量组不参与负重容量、预估 1RM 和加重建议，不提供只懂次数的锁屏速记。旧版本不能保证读取新单位，恢复请用本版本。肌群按上游顺序及 share ≥ 0.5 映射。沿用已有可调凳角，新增动作使用各自求解角度，镜头可旋转缩放。
- 原始声明在 assets/motion-b 下随包保留。LICENSE 是 Mustafa Cihat Aykaş 2026 MIT，PROVENANCE.md 记载付费 Tripo 人体模型、程序求解和器械来源。gym3d-LICENSE.txt 是 devteamdrew 2026 MIT，对应 6d4d3183bb5e8739a1fef5063fe048bd7049dfdf。三份与固定上游字节相同。另保留 THREE-LICENSE.txt 和 FFLATE-LICENSE.txt。

## 在临时副本复现

SRC 为固定版独立副本，OUT 为空临时目录。使用 Python 3.12.13、NumPy 2.3.5，Node 可解析 playwright 1.60.0、esbuild 0.28.2、three 0.170.0、three-mesh-bvh 0.8.3。CHROME 指向 Chromium headless shell。以下在项目副本根目录运行。

```sh
cp "$SRC/data/catalog.json" "$OUT/original.json"
python3 tools/catalog/generate.py "$OUT/original.json"
dart format lib/expanded_catalog.dart
(cd "$SRC" && GOOD=1 python3 motions/build.py)
cp -R "$SRC" "$OUT/fitted"
python3 tools/catalog/fit.py "$SRC" "$OUT/fitted" > "$OUT/edited"
python3 tools/catalog/audit.py "$OUT/fitted" "$OUT/original.json" > "$OUT/audit"
python3 tools/catalog/pack.py "$OUT/fitted" "$OUT/stage"
find assets/motion-b -type f ! -name 'extra-*' -exec cp {} "$OUT/stage/" \;
mkdir "$OUT/thumbs" "$OUT/gear"
node tools/catalog/render.cjs "$OUT/stage" "$OUT/thumbs" 0 1 > "$OUT/render"
node tools/catalog/equipment.cjs "$OUT/stage" "$OUT/gear"
python3 tools/catalog/select_clips.py "$OUT/fitted" "$OUT/final" "$OUT/thumbs" "$OUT/audit" "$OUT/render"
python3 tools/catalog/pack.py "$OUT/fitted" "$OUT/extra" "$OUT/final/accepted.txt"
```

只纳入 extra 目录中的新脚本、accepted.txt 对应的缩略图（文件名前加 extra-）、gear 下的 extra-*.webp 和 gear.dart 映射、final 下的 coverage.tsv 和格式化后的 expanded_motion.dart。原入口 index.html 只增加 extra-index.js。重复器械按解压后的字节复用，旧片段、骨架和播放器不重生成。render 的末两项是偏移和步长，可分片并将所有结果路径传给 select_clips。

## 演示筛查与限制

[coverage.tsv](coverage.tsv) 列出 625 项每个形象的取舍。359 项双版，38 项仅男版，53 项仅女版，175 项两版都未放行。共 450 项有 B，809 个组合。未放行时保留选择和记录，显示器械图或通用图标，不借用另一形象或动作。

1. 固定源重建 1,360 个 good 片段。原 54 项以外的 1,252 个候选含同义项，都通过离线页面加载，原始候选解压结果与重建文件逐个相同，后续适配另存到 fitted。上游 check 和 hold 每周期抽样最多 12 个姿态，记录 SHA-256。硬器械穿入超过 12 mm、软垫超过 35 mm、手臂超过 20 mm 等警报阻止展示。步行、跳跃等白名单只忽略预期的脚部移动。
2. 断网 Chromium 对自由重量、机器、绳索、推举及悬挂等执行实际蒙皮三角面接触检查，其余逐帧查有限值。自由重量要求指定握手全周期接触，仅允许逐项列出的承托或触胸接触。指定握把类要求所需手数抽样间隙不超过 20 mm，有接触表时还核对逐帧抓握。筛选规则与例外见 contacts.tsv 和 select_clips.py。正常支撑也可能被拦截。抽样可能漏过短时穿模，接触不能证明每根手指位置正确，未逐项人工验收。
3. 新增挂片式颈前推举使用 gym-iso-shoulder-press，男女各 102 帧两手持续触柄，最大抽样间隙 3 mm。旧插片式使用 gym-shoulder-press。组合分支已含 0792be5 及其父提交 06fab98，不能用原始骨架覆盖。独立目录分支不含该修复。

## 共享骨架和接触复审

- pack.py 先核固定源哈希，再对原始骨架复用 thumb.shape_thumbs 和 shoulder.close_wrists，与实际随包 JSON/BIN 比对。新片段使用匹配的 rigHash。旧增量直合留下 15 男、16 女共 31 个旧哈希，全部已重新压缩、渲染和取缩略图。新增放行的男版弹力带绕肩也依赖该骨架。以 `python3 tools/catalog/verify.py` 校验两份索引、依赖、哈希、布局及覆盖表。Flutter 也会解压全部 917 个头部检查随包哈希。
- fit.py 只改独立的求解副本。史密斯坐姿双臂推举整体前移机架 45 mm，单臂版沿原滑轨缩短行程 2.5%，用载重滑车的实际杠心重算肩肘腕。两版男女人物分别 102、96 帧全程握住同一根杠，无头杠交点。另修复男版史密斯相扑罗马尼亚硬拉右手 119/120 帧的遗漏。所有史密斯按实体滑车核对左右手。
- 站姿提踵机耸肩的肩垫改贴肩部，手柄随动，支臂、横梁与立柱相接。反向哈克增加臂撑、握柄和轴座连杆并重算手臂。器械屈臂下拉改用肘外侧滚垫，逐帧按皮肤外缘确定内侧端点。附加挂接断言检查每一帧的握柄、承托、构件交点和头顶间隙。头部骨骼也影响颈部，肩垫低于头顶 190 mm 以上且持续承托上臂或胸部才可用。
- 哑铃绕头改为双手分开的长柄并让轨迹远离头部，双版 114 帧仅两手触柄，铃片无身体接触。两种悬挂臂屈伸把支点分到横梁两侧。木棍、弹力带绕肩起始位置向前上方平移，并解算双臂。21 个针对性修正组合的上游抽样警报清零。原 772 个组合全部保留，原 478 个缺口恢复 37 个。剩余 441 逐形象见 coverage.tsv。
- 断网检查读取实际网格和片段依赖。原始完整筛查加 395 个补测候选、21 个修正片段复测，放行组合共 85,130 帧，其中 708 个组合有器械或场景接触表。contacts.tsv 按固定上游 ID 声明左右手、脚步和自由重量允许接触。右腿支撑动作要求右脚逐关键帧在地面且相邻关键帧触地采样点位移不超过 1 mm。交替迈步、跳跃和滑盘的足移仍按动作放行。其余抽样警报继续拦截。
- `node tools/motion_b/mesh.cjs --thumbs` 检查两个索引内共 18 个男版过顶骨架片段，36 个拇指最小厚度 13.19 mm，非相邻面相交为零。旧推肩继续核验原握点，新增左右握持由 select_clips.py 另核。`node tools/motion_b/shoulder.cjs` 复核原插片推肩。`node tools/motion_b/check.cjs --legacy` 核两个索引并集后跑原 108 个片段、40 档凳角和交互回归。去掉 --legacy 可逐一冷启全库。辅助脚本改名避免 select.py 遮蔽 Python 标准库 select。
- 复审包按下方相同 release 参数隔离构建，arm64 APK 132,882,777 字节，未签名 Runner.app 160,048,772 字节。逐文件核对 1,556 份 motion-b 文件、89 张器械列表图、823 张动作图，两端与项目一致。模拟器浅色 iOS 女版、深色 Android 男版，device.dart.txt 首例替换为史密斯坐姿推举，实际 WebView 画面、半速切换、记组、历史和恢复均通过。未做原设备升级或商店发布。

## 原目录增量实测（3746e5a，复审前）

- dart analyze lib test/expanded* 无问题，flutter test 全部 486 项通过。全目录 ID、检索、依赖和回退逐条断言，680 个内置与两个同名或别名自建夹具经过本地文件备份及恢复。
- 在两个独立工程副本中加 Flutter SDK 的 integration_test 开发依赖，把 device.dart.txt 复制为 integration_test/catalog_test.dart，运行 `flutter test --no-pub -d <隔离设备ID> integration_test/catalog_test.dart -r expanded`。iOS 27.2 iPhone 13 mini 模拟器女版浅色、Android API 36 模拟器男版深色，实际组件从搜索、选择、记组到历史、进展、未结束恢复拦截及结束后 JSON 恢复均通过。夹具为暂停杠铃深蹲 20 kg × 8 次、平板支撑 30 秒、哑铃农夫行走 1 米。iOS 初测保留画面 2 秒，Android 复测分帧等待 6 秒并截图确认姿态变化。未操作真机、原模拟器或用户数据。
- 4 路并发离线 Chromium 放行片段共 80,559 帧，403 个组合有器械接触数据。startMotion 返回至 ready 的中位数 612.5 ms、P95 2,383 ms。双端 debug 测试挂载训练页至出现 1× 控制单次 iOS 3,679 ms、Android 复测 1,850 ms。不是首帧或流畅度测量。
- 在单独的 ac571e1 归档和增量副本用相同参数构建。Android `flutter build apk --no-pub --release --target-platform android-arm64` 从 91,055,617 增至 130,673,603 字节。iOS `flutter build ios --no-pub --release --no-codesign` 的 Runner.app 递归文件总量从 104,058,530 增至 157,093,981 字节。APK 和未签名 App 均逐文件对照 1,503 份 motion-b 文件（含声明）、89 张器械列表图及 786 张动作图，字节相同。未做主线整合、原设备更新、签发或发布。

## 目录复审增量（3746e5a 后）

- ac571e1 隔离归档生成 test/fixtures/catalog_legacy.json，55 个旧项交替带 ID 与无 ID，另有「平板支撑」「平板支撑（内置）」「Dead Bug」三项自建和反序计划。恢复后编码逐字节一致。新入口遇到两个同名时选择下一个可用编号，旧名与计划不改。统计优先读取明确 ID，没有 ID 时保留自建所属部位。
- 修前复现 Floor 漏掉核心、第二个自建入口丢失、腿部推荐缺失、月历单项与混合日的 0 kg。补充 test/catalog_followup_test.dart。19 项内收或屈髋纳入腿部推荐及分组，保留可映射的协同肌。现有人体图没有这两个独立分区，不虚增股四头主练。39 个有氧、20 个前臂、4 个颈部不强配现有八个主练部位。原腿部测试保留三个人体分区断言，另断言无单独分区的仅限内收、屈髋。
- Home 逐文件复核 194 个缺 PNG 入口，包括 168 个新增器械、14 个训练凳、12 个单杠，改用同源 WebP。额外器械参与筛选。负重行走突破分享保留米数。真实 TrainingPage 生命周期测试截获锁屏 payload，新增按次组附 ID，自建不附，测量不发出。Android WorkoutActions.kt 直接落原 JSON，未改通知逻辑，未实点系统锁屏。
- 独立模拟器以 device.dart.txt 测试两个旧同名自建并存，从动作库搜索内置平板支撑，记 30 秒，历史加到 31 秒，复核 Floor/Home、月历与 40 kg × 8 次同日两根等高柱、进展及备份回读。Android 深色与 iOS 浅色截图在本地 .scratch/fix。仅用测试工程与夹具，非用户原位升级。

### 组合复验边界

断网 Chromium 依次切换新旧 917 个片段，逐个校验实际 ID、性别、脚本依赖、肌群高亮、骨骼变化和首中末帧有限值。最终包内 21 个适配组合再测 2,364 帧，握持和组装结果与独立候选一致。Flutter 全套 495 项通过，dart analyze lib test 无问题。原设备未动。接触筛查无法代替逐帧人工确认。

按原审查的固定手腕参考点复测 32 个新增过顶组合，腕部邻域开边为零。估计屈腕峰值分别为挂片推举男 46°、女 43°，绳索推举男 45°、女 50°，哑铃绕头男 53°、女 62°。男版木棍和弹力带绕肩的参考点间距最高约 8.7 mm。上述数值留作姿态复审提示，不等同于实际网格开缝。

### 滑盘支撑与绕头复验（d19e95e 后）

在同一固定源副本运行上述生成流程。用 `python3 tools/catalog/test_support.py` 检查支撑脚错配、单侧悬空、下沉、屈腕和铃片接触等反例。复测实际包时可把 fit.py 输出的 edited 作为 render.cjs 第五个参数，只渲染这 31 个组合。将新的渲染报告放在完整报告之后传给 select_clips.py，逐项覆盖旧值。

- 四个滑盘动作以每帧主权重足部顶点的最低点与盘顶之差检查高度，并以足部与对应盘的三角面相交验证水平覆盖。支撑允许沿盘面移动，不能只凭移动白名单忽略悬空。重算髋至踝两段骨骼方向，保留骨长，单腿弯举仅解右腿。男女各 61 个关键姿态的主动抬腿、骨盆和上身矩阵与输入逐字节一致。身体锯保持直腿长度，滑盘跟随足尖移动。滑盘髋内收将盘向前移 40 mm，覆盖脚底承重点。
- 滑盘单腿和毛巾双腿弯举男、女版修前最大离面 61.53、57.81 mm。身体锯女版最大离面 19.43 mm，男版最低点低于盘顶 24.35 mm。修后四项八个组合每帧均与指定盘相交，最低点低于盘顶 0.62–0.71 mm，作为网格接触余量。悬挂身体锯男版沿脚掌局部法向调整脚带和连接点 5 mm，男女每侧 102 帧均触带且带端相连。
- 女版绕头在固定双手握点下逐次放松手掌方向并重算肘腕。按同一肘、腕、握点估计，第 81 帧右腕从 62.04° 降到 39.80°，全周期左右峰值 37.32°、39.99°。男女各 114 帧双手触柄，铃片不触身体。男版未改。角度和接触均为网格检查，不能证明全部手指无自交。
- 复验 31 个组合、3,480 帧，最终重建只有 10 份片段和相应缩略图变化。覆盖表、代码映射不变，旧 108 和新 809 个片段均通过实际骨架哈希检查。以上动作在断网 Chromium 检验，旧包体测量和模拟器实播数据属于前次提交。

### 全周期表面检查（175e861 后）

从项目根目录用本地受信任的随包脚本复验。surface.cjs 读取固定 engine.js 中的解码和蒙皮函数以及 player.js 的加载修正，不联网，不依赖上游重建目录。若更换打包器需同步检查函数名。大目录可在目录参数后传入分片序号和分片总数，多个结果一起交给 check_surface.py。

```sh
node tools/catalog/surface.cjs assets/motion-b > "$OUT/surface"
python3 tools/catalog/check_surface.py "$OUT/surface"
python3 tools/catalog/verify.py
node tools/motion_b/mesh.cjs --all > "$OUT/legacy"
```

- 覆盖 917 个片段共 96,404 帧，包含末帧回首帧。逐个焊接顶点测位移和二阶差分，每点取一个三角形邻点测边向量变化，抵消共同平移。以局部变化 40 mm、足部主权重顶点低于地面 3 mm 为复查门槛，单腿滑盘另要求非承重脚至少离地 1 mm。门槛用于筛查，不能证明零穿插。跑跳动作快速移动时全身最大位移可很大，需结合局部变化和画面。
- 胸和上臂的相对旋转经过半周时，双四元数混合的最短弧选择切换。对照固定骨骼序列，仅将胸部参与的混合臂顶点切回引擎线性混合，消除 16 条跳变。适用范围由 fit.py 写入片段头，包含男女绕头、两种绕肩、开书式、三种游泳及两条单臂伸展。其他区域、原推肩和共享骨架不改。线性混合极端扭转时可能损失局部体积。女绕头 38→39、56→57 渲染顶点最大位移由 240.43、266.63 降为 24.93、11.23 mm。女版第 81 帧右腕仍为 39.80°。波比跳另修正男女落地手掌翻转，保持手掌目标轨迹，落地时肘到手掌按一段求解。
- floor.tsv 指定 64 个片段及其低于地面的脚。ground.py 调整踝目标后重解膝盖，跪撑和器械后踢腿仅调整脚尖角度。原器械后踢腿男版由 tools/motion_b/pack.py 单独调用同一修正，保留原轮轴连接。女单腿滑盘左脚最低由 −13.36 提到 28.61 mm，右脚仍全程承重。毛巾双腿弯举按两块折叠织物生成，双层矩形和两端织带跟随原运动，接触检查取最后两个上表面。普通滑盘保持圆形。
- 旧包筛出 79 个组合，足部与肩部有一条重合。新包不撤片，原覆盖表与两份索引不变。上方滑盘小节的左腿不变结论仅适用于 175e861。全屏及训练页五种尺寸测男女绕头手和哑铃投影，默认与复位均完整，主动放大可出画，保留缩放和旋转。
