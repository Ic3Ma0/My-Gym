<h1 align="center">My Gym</h1>
<p align="center"><strong>杠铃归架，一键记组。</strong><br>记下这组，自动开始休息倒计时。</p>
<p align="center">
<img alt="Floor 浅色与深色界面对照。左图是平板杠铃卧推，目标 3 组，重量 20 kg、次数 8。右图第一段亮起，显示第 1 组完成，倒计时 01:30。" src="docs/readme/floor-pair.png" width="628"/>
</p>
<p align="center"><a href="https://github.com/Ic3Ma0/My-Gym/releases/latest">下载 Android 公开版</a>　·　上图为 Floor 预览版</p>
<h2>今天练胸</h2>
<p>选肌群，按手边的器械挑动作。上次推了多重，卡片上就有。</p>
<p align="center">
<img alt="今日训练选中胸部，筛出 9 个动作，平板杠铃卧推下方显示上次 20 kg × 8" src="docs/readme/floor-chest.png" width="420"/>
</p>
<h2>原定三组，再来一组</h2>
<p>点「加练一组」，练完再记。哪组记错了，展开「今日训练」直接改。</p>
<p align="center">
<img alt="今日训练的四组记录，每行都能单独增减重量和次数，或删除该组" src="docs/readme/floor-sets.png" width="420"/>
</p>
<p align="center"><strong>同样是 20 kg，上次 31 次，这次 32 次。</strong><br>练完看成绩单，多做一次也看得见。</p>
<hr>
<details>
<summary>训练回顾与加重建议</summary>
<ul>
<li><strong>Home</strong> 看近 7 天练过哪些肌群，点人体图查看每组记录。</li>
<li><strong>Week</strong> 按自然周看每天的组数，点日期回看当天的训练场次。</li>
<li><strong>Progress</strong> 看同一动作每场最后一组的工作重量。重量和组数相同时，再比总次数。</li>
</ul>
<details>
<summary><strong>什么时候会建议加重？</strong></summary>

假设目标是 3 组，每组 8–10 次，增重步长设为 2.5 kg。用 20 kg 做满 3 组，每组都达到 10 次，下次就会建议 22.5 kg。如果连续两场都以 20 kg 收尾，且两场所有 20 kg 的组都不足 8 次，建议回调到 17.5 kg。其余情况保持原重。

</details>
</details>

<details>
<summary>本地运行与数据隐私</summary>
<p>安装 Flutter，准备 Android 设备或模拟器。运行 iOS 版需要 macOS 和 Xcode。克隆 <a href="https://github.com/Ic3Ma0/My-Gym">My Gym 仓库</a> 后，在项目根目录运行以下命令。</p>
<pre><code class="language-sh">flutter pub get
flutter run
</code></pre>
<p>多台设备同时连接时，先用 <code>flutter devices</code> 查看设备 ID，再用 <code>flutter run -d &lt;设备 ID&gt;</code> 指定。静态检查和测试分别运行 <code>flutter analyze --no-pub</code>、<code>flutter test --no-pub</code>。</p>
<p>训练记录保存在本机应用私有目录，卸载应用可能丢失记录。开启休息通知后，锁屏上可能显示训练信息。分享训练卡前，请核对卡片内容和接收方。</p>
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
