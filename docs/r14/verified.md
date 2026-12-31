# GOSTC 修订版 14 · 部署命令

[常用命令](https://jia42520.github.io/GOSTC-Releases/r14/) · [修订版 14 下载](https://github.com/jia42520/GOSTC-Releases/releases/tag/v2.0.11-6b.20261231-14) · [安装与恢复](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md) · [设备指南](https://github.com/jia42520/GOSTC-Releases/blob/main/DEVICES.md)

- 在对应主机按面板 → 节点 → 客户端的顺序执行。每次只选一个操作。Debian 13 系统服务使用 root 和 Bash，支持 amd64、arm64，需启用 systemd。
- 常规在线命令会获取运行时的最新稳定版。预检和正式执行各查一次版本。限定版本时，请使用修订版 14 发行包。
- 若 GitHub Raw 下载失败，常规 Bash 命令会自动改从 GitHub Pages 获取同一份入口脚本。入口通过 SHA-256 校验后才执行。看到 503 后请等命令结束，勿重复启动。
- 升级前暂停业务写入，等待节点补报完成，另存配置、密钥、面板数据、节点流量目录和隐藏文件。Debian 三个角色共用软件包，升级会短暂停止同机运行的服务。

## 01　面板

新装请保持终端开启，核对公网 IP 和证书指纹后打开 HTTPS 安装链接。20 分钟内有效，切勿转发。「仅升级」保持原访问方式。「升级并开启公网 HTTPS」自动识别公网 IP 并沿用原端口。远程设备接入前请先配置可信 HTTPS 和 WebSocket 转发。

**全新安装**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" install)
```

**仅升级**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" upgrade)
```

**仅预检**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" check)
```

**升级并开启公网 HTTPS**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" upgrade --access auto)
```

仅限已初始化面板。备份后用 root 执行，切换时会短暂停服。请自行配置安全组、防火墙和 NAT，仅向可信来源放行端口。

出现 tls: unknown certificate 时，对端未接受证书。公网 IP 入口默认使用自签名证书。在浏览器查看证书的 SHA-256 指纹，与服务器上 sudo gostcctl address 的输出比对。安装尚未完成时，请与向导终端显示的指纹比对。指纹不符或无法查看时，请勿输入账号密码，改用 SSH 转发。重复升级不会消除自签名证书警告。长期使用建议配置受信任的 HTTPS 证书。

## 02　节点

在面板「节点管理」创建节点。新装时输入面板地址，如 panel.example.com:443，省略协议和路径。提示输入密钥时粘贴节点专属密钥，输入不回显。升级沿用原配置。

**全新安装**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" node install)
```

**仅升级**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" node upgrade)
```

**仅预检**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" node check)
```

## 03　客户端后台服务

在面板「客户端」添加设备，从「连接方式」获取该设备的密钥。以 root 运行并按提示输入面板主机和端口、客户端密钥。默认启用 TLS。节点和客户端分别使用各自的密钥。

**全新安装**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" client install)
```

**仅升级**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" client upgrade)
```

**仅预检**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" client check)
```

## 04　部署后核对

在每台 Debian 主机查看版本，修订版 14 应显示 2.0.11+6b.20261231-14。确认面板可登录、节点和客户端在线，再验证隧道。升级后到「备份与恢复」执行「核对流量」。

**已安装版本**

```bash
gostcctl version
```

**服务诊断**

```bash
gostcctl doctor
```

**仅缺少依赖时**

```bash
apt-get update && apt-get install -y bash curl ca-certificates
```

## Linux 和 macOS 独立客户端

用普通用户运行，默认目录为 ~/GOSTC-Client。升级前先退出原进程，升级后重新连接。手动解压至其他目录的旧版，请先查设备指南。

**全新安装**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | if command -v sha256sum >/dev/null; then sha256sum -c -; else shasum -a 256 -c -; fi && bash "$f" client install)
```

**仅升级**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | if command -v sha256sum >/dev/null; then sha256sum -c -; else shasum -a 256 -c -; fi && bash "$f" client upgrade)
```

**启动连接**

```bash
"$HOME/GOSTC-Client/connect.sh"
```

## Windows 独立客户端

在 PowerShell 7.4 或更新版本中以普通用户执行。升级前退出客户端及图形界面。以下命令使用默认安装目录。

**全新安装**

```powershell
& ([scriptblock]::Create((Invoke-RestMethod https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client.ps1 -MaximumRetryCount 3 -RetryIntervalSec 2 -ConnectionTimeoutSeconds 30))) -Mode install
```

**仅升级**

```powershell
& ([scriptblock]::Create((Invoke-RestMethod https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client.ps1 -MaximumRetryCount 3 -RetryIntervalSec 2 -ConnectionTimeoutSeconds 30))) -Mode upgrade
```

**启动连接**

```powershell
& "$HOME\GOSTC-Client\connect.ps1"
```

## 常用补充命令

下列固定版本命令只适用于空白面板主机。指定端口的新装命令和本机升级工具均跟随 GitHub 稳定版。从旧版首次升级时优先选用上方的完整在线升级命令。

**固定修订版 14 新装面板**

```bash
(h=420eb40b43ec3324de0afbad8a1437b31c608b5488138a9ab66e0e3ca6c77d56; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/v2.0.11-6b.20261231-14/install.sh" || curl -qfsSm30 -L --proto-redir '=https' --retry 2 --retry-all-errors -o "$f" "https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261231-14/install.sh" || exit 1; echo "$h  $f" | sha256sum -c - && sh "$f" --online)
```

**面板新装或 R13 空向导续装用 18080 端口**

```bash
(h=0b4d5691f34dcde4dcdc26b3ccabf04d360edbce167e155fee9d8912462ac75c; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r14/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r14/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" install --port 18080 --access auto)
```

**本机包升级**

```bash
sudo gostc-update
```

**本机节点升级**

```bash
sudo gostc-update node
```

**本机客户端升级**

```bash
sudo gostc-update client
```
