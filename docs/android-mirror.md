# Android 公开发行镜像

当前没有核实到该项目获授权的国内 HTTPS 源。UpdateSources.kt 中的 mirrorHost 与 manifestKey 留空时只使用 GitHub。已安装的 1.0.3 不含本次客户端代码，后续需要通过正式签名的新版本引入。

## 准备公开文件

1. 核实托管归属、免费额度、国内网络可用性、单文件限制与流量限制。要求固定域名、可信证书、支持 206 Range、至少 105 MB 单文件，禁止跨域重定向。镜像只能写入公开发行文件。
2. 在受控离线环境生成独立 RSA 签名密钥并备份，私钥不得放在仓库、输出目录或镜像上。使用已认证的 gh 读取公开 latest，确认正式发行标签与本地包来源。示例命令中的输出目录必须尚不存在。

```sh
openssl genrsa -aes256 -out /secure/my-gym-manifest.pem 3072
python3 tools/android_release/mirror.py /path/to/public /staging/my-gym /secure/my-gym-manifest.pem
```

3. 工具只暂存文件，逐项核对 GitHub URL、长度、SHA-256，最后生成 RSA SHA-256 签名的 latest.json。失败目录不可用。首次配置前独立复核工具打印的公钥与离线公钥，填入 manifestKey，mirrorHost 只填域名。不要使用临时测试密钥。复用相同密钥，换钥需协调客户端版本。
4. 获授权后先上传 my-gym/v版本号/ 下的原始 APK 和 ABI bin。逐个下载核对 SHA-256、包名、版本、签名和 ABI，再原子更新 /my-gym/latest.json，设置重新验证缓存。已发版本路径不可复用。禁止把源代码、私钥、签名凭据、临时文件或日志传到源上。
5. 在国内 Wi-Fi 和移动网络分别验证两个源的首包时间、Range 字节和完整下载。示例请求应为 206，Content-Range 与总长度必须匹配。记录本机网络与国内真机各自结果。

```sh
curl -fsS --max-time 15 -D - -r 0-65535 -o /dev/null -w '%{http_code} %{size_download} %{time_starttransfer} %{speed_download}\n' "https://$HOST/my-gym/v1.0.3/My-Gym-4.apk"
```

## 客户端验收

在旧版测试设备从 Me 检查更新。分别断开 API 与镜像，验证签名清单独立可用、相同版本冲突或低于历史最高版本被拒。两源并行各读 64 KiB 按首包和吞吐估算，先成功后最多额外等 650 ms。模拟慢速、断流、取消和重启，核对分片进度与最终摘要。分片按完整文件摘要隔离，校验失败丢弃该包，安装前复验签名与包信息。切换通用包后不可混用 ABI 分片。覆盖安装前后核对训练数据与偏好。运行 bash tools/android_release/test-download.sh 和 flutter test test/app_update_test.dart，模拟结果不能代替公网与真机验收。
