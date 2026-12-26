# GOSTC 6B 浏览器安装

适用于全新 Debian 13 主机，支持 amd64 和 arm64，要求 systemd 已运行。此流程使用修订版 6 的安装包。已有面板、节点、客户端或配置时，请按原有升级流程操作。

## 1. 部署到新服务器

### 在线一键部署

下载入口在 [GOSTC 公开下载中心](https://github.com/jia42520/GOSTC-Releases)。不需要 GitHub 账号、访问令牌或 GitHub CLI。先运行 `cat /etc/os-release` 确认 Debian 13。在线命令需要 curl 和 CA 证书，缺少时以 root 运行 `apt-get update && apt-get install -y ca-certificates curl`。

在 root 终端执行以下整行命令。命令先完整下载脚本，下载失败会退出，执行后清理临时文件。

```sh
(set -e; f=$(mktemp); trap 'rm -f "$f"' EXIT; curl -qfsSL --proto '=https' https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-6/install.sh -o "$f"; echo '30317eea3fd8a4ce2172084fe5dd444cbeacf805594ed23d05102a84f631241a  '"$f" | sha256sum -c -; sh "$f" --online)
```

普通用户可将最后的 `sh "$f" --online` 改为 `sudo sh "$f" --online`。自定义端口可在 `--online` 后加 `--port 18080`。仅预检加 `--check`，该模式会下载、校验安装器并检查运行环境，随后退出，不写入系统配置。预检发现缺少系统包时请补齐依赖，或运行正式安装命令自动补装。脚本按系统架构选择安装器，用脚本固定的 SHA-256 校验后才运行。需要先检查脚本内容时，可以下载 [install.sh](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261227-6/install.sh)，参照下载中心对应版本的校验值验证文件后执行。

### 离线安装

运行 `dpkg --print-architecture` 确认架构。将对应的 `gostc-wizard-debian13-架构.tar.gz` 和同名 `.sha256` 文件放到服务器上的私人目录，先从可信渠道核对校验值，再运行以下命令。已是 root 时可省略 sudo。

```sh
set -eu
name="gostc-wizard-debian13-$(dpkg --print-architecture)"
sha256sum -c "$name.tar.gz.sha256"
tar -xzf "$name.tar.gz"
cd "$name"
sudo sh install.sh --offline
```

默认使用 `127.0.0.1:8080`。如需更换端口，在第一次启动时使用 `sudo sh install.sh --offline --port 18080`，向导和面板都会使用这个端口。

只有脚本、安装器和校验文件来自同一构建时才可配套使用。显式指定 `--offline` 时，脚本不会访问 GitHub 或调用 APT。请预先安装并配置 systemd、ca-certificates、util-linux 和 procps。依赖不齐时，脚本会列出缺项并退出。在线模式可通过 APT 补齐缺项。程序已包含网页和 SQLite，服务器无需 Go、Node.js、Docker、外部数据库或 GitHub 凭据。节点和客户端保持关闭。

## 2. 打开临时链接

保持安装终端开启。向导以 gostc-panel 用户运行，仅监听本机回环地址。

- 在服务器桌面操作时，直接打开终端打印的完整链接，包括 `#` 后面的内容。
- 远程操作时，在自己电脑上另开终端，照安装提示建立 SSH 隧道，替换实际用户名和服务器地址。例如使用默认端口时执行以下命令。

```sh
ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:8080:127.0.0.1:8080 deploy@host.example.test
```

在自己电脑的浏览器中打开安装终端给出的完整链接。若电脑的 8080 端口已占用，可只把 `-L` 后的第一个 8080 和浏览器链接里的端口改为 18080。无需在防火墙开放向导端口。

安装链接有效期为 20 分钟，初始化成功后立即失效。请勿发送给别人或贴到日志中。页面载入后会清除地址栏中的令牌。刷新时请重新从安装终端打开完整链接。

## 3. 初始化和登录

1. **站点设置**　展开环境检查可查看监听地址和数据目录。填写站点名称。若已准备好 HTTPS 反向代理，可填写对外地址，如 `https://panel.example.test`。留空使用服务器本机地址。向导不配置域名、证书或反向代理。
2. **管理员账号**　输入自定义账号和 12 到 128 个字符的密码，再次输入确认。此流程不会创建默认口令。请妥善保存密码。
3. **确认安装**　核对信息，可返回修改。选择「开始安装」后才会建立配置和数据库。完成后向导关闭，systemd 启动面板并启用开机启动。
4. **登录**　页面确认面板已就绪后，选择「前往登录」。使用刚才的账号密码登录，建议开启二步验证。Cap 默认关闭。若要接入远程节点，请先部署可信 HTTPS 入口并确认站点对外地址可达。

## 中断和检查

- 提交前关闭终端或链接过期，使用同一版本和原端口重跑安装命令。新的链接会替代旧链接。程序保留未完成标记 `/etc/gostc/wizard.pending`，期间禁止直接启动面板。
- 已经提交但浏览器没有收到结果时，先看安装终端和服务状态。若仍有未完成标记，使用原命令续装。已有数据目录不会被覆盖。请勿手工删除数据库或未完成标记。
- 如果配置已保存、标记已清除，但服务未能启动，可用以下命令定位原因。修复端口或配置后，执行 `sudo gostcctl enable panel`。默认登录地址为 `http://127.0.0.1:8080/login`，远程使用时保持 SSH 隧道。

```sh
sudo gostcctl doctor
sudo gostcctl status panel
sudo gostcctl logs panel
```

配置在 `/etc/gostc/panel.env` 和 `/var/lib/gostc-panel/data/config.yaml`，数据库在 `/var/lib/gostc-panel/data/data.db`。请备份并保护整个配置和数据目录。
