# MC3 AiProtection Fix

在部分梅林改版固件上，MC3 的 TProxy 模式与 AiProtection 同时启用时可能出现网络连接异常。本插件用于修复这一兼容性问题。

## 适用范围

适用于集成 KoolCenter 软件中心的梅林改版固件。MC3 需启用 **TProxy TCP + UDP** 模式，DNS 模式支持 Fake-IP 和 Redir-Host。

插件通过补充防火墙规则，处理主局域网内的 TCP 连接和目标端口为 443 的 UDP 流量，支持 IPv4 和 IPv6。分流仍由 MC3 管理，插件不会修改订阅或 DNS 配置。

## 安装与使用

1. 从 [Releases](https://github.com/Ricoreo/MC3-AiProtection-Fix/releases/latest) 下载 `aipfix_版本号.tar.gz`，保留原文件名，无需解压。
2. 在 KoolCenter 软件中心选择“离线安装”，上传安装包。
3. 确认 MC3 正在运行，进入插件页面，开启“自动修复”。

开启后，插件每分钟检查一次防火墙规则。重启 MC3 核心后，可等待下一次自动检查，或点击“立即检查并修复”。

“规则齐全”仅表示路由器上已存在所需的防火墙规则。插件不检测实际网络连通性。

## 更新与卸载

新版本支持直接覆盖安装。卸载前请先关闭“自动修复”，再通过软件中心卸载。关闭自动修复不会停止 MC3。

## 问题反馈

请通过 [GitHub Issues](https://github.com/Ricoreo/MC3-AiProtection-Fix/issues) 反馈问题，简述故障现象和复现步骤，并注明路由器型号、固件版本、MC3 版本及插件版本。

如需附上日志或截图，请先移除订阅链接、密钥及个人信息。

[更新记录](CHANGELOG.md) · [GPL-3.0-only](LICENSE) · Ricoreo
