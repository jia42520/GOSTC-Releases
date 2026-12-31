# GOSTC 修订版 15 · 部署命令

[常用命令](https://jia42520.github.io/GOSTC-Releases/r15/) · [订户协议](https://letsencrypt.org/repository/) · [修订版 15 下载](https://github.com/jia42520/GOSTC-Releases/releases/tag/v2.0.11-6b.20261231-15) · [安装与恢复](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md) · [设备指南](https://github.com/jia42520/GOSTC-Releases/blob/main/DEVICES.md)

- 在对应主机按面板 → 节点 → 客户端的顺序执行。每次只选一个操作。Debian 13 系统服务使用 root 和 Bash，支持 amd64、arm64，需启用 systemd。
- 常规在线命令会获取运行时的最新稳定版。预检和正式执行各查一次版本。限定版本时，请使用修订版 15 发行包。
- 若 GitHub Raw 下载失败，常规 Bash 命令会自动改从 GitHub Pages 获取同一份入口脚本。入口通过 SHA-256 校验后才执行。看到 503 后请等命令结束，勿重复启动。
- 升级前暂停业务写入，等待节点补报完成，另存配置、密钥、面板数据、节点流量目录和隐藏文件。Debian 三个角色共用软件包，升级会短暂停止同机运行的服务。

## 01　面板

公网 IP 自动申请并续签 Let’s Encrypt 证书，无需域名。请预留公网 TCP 80 或 443，并允许 HTTPS 出站。面板端口仅向可信来源开放。运行前请确认有权使用该 IP，并同意 Let’s Encrypt 订户协议。新装请保持终端开启，核对公网 IP 后打开有效期为 20 分钟的 HTTPS 安装链接。切勿转发。「仅升级」保留原访问方式并检查已有公网证书。「升级并开启公网 HTTPS」自动识别公网 IP 并沿用原端口。请使用证书对应的 IP 和面板原端口。

**全新安装**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" install)
```

**仅升级**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" upgrade)
```

**仅预检**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" check)
```

**升级并开启公网 HTTPS**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" upgrade --access auto)
```

仅限已初始化面板。先备份，再用 root 执行。系统会自动申请并续签受信任的 IP 证书，无需域名。公网 TCP 80 或 443 须可用于验证，面板端口仅向可信来源开放。

如果出现 tls: unknown certificate，请先停止输入密码。已安装的面板可用 sudo gostcctl address 核对地址和证书。检查 80 或 443 入站、HTTPS 出站、端口占用及 NAT 映射，再按终端提示重试。若面板仍在初始化，按 Ctrl+C 后在原端口续装。无法完成验证时使用 SSH 转发。

## 02　节点

在面板「节点管理」创建节点。新装时输入面板地址，如 panel.example.com:443，省略协议和路径。提示输入密钥时粘贴节点专属密钥，输入不回显。升级沿用原配置。

**全新安装**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" node install)
```

**仅升级**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" node upgrade)
```

**仅预检**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" node check)
```

## 03　客户端后台服务

在面板「客户端」添加设备，从「连接方式」获取该设备的密钥。以 root 运行并按提示输入面板主机和端口、客户端密钥。默认启用 TLS。节点和客户端分别使用各自的密钥。

**全新安装**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" client install)
```

**仅升级**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" client upgrade)
```

**仅预检**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" client check)
```

## 04　部署后核对

在每台 Debian 主机查看版本，修订版 15 应显示 2.0.11+6b.20261231-15。确认面板可登录、节点和客户端在线，再验证隧道。升级后到「备份与恢复」执行「核对流量」。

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
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | if command -v sha256sum >/dev/null; then sha256sum -c -; else shasum -a 256 -c -; fi && bash "$f" client install)
```

**仅升级**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | if command -v sha256sum >/dev/null; then sha256sum -c -; else shasum -a 256 -c -; fi && bash "$f" client upgrade)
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

**固定修订版 15 新装面板**

```bash
(h=5d94afc2b093023e9b96a86ffb446fdd6cbdb1e0aae444ff53c2922a87223f20; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/v2.0.11-6b.20261231-15/install.sh" || curl -qfsSm30 -L --proto-redir '=https' --retry 2 --retry-all-errors -o "$f" "https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261231-15/install.sh" || exit 1; echo "$h  $f" | sha256sum -c - && sh "$f" --online)
```

**18080 端口新装或 R13 / R14 空向导续装**

```bash
(h=d4bdcd3e9813c7c286e361014fa8733d60e778c7dac928c3d67868da34e42e3a; f=$(mktemp /var/tmp/gostc.XXXXXXXX) || exit 1; trap 'rm -f "$f"' EXIT; curl -qfsSm30 -o "$f" "https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/docs/r15/$h.sh" || curl -qfsSm30 --retry 2 --retry-all-errors -o "$f" "https://jia42520.github.io/GOSTC-Releases/r15/$h.sh" || exit 1; echo "$h  $f" | sha256sum -c - && bash "$f" install --port 18080 --access auto)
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

## 面板证书维护

仅限已安装的新版面板。定时器随面板启动，每小时检查一次。

**查看地址和证书**

```bash
sudo gostcctl address
```

**检查并续签证书**

```bash
sudo gostcctl renew
```

**查看自动续签计划**

```bash
sudo systemctl list-timers --all --no-pager gostc-panel-cert.timer
```
