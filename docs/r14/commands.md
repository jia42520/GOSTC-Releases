# GOSTC 6B 修订版 14 · 安装与升级命令

[一键复制](https://jia42520.github.io/GOSTC-Releases/r14/) · [带校验的备用命令](https://jia42520.github.io/GOSTC-Releases/r14/verified.html) · [安装指南](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md) · [设备指南](https://github.com/jia42520/GOSTC-Releases/blob/main/DEVICES.md)

在线命令跟随 GitHub 稳定版。按面板、节点、客户端顺序逐台执行。新装支持自动识别公网 IP。升级前停写，等候流量补报并备份数据库、配置、密钥及计量目录。

## 管理面板

Debian 13 · root · Bash

新装自动识别公网 IP。核对 IP 和自签名证书的 SHA-256 指纹后，用浏览器打开终端给出的完整 HTTPS 链接，20 分钟内有效。仅向可信来源放行对应 TCP 端口。若 R13 正停在 18080 端口的空向导，先按 Ctrl+C，再运行下方的「指定端口安装或续装」。

**全新安装** · 8080 · 自动识别公网 IP

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- install
```

**升级面板** · 保留原配置和访问方式

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- upgrade
```

**指定端口安装或续装** · 18080 · 支持未初始化的 R13

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- install --port 18080 --access auto
```

**升级并开启公网 HTTPS** · 自动识别公网 IP · 沿用原端口

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- upgrade --access auto
```

仅限已初始化面板。备份后用 root 执行，切换时会短暂停服。请自行配置安全组、防火墙和 NAT，仅向可信来源放行端口。

出现 tls: unknown certificate 时，对端未接受证书。公网 IP 入口默认使用自签名证书。在浏览器查看证书的 SHA-256 指纹，与服务器上 sudo gostcctl address 的输出比对。安装尚未完成时，请与向导终端显示的指纹比对。指纹不符或无法查看时，请勿输入账号密码，改用 SSH 转发。重复升级不会消除自签名证书警告。长期使用建议配置受信任的 HTTPS 证书。

## 节点

Debian 13 · root · Bash

新装前先在面板「节点管理」中创建节点。按提示填写面板主机和端口，例如 `panel.example.com:443`，省略协议和路径。节点密钥只在终端提示时粘贴。节点和客户端需要可信 HTTPS，接入前请配置可信证书或反向代理。

**全新安装** · 后台服务

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/node) && bash -c "${g:?}" -- install
```

**升级节点** · 沿用原密钥

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/node) && bash -c "${g:?}" -- upgrade
```

## Linux / macOS 客户端

Bash

Debian 13 上用 root 安装后台服务。Linux 或 macOS 上用普通用户安装独立客户端。先在面板「客户端」添加设备并获取专属密钥，升级独立版前先退出进程。

**全新安装** · 按执行身份选择安装方式

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client) && bash -c "${g:?}" -- install
```

**升级客户端** · 在原用户下运行

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client) && bash -c "${g:?}" -- upgrade
```

**启动连接** · 仅限独立客户端

```bash
"$HOME/GOSTC-Client/connect.sh"
```

## Windows 客户端

PowerShell 7.4+

使用普通用户打开 PowerShell。升级前退出客户端和图形界面。安装或升级完成后，使用「启动连接」命令重新连接。

**全新安装** · 默认用户目录

```powershell
& ([scriptblock]::Create((Invoke-RestMethod https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client.ps1 -MaximumRetryCount 3 -RetryIntervalSec 2 -ConnectionTimeoutSeconds 30))) -Mode install
```

**升级客户端** · 保留原连接设置

```powershell
& ([scriptblock]::Create((Invoke-RestMethod https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client.ps1 -MaximumRetryCount 3 -RetryIntervalSec 2 -ConnectionTimeoutSeconds 30))) -Mode upgrade
```

**启动连接** · 独立客户端

```powershell
& "$HOME\GOSTC-Client\connect.ps1"
```

## 快捷升级

Debian 13 · Bash

已通过在线入口安装并已有 `gostc-update` 工具时，可以使用以下短命令。找不到命令时，使用上方对应角色的完整在线升级命令。

**面板升级** · 本机软件包

```bash
sudo gostc-update
```

**节点升级** · 节点主机

```bash
sudo gostc-update node
```

**客户端升级** · 客户端服务主机

```bash
sudo gostc-update client
```

## 检查与维护

Debian 13 · Bash

安装依赖仅用于缺少工具的系统。重启会中断当前连接，请按需执行，完成后核对登录、设备在线状态和流量。

**安装基础依赖** · 缺少依赖时用 root 执行

```bash
apt-get update && apt-get install -y bash curl ca-certificates
```

**检查更新** · 只做预检

```bash
sudo gostc-update --check
```

**查看版本** · 当前软件包

```bash
gostcctl version
```

**系统诊断** · 检查本机服务

```bash
sudo gostcctl doctor
```

**重启面板**

```bash
sudo gostcctl restart panel
```

**重启节点**

```bash
sudo gostcctl restart node
```

**重启客户端** · 后台服务

```bash
sudo gostcctl restart client
```
