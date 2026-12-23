# MC3 AiProtection Fix

适用于带 KoolCenter 软件中心的梅林改版固件。开启 AiProtection 后，如果 MC3 在 TProxy TCP + UDP 模式下出现 HTTPS 握手超时、网页能打开但上传失败等现象，本插件可帮助恢复部分受影响的连接。

**[下载离线安装包](https://github.com/Ricoreo/MC3-AiProtection-Fix/releases/latest)** · [更新记录](CHANGELOG.md) · [反馈问题](https://github.com/Ricoreo/MC3-AiProtection-Fix/issues)

独立社区项目，由 Ricoreo 维护。与 ASUS、KoolCenter、MC3 及 Trend Micro 无官方关联。

## 适用范围

- 实测环境为 RT-AX86U、梅林改版 3004.388.12_2、MC3 1.6.0、Fake-IP 双栈。其他型号、固件和 Redir-Host 尚待更多实机验证。
- MC3 须开启透明代理并选择 **TProxy TCP + UDP**。插件处理主 LAN 的 TCP 和目的端口为 443 的 UDP。访客网络、其他 UDP 端口和路由器自身流量不在修复范围内。
- 支持 Fake-IP 和 Redir-Host。Fake-IP 需使用 IPv4 地址池 `198.18.0.0/16`，启用 IPv6 时还需 `fdfe:dcba:9876::/64`。
- 首次使用前请备份配置。请勿叠加旧版手动补丁或其他修改相同规则链的工具。

## 安装与验证

1. 在 Releases 下下载 `aipfix_版本号.tar.gz`，保留原文件名。GitHub 自动生成的 Source code 压缩包不能用于离线安装。
2. 可将同名 .sha256 文件放在一起，在 Mac 终端运行 `shasum -a 256 -c aipfix_1.1.1.tar.gz.sha256` 核验 v1.1.1。
3. 进入软件中心的离线安装页面，上传压缩包。确认 MC3 已启动，打开 MC3 AiProtection Fix 并开启自动修复。
4. 点击刷新查看规则。重启 MC3 核心以后可等待一个检查周期，或点击“立即检查并修复”。
5. 关闭测试设备上的额外代理，分别验证网页、文件上传和日常直连服务。面板只确认本机规则状态，不能证明代理节点支持 QUIC，也不能验证 AiProtection 的检测效果。

升级时可覆盖安装。卸载前先关闭自动修复，确认状态为“已关闭”，再从软件中心卸载。遇到网络异常时可先关闭插件并重启 MC3 核心，让 MC3 重建规则。

## 工作原理与限制

MC3 会保存并恢复连接标记。其他功能改写标记后，已建立连接的后续数据包可能无法匹配原有的透明代理规则。插件在 MC3 的 mangle 链中插入补充规则，保留 MC3 的分流判断，不改写 MC3 脚本和订阅。

Fake-IP 流量按目标地址池匹配。真实 IP 路径用连接标记最高位 `0x80000000` 记录 MC3 选中的新连接，后续按原方向重新经过策略判断。插件每分钟检查一次，并通过软件中心启动钩子触发检查。

**兼容性风险**　其他插件或固件可能占用同一标记位。初次启用的抽样检查无法排除后续冲突。若提示标记冲突、链结构异常或出现直连异常，请关闭修复并反馈。插件不更改 AiProtection 开关，实际防护覆盖范围未经独立验证。

## 构建和反馈

在 macOS 或 Linux 上安装 Python 3.9 或更新版本，在仓库根目录运行 `sh build.sh`。安装包和校验文件生成在 `dist/`。推送与源码版本一致的 v 开头的版本标签时，GitHub Actions 会构建并创建 Release。

反馈请注明机型、固件、MC3 版本、DNS 模式、IPv6 状态、复现步骤及脱敏日志。请勿上传订阅、完整配置、密钥、Cookie、公网 IP 或设备标识。

## 许可证

Copyright (C) 2026 Ricoreo · [GNU GPL v3 only](LICENSE) · SPDX-License-Identifier: GPL-3.0-only

本项目不附带 MC3、Mihomo、软件中心或固件。第三方组件由各自的许可证约束。软件按原样提供，不作担保。
