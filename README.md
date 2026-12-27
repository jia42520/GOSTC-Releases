# GOSTC 下载中心

**[一键复制部署命令](https://jia42520.github.io/GOSTC-Releases/r12/)** · [在线查看 Markdown 清单](https://github.com/jia42520/GOSTC-Releases/blob/main/docs/r12/commands.md) · [下载 HTML](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/GOSTC-r12-deploy-commands.html) · [下载 Markdown](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/GOSTC-r12-deploy-commands.md)

建议从上方复制页选择面板、节点或客户端命令。页面中的 Debian 命令在 GitHub Raw 不可用时自动切换到 GitHub Pages，执行前校验入口脚本的 SHA-256。常规在线命令会获取执行时的最新稳定版。

[发行版 v2.0.11-6b.20261227-12](https://github.com/jia42520/GOSTC-Releases/releases/tag/v2.0.11-6b.20261227-12) · [安装包及脚本 SHA-256](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/SHA256SUMS.txt) · [安装、升级与恢复说明](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md)

**修订版 12** 修复了节点断电后普通 TCP 和 UDP 可能少计的问题。先备份面板数据、配置、密钥和节点计量目录，再依次升级面板、节点和客户端。新版节点与客户端配套使用后，上传数据在计量日志同步后交付。断电恢复后请等补报完成，再到面板「备份与恢复」核对流量。

**修订版 10** 在节点安装窗口和客户端连接方式中提供固定命令，支持保留原配置的一键升级。旧面板也可直接使用下方命令。

所有安装包、节点包和客户端均可直接下载，无需 GitHub 账号。普通用户选「客户端」，部署面板的管理员可直接使用下方 Debian 13 命令。

修订版 9 修复 P2P 直连中断后新连接长时间等待的问题，并提升普通 UDP 小包的转发和计量性能。请依次升级面板、节点和客户端。开启中继回退时，P2P 两端都升级后，新连接才会在发送业务数据前检查直连。已经建立的业务流中断后需由应用重连。升级前请[备份数据和配置](INSTALL.md)。

**从修订版 10 或 11 升级**　固定命令继续可用。首次请用下方对应角色的在线 `upgrade` 命令刷新工具。新版 Debian 13 入口在恢复服务前，按停服快照核对数据库、流量队列、配置和密钥。已是最新版本时，刷新工具无需重启。见[设备指南第 8 节](https://github.com/jia42520/GOSTC-Releases/blob/main/DEVICES.md)的升级步骤和断线补报实测。

## 节点和客户端一键安装与升级

在运行程序的目标设备上执行。同一条命令可用于新装和升级，无需填写版本号或架构。**新装时只在本机提示中录入密钥。** 升级前先备份，确认原目录和运行用户。详见[分平台操作、旧目录、校验和故障处理](https://github.com/jia42520/GOSTC-Releases/blob/main/DEVICES.md)。

**节点**　Debian 13 用 root 执行。也能识别面板下发的 Linux 节点。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/node) && bash -c "${g:?}"
```

**客户端**　Debian 13 用 root 安装后台服务。Linux 和 macOS 用普通用户安装独立客户端，之后运行 `"$HOME/GOSTC-Client/connect.sh"`。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client) && bash -c "${g:?}"
```

**Windows 客户端**　用 PowerShell 7.4 或更新版执行，之后运行 `& "$HOME\GOSTC-Client\connect.ps1"`。

```powershell
& ([scriptblock]::Create((Invoke-RestMethod https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client.ps1 -MaximumRetryCount 3 -RetryIntervalSec 2 -ConnectionTimeoutSeconds 30)))
```

仅升级时，Bash 整行末尾加 ` -- upgrade`，PowerShell 加 ` -Mode upgrade`。仅预检时将 `upgrade` 换成 `check`。已有手动解压版先退出程序，并按指南指定原目录。Debian 服务共用软件包，更新会短暂停止本机运行中的角色。后续可在已装新版工具的主机上直接用 `sudo gostc-update node` 或 `sudo gostc-update client`。

## 客户端与平台包

Intel 和 AMD 64 位处理器选 x64（amd64），Apple 芯片和其他 64 位 ARM 设备选 ARM64。平台包同时包含面板和节点程序，适用于自行管理进程的管理员。Windows x64 包含图形程序。

| 系统 | 客户端 x64 | 客户端 ARM64 | 平台包 x64 | 平台包 ARM64 |
|---|---|---|---|---|
| Windows | [ZIP](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-client-6b-windows-amd64.zip) | [ZIP](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-client-6b-windows-arm64.zip) | [ZIP](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-6b-windows-amd64.zip) | [ZIP](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-6b-windows-arm64.zip) |
| macOS | [TAR.GZ](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-client-6b-darwin-amd64.tar.gz) | [TAR.GZ](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-client-6b-darwin-arm64.tar.gz) | [TAR.GZ](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-6b-darwin-amd64.tar.gz) | [TAR.GZ](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-6b-darwin-arm64.tar.gz) |
| Linux | [TAR.GZ](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-client-6b-linux-amd64.tar.gz) | [TAR.GZ](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-client-6b-linux-arm64.tar.gz) | [TAR.GZ](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-6b-linux-amd64.tar.gz) | [TAR.GZ](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-6b-linux-arm64.tar.gz) |

校验后完整解压，在面板「客户端」中新增设备，打开「查看连接方式」。Linux 和 macOS 用户在解压目录中运行 `./connect.sh`，Windows 用户在 PowerShell 中运行 `.\connect.ps1`。按提示输入面板地址和设备密钥，回到面板确认在线。请勿分享个人密钥或使用过的程序目录。

## Debian 13 一键安装

在运行 systemd 的 Debian 13 服务器上以 root 执行。支持 amd64 和 arm64，需要 Bash、curl 与 CA 证书，无需登录 GitHub。普通用户可先执行 `sudo -i` 进入 root 终端。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}"
```

每次新装都会自动选择 [GitHub 最新稳定版](https://github.com/jia42520/GOSTC-Releases/releases/latest)。下载失败最多重试 3 次，校验通过后才运行对应架构的安装器。只预检可在整行末尾追加 ` -- check`，自定义端口追加 ` -- --port 18080`。已有部署请使用下方升级步骤。

如果系统缺少依赖，安装时需能访问 Debian 软件源。脚本默认使用 `127.0.0.1:8080`。远程部署请保持安装终端开启，在自己的电脑建立 SSH 转发，按提示打开带一次性令牌的完整链接，创建管理员并设置密码。不要把安装链接发给他人。新装默认关闭 Cap，可按需对接外部服务。已有部署请先备份，避免用新装向导升级。

[查看固定入口](go) · [入口 SHA-256](go.sha256) · [预检、改端口、升级与恢复](INSTALL.md)

### 当前发行版的离线包和单文件程序

| 架构 | 安装器 | 离线向导 | 离线 ZIP | 软件包 |
|---|---|---|---|---|
| amd64 | [ELF](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-debian13-amd64) · [校验](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-debian13-amd64.sha256) | [TAR.GZ](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-wizard-debian13-amd64.tar.gz) · [校验](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-wizard-debian13-amd64.tar.gz.sha256) | [ZIP](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/GOSTC-6B-Debian13-amd64.zip) · [校验](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/GOSTC-6B-Debian13-amd64.zip.sha256) | [DEB](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-6b-debian13-amd64.deb) |
| arm64 | [ELF](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-debian13-arm64) · [校验](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-debian13-arm64.sha256) | [TAR.GZ](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-wizard-debian13-arm64.tar.gz) · [校验](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-wizard-debian13-arm64.tar.gz.sha256) | [ZIP](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/GOSTC-6B-Debian13-arm64.zip) · [校验](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/GOSTC-6B-Debian13-arm64.zip.sha256) | [DEB](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-6b-debian13-arm64.deb) |

[下载脚本](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/install.sh) · [脚本校验文件](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/install.sh.sha256)。离线安装请选择一种压缩格式，核对校验值后解压，在解压目录内运行 `sudo sh install.sh --offline`。单独安装 DEB 不会自动启动浏览器向导。已有程序目录或服务时请先运行 `sudo gostcctl doctor`。

离线安装前请先配置好 `systemd`、`ca-certificates`、`util-linux` 和 `procps`。指定 `--offline` 后，如有缺项，脚本会列出缺项并退出，不会调用 APT。

## 从旧版升级

**升级前请先进入维护窗口**，暂停业务写入、等待流量补报，确认已保存原版 DEB 和可恢复的异机备份。通过新入口安装或升级成功后，在目标主机执行以下命令。

```bash
sudo gostc-update
```

旧版主机首次使用或需要刷新本机升级工具时，以 root 执行以下整行命令。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- upgrade
```

仅升级本机由 `gostc-6b` 软件包管理的角色。同版本跳过安装和重启，较新版本拒绝降级。升级会先校验下载，再停止原来运行的服务，在 `/var/backups/gostc/` 创建并核验快照，安装后按原状态启动。核对登录、账单、节点连接与流量后再开放业务。详见[升级、快照与故障处理](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md)。

### 手动升级固定版本

已有 Debian 软件包部署请先确认当前版本，并保留已校验的旧包。暂停业务写入，完成节点补报，停止相关服务，将配置、密钥、数据库和业务状态一起备份。确认备份可恢复后，下载并校验上表中与主机架构匹配的单文件安装器，在下载目录执行以下命令。

```sh
app="gostc-debian13-$(dpkg --print-architecture)"
sha256sum -c "$app.sha256" && chmod 700 "$app" && "./$app" check && sudo "./$app" install
```

核对版本、配置和数据后，仅启动原先使用的服务。面板主机可执行 `sudo gostcctl check panel`，确认正常后执行 `sudo gostcctl start panel` 并用原账号登录。

回退前另存升级后的完整快照。在隔离环境恢复旧程序及其配套的升级前备份，验证旧账号和数据，核对升级后新增的业务记录，再恢复流量。请勿用旧程序直接打开新版数据库。

## 节点包

[Linux amd64](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-linux-amd64.gz) · [Linux arm64](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/gostc-linux-arm64.gz) · [双架构 ZIP](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/node-packages.zip)

Debian 13 面板已随包提供两种 Linux 节点程序。一键安装节点时无需再下载。手动分发时将双架构 ZIP 解压得到 `node-packages` 目录，保留两个文件的 `.gz` 扩展名。节点密钥由自己的面板签发，与下载无关。

## 校验与安全

将压缩包与 [校验清单](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-12/SHA256SUMS.txt) 放在同一目录。按实际文件名核对对应行，示例如下。

```sh
# Debian / Linux
sha256sum --check --ignore-missing SHA256SUMS.txt
# macOS
shasum -a 256 gostc-client-6b-darwin-arm64.tar.gz
```

```powershell
Get-FileHash .\gostc-client-6b-windows-amd64.zip -Algorithm SHA256
```

只运行校验一致的文件。发行包未做商业代码签名或公证，请遵守组织的安全策略。GitHub 自动生成的 `Source code` 压缩包仅含本下载页、说明、许可声明、安装脚本和校验清单。实际程序请从上方表格或发行版附件获取。

[FRP 组件许可声明](FRP-NOTICES.txt)
