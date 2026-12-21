# My Gym Android 正式包

签名只从本机 ~/.config/my-gym-release/ 读取 gym.p12 和 password，别名 gym。加密副本在 ~/Documents/My-Gym-signing-backup/gym.p12。另行将密码保存到私密密码管理器，并做异机加密备份。缺失或指纹不符时停止构建，不重建或提交密钥。

## 构建和验证

1. 同时递增 pubspec.yaml 的版本名和构建号，核对所有已分发版本。版本名为三段数字，构建号只用正整数。运行 flutter pub get、flutter analyze、flutter test，再运行 tools/android_release/test-download.sh（复用本地 Gradle 的 Kotlin 编译器，无需外部服务）。
2. 执行 `tools/android_release/build.sh "$HOME/Downloads/My-Gym-版本号"`，使用全新目录。脚本先构建通用包，再使用 Flutter 的 force-version-code-ignoring-abi 参数生成同号架构包。四份文件都要核对包名、版本名、构建号、正式签名、ABI 与 SHA256。严禁发布不完整输出。隔离测试时可追加 `--local-test 1.0.3 4` 覆盖示例版本，生成带 LOCAL-TEST-ONLY 标记的本地测试目录，严禁上传。
3. 仅在另有授权、验收通过、构建自公开仓库 Ic3Ma0/My-Gym 的干净提交且对应标签已指向该提交时创建新稳定 Release。先建草稿，标签 v版本名，上传以下四个文件，核对完再发布。勿覆盖旧包，不上传日志、校验文件或目录内其他内容。

| 资产名（N 为同一构建号） | 消费端 |
| --- | --- |
| My-Gym-N.apk | 通用包，整个 Release 唯一以 .apk 结尾的文件 |
| My-Gym-N-arm64-v8a.bin | ARM64 |
| My-Gym-N-armeabi-v7a.bin | ARM 32 位 |
| My-Gym-N-x86_64.bin | x86 64 位 |

.bin 是未改字节的签名 APK，仅供应用下载。人工安装使用通用包。1.0.1 和 1.0.2 只识别唯一的 .apk，首次更新仍走原单流。新客户端匹配设备首选 ABI、构建号、官方路径及独立摘要，仅优先选择更小的包。缺少匹配项时回退通用包，也可在 Me 手动改用通用包。切换后需要再次确认下载。

4. 核查 releases/latest 的标签、正文、各文件 size、browser_download_url 和 digest（sha256）。独立下载复算。用旧正式版 Me 实测覆盖、新版 Me 实测架构选择、断线重开及安装后记录和偏好。调试签名与正式签名无法覆盖，卸载会丢失本地记录。禁止在用户设备清数据。

## 网络与恢复

自动检查 24 小时内复用缓存，手动可刷新。只访问 GitHub 的 HTTPS 版本信息和安装包地址，不上传训练内容。支持 Range 时按实际响应启用最多四路，过慢或连接中断时有限次刷新下载地址。私有缓存按摘要分开，每段约每 1 MiB 刷新断点。取消会暂停并保留已写入部分，进程意外中断可能需要补传最后一段。服务器忽略 Range 时只能单流，无法保证续传。缓存超过七天会清理，也可能被系统提前回收。已完成文件再次使用及安装前仍核对摘要、包名、签名、版本和架构，安装必须由系统确认。
