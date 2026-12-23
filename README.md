# MC3 AiProtection Fix

我在用 MC3 时遇到过一个挺奇怪的问题。切到 TProxy 后，有些网站一直连不上，有些却能正常打开，直到上传图片才报错。关掉 AiProtection，访问就恢复了。

想把两个功能都留着，于是写了这个小插件。如果你也遇到了类似的情况，可以试试。

## 适用范围

适用于带 KoolCenter 软件中心的梅林改版固件。MC3 需要使用 **TProxy TCP + UDP** 模式，DNS 可以选 Fake-IP 或 Redir-Host。

插件会在路由器上补充几条防火墙规则，处理主局域网的 TCP 连接和发往 443 端口的 UDP 流量，支持 IPv4 和 IPv6。原来的分流规则仍由 MC3 管理，插件不会改动你的订阅或 DNS 配置。

## 安装与使用

1. 到 [Releases](https://github.com/Ricoreo/MC3-AiProtection-Fix/releases/latest) 下载 `aipfix_版本号.tar.gz`，保留原文件名，无需解压。
2. 打开 KoolCenter 软件中心，选择「离线安装」，上传刚下载的安装包。
3. 确认 MC3 正在运行，打开本插件，开启「自动修复」。

开启后，插件每分钟检查一次规则。刚重启过 MC3 的话，等一分钟就行，也可以点「立即检查并修复」。

看到「规则齐全」后，再试试之前打不开的网页，或者重新上传一张图片。这个状态只说明路由器上的规则已经就位。

## 更新与卸载

新版本可以直接覆盖安装。卸载前请先关闭「自动修复」，再到软件中心卸载。关闭插件不会停止 MC3。

如果还有问题，欢迎[提交 Issue](https://github.com/Ricoreo/MC3-AiProtection-Fix/issues)。说一下遇到了什么情况、怎么复现就好。贴日志或截图前，记得遮住订阅链接、密钥和个人信息。

[更新记录](CHANGELOG.md) · [GPL-3.0-only](LICENSE) · Ricoreo
