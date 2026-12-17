# 第一批动作制作

只在 Floor 准备态、动作指导播放，男性实时模型，女性和加载失败用原 GIF。沿用 Floor 明暗、快速记组和折叠偏好，不写入动作角度、速度或镜头。与 OpenGym 的对照采用本地已有步骤和单次点击记组流程，未复刻或核验对方播放器。

1. 以平板、上斜哑铃卧推为基线，保留原调角及支撑解算。平板杠铃改用一根刚杆和双臂逆解。
2. 同族切换器械验证弯举和深蹲，检查腕、足、膝和杠的相对位置。
3. 高位下拉验证坐姿支撑、压腿和绳长约束。
4. 固定相位、多角度和循环检查，三端隔离训练实操，分别核对功能和界面。

## 素材与边界

本机 MyGym-3D-Resources-20261216.html 将 Kimorel 列为 needs-review，清单和许可说明的数量不一致。未采用外部动作、器械或预览图。沿用[项目记录的 CC0 网格](../muscle-orbit/README.md)、[原有手掌及卧推](../bench-motion/form/README.md)和 [Three.js MIT](../../assets/bench-motion/THREE-LICENSE.txt)。按本地 guides.json 描述制作动作循环，省略出架与收架。比例、运动曲线和肌群色块为示意，未经过教练验收。

## 离线复现

从仓库根目录执行，Python 工具只读本地文件。预览脚本需要本机 Playwright、Chromium 和 Pillow。

```
python3 tools/exercise_motion/catalog.py --check
node tools/exercise_motion/check.js
python3 -B tools/exercise_motion/player_test.py
python3 -B tools/exercise_motion/preview.py /tmp/motion-grid.png
```

浏览器直接打开 [离线预览](index.html)，选动作、拖转、调相位或切明暗。行序见 catalog.py，图列依次为起始斜视、半程侧视、终点斜视、终点侧视和回程后视。单独运行 catalog.py 会重新生成 Flutter 注册表和预览数据。每个变体只声明名称、动作族、器械和可选调角默认值。两种弯举共用一条肘腕轨迹。两种深蹲共用足底和髋膝，杠铃型按杠在脚掌上方的位置反求躯干倾角。高位下拉的一端跟随双手，另一端等量反向拉动配重。人体参考点集中在 rig.js 的 maleFit，换体型仍需重新标定权重、支点和器械。

## 迭代记录

- 第一轮以体高为单位，哑铃弯举内侧铃片与身体的采样间隙为 −0.00129，杠铃深蹲上背为 −0.00349，站姿鞋底最低 −0.00367。下拉正斜机位有一臂被配重遮挡。
- 第二轮调整弯举起止角、上背杠位、鞋底基准，下拉使用后斜机位。上述间隙分别达到 +0.00605、+0.00028 和 0。徒手动作收拢手指。
- 第三轮修正反握掌向和深蹲中段杠路。检查每项 65 个循环相位的臂长、握点、左右对称和绳长，间隔 4 帧抽查网格、手指和鞋底，哑铃卧推另测 0–45° 每档 5 个姿势。仅为有限采样，未证明所有三角面均无相交。近景仍可能看见腕部接缝，未模拟软组织受力。
- 下一批建议先复用站姿和哑铃做锤式弯举，再试侧平举。器械转轴和新握法需单独标定，通过相同检查再扩大。

## 第二批 · 11 项共用播放器

catalog.py 的配置同时生成 rows.js 和 Flutter 注册表。预览图和两类校验先核对这两份文件，避免预览与应用版本错位。可混用精确名称和动作族，省略筛选即全量。未知名称报错，几何失败会给出动作、采样帧和断言。

```
node tools/exercise_motion/check.js curl 哑铃侧平举
python3 -B tools/exercise_motion/player_test.py 上斜杠铃卧推
python3 -B tools/exercise_motion/preview.py /tmp/shoulder.png raise
```

- 共性精修。近景发现腕口锯齿色差，统一手掌和手臂的明暗曝光，按截面半径收束开口。深蹲上背杆与身体最小采样间隙从 0.00028 调到 0.00120 个体高，检查同时限制相交和悬空。
- 上斜杠铃卧推延用靠背、髋膝约束与双臂逆解，默认 30°，按角度移动下放点。顶点远侧铃片接近画面边缘，已调整相机。调角不写训练数据。
- 曲杆弯举复用弯举轨迹，按斜握段转掌，整杆跟随手腕转动。检查从实际握段网格变换得到的中心、方向和身体间隙。
- 哑铃侧平举复用站姿与双铃，微屈肘侧抬，用三角肌色块。中立握时直接插值手腕会收窄，改用前臂截面与腕轴组合，检查腕口半径。
- 仍为男性示意模型，女性沿用原演示。只验证有限采样，近景有腕掌交界和曲杆折角，不代表教练认可或真实负重动力学。下一批可先做共用髋铰链的杠铃罗马尼亚硬拉、杠铃俯身划船，先验证杠路与膝部间隙。首批建议中的锤式弯举不在内置目录，暂不扩展。

### 男性演示体型与屈肘回归

以 [Hall 附录 D](https://accessphysiotherapy.mhmedical.com/content.aspx?bookid=445&sectionid=41288127) 的男性分段比例作尺度参考。演示骨架按网格关节中心和支撑点适配，上臂长约身高的 17.1%，肘到握点 17.8% 包含部分手掌。胸廓与四肢围度按中立正侧背轮廓调整。对照 [弯举](https://www.strengthlog.com/barbell-curl/) 与 [侧平举](https://www.strengthlog.com/dumbbell-lateral-raise/)，弯举允许上臂随动，肘窝随屈曲收拢，侧平举保持可见微屈。角度阈值仅用于这套模型回归，未经教练验收。

运行 `FORM_STATS=1 node tools/exercise_motion/check.js` 检查全部动作。局部复测可追加 `curl raise`。关注平滑后的肘截面厚度、面积近似、逐帧位移和实际肩肘腕夹角。仍需用固定机位看轮廓、穿插和回程，截面代理量不能证明完整体积或排除全部碰撞。

```sh
base=$(mktemp -d)
git archive 572c192 assets/bench-motion | tar -xf - -C "$base"
python3 -B tools/exercise_motion/form.py /tmp/elbow-preview --base "$base" --motion 曲杆弯举 --close --frames 80 --size 420
```

去掉 `--close` 看全身，替换动作名可复核侧平举。去掉动作参数可查中立姿态。上排为基线，下排为当前版本。
