# GOSTC 6B 修订版 16 · 安装与升级命令

[一键复制](https://jia42520.github.io/GOSTC-Releases/r16/) · [带校验的备用命令](https://jia42520.github.io/GOSTC-Releases/r16/verified.html) · [安装指南](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md) · [设备指南](https://github.com/jia42520/GOSTC-Releases/blob/main/DEVICES.md)

在线命令跟随 GitHub 稳定版。按面板、节点、客户端顺序逐台执行。新装支持自动识别公网 IP。升级前停写，等候流量补报并备份数据库、配置、密钥及计量目录。

## 管理面板

Debian 13 · root · Bash

新装自动识别公网 IP。核对后打开终端给出的完整 HTTPS 链接，20 分钟内有效，请勿分享。旧向导未创建管理员时，先按 Ctrl+C，再按原端口续装。

公网 IP 自动申请并续签 Let’s Encrypt 证书，无需域名。请预留公网 TCP 80 或 443，并允许 HTTPS 出站。面板端口仅向可信来源开放。运行前请确认有权使用该 IP，并同意 Let’s Encrypt 订户协议。

[订户协议](https://letsencrypt.org/repository/) · [升级并开启公网 HTTPS](https://jia42520.github.io/GOSTC-Releases/r16/#upgrade-public)

**全新安装** · 8080 · 自动申请 IP 证书

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- install
```

**升级面板** · 保持访问方式 · 更新已有公网证书

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- upgrade
```

**指定端口安装或续装** · 18080 · 支持 R13 / R14 空向导

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- install --port 18080 --access auto
```

**升级并开启公网 HTTPS** · 自动识别公网 IP · 沿用原端口

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- upgrade --access auto
```

仅限已初始化面板。先备份，再用 root 执行。系统会自动申请并续签受信任的 IP 证书，无需域名。公网 TCP 80 或 443 须可用于验证，面板端口仅向可信来源开放。

如果出现 tls: unknown certificate，请先停止输入密码。已安装的面板可用 sudo gostcctl address 核对地址和证书。检查 80 或 443 入站、HTTPS 出站、端口占用及 NAT 映射，再按终端提示重试。若面板仍在初始化，按 Ctrl+C 后在原端口续装。无法完成验证时使用 SSH 转发。

## 节点

Debian 13 · root · Bash

新装前先在面板「节点管理」中创建节点。按提示填写面板主机和端口，例如 `panel.example.com:443`，省略协议和路径。节点密钥只在终端提示时粘贴。也可使用已获证书的公网 IP 和面板端口。请保持 TLS 校验开启。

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

**查看地址和证书** · 登录地址、指纹和有效期

```bash
sudo gostcctl address
```

**检查并续签证书** · 仅在需要时签发

```bash
sudo gostcctl renew
```

**查看自动续签计划** · 检查下次运行时间

```bash
sudo systemctl list-timers --all --no-pager gostc-panel-cert.timer
```
