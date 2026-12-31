# GOSTC 6B · Debian 13 一键部署与升级

[复制部署命令](https://jia42520.github.io/GOSTC-Releases/r13/) · [修订版 13 下载](https://github.com/jia42520/GOSTC-Releases/releases/tag/v2.0.11-6b.20261231-13) · [SHA-256 校验清单](https://github.com/jia42520/GOSTC-Releases/releases/download/v2.0.11-6b.20261231-13/SHA256SUMS.txt)

支持启用了 systemd 的 Debian 13 amd64 和 arm64。全新主机使用浏览器创建管理员，已有安装请直接阅读第 4 节。新装默认关闭 Cap，不安装验证服务或生成验证密钥。

部署节点或客户端请直接查看[分角色操作指南](https://github.com/jia42520/GOSTC-Releases/blob/main/DEVICES.md)，也可以跳到本文第 6 节。

修订版 13 的 Debian 包版本为 `2.0.11+6b.20261231-13`。在线命令跟随 GitHub 稳定版。需要固定版本时，从上方下载同一架构的离线包和校验文件。已有实例请使用升级流程。

## 1. 部署到新服务器

### 在线一键部署

在运行 systemd 的 Debian 13 服务器上以 root 执行。支持 amd64 和 arm64，需要 Bash、curl 与 CA 证书，无需登录 GitHub。普通用户可先执行 `sudo -i` 进入 root 终端。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}"
```

每次新装都会自动选择 [GitHub 最新稳定版](https://github.com/jia42520/GOSTC-Releases/releases/latest)。下载失败最多重试 3 次，校验通过后才运行对应架构的安装器。只预检可在整行末尾追加 ` -- check`，自定义端口追加 ` -- --port 18080`。已有部署请使用下方升级步骤。

入口每次下载限时 30 秒，最多重试 3 次。下载失败或内容为空时不会调用安装脚本。`g` 是当前终端的临时变量，每条命令均可独立复制。如果缺少 curl，以 root 运行 `apt-get update && apt-get install -y ca-certificates curl`。确认 `/var/tmp` 可写，且允许执行经校验的程序。

**只做预检**时可以用普通用户执行。预检会下载并检查最新安装器和必要依赖，不安装软件、不启停服务、不创建快照。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- check
```

**需要改端口**时可用以下命令。向导和面板都会使用指定端口，范围为 1024 到 65535。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- --port 18080
```

线上命令会校验入口内的部署脚本，对比标签与发行附件中的 `SHA256SUMS.txt`，再核对安装器的 SHA-256、版本、架构和内置 DEB。每次只解析一次最新版本，避免发布切换时混用不同版本的清单和程序。校验失败会停止。入口信任 GitHub HTTPS 和发布仓库的维护权限，校验值不能代替独立的发布者签名。

如需先审阅入口，在空的私人目录执行以下命令。先核实下载中心提供的校验值和内容，确认可信再执行最后一步。对版本有审批要求的主机可选择下方固定版本离线包。

```bash
base=https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main
curl -qfsSm30 --retry 3 --retry-all-errors "$base/go" -o go &&
curl -qfsSm30 --retry 3 --retry-all-errors "$base/go.sha256" -o go.sha256 &&
sha256sum --check go.sha256 && bash go --help
less go
```

审阅后以 root 执行 `bash go`。预检用 `bash go check`，已有实例用 `bash go upgrade`。预检缺少依赖时请先补齐。正式在线新装会通过 APT 补装缺少的依赖。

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

### 中断和检查

- 提交前关闭终端或链接过期，重新运行在线命令，或使用同一版本和原端口重跑离线命令。新的链接会替代旧链接。程序保留未完成标记 `/etc/gostc/wizard.pending`，期间禁止直接启动面板。
- 已经提交但浏览器没有收到结果时，先看安装终端和服务状态。若仍有未完成标记，使用原命令续装。已有数据目录不会被覆盖。请勿手工删除数据库或未完成标记。
- 如果配置已保存、标记已清除，但服务未能启动，可用以下命令定位原因。修复端口或配置后，执行 `sudo gostcctl enable panel`。默认登录地址为 `http://127.0.0.1:8080/login`，远程使用时保持 SSH 隧道。

```sh
sudo gostcctl doctor
sudo gostcctl status panel
sudo gostcctl logs panel
```

配置在 `/etc/gostc/panel.env` 和 `/var/lib/gostc-panel/data/config.yaml`，数据库在 `/var/lib/gostc-panel/data/data.db`。请备份并保护整个配置和数据目录。

## 4. 一键升级已有主机

**升级前请先进入维护窗口**，暂停业务写入、等待流量补报，确认已保存原版 DEB 和可恢复的异机备份。通过新入口安装或升级成功后，在目标主机执行以下命令。

```bash
sudo gostc-update
```

旧版主机首次使用或需要刷新本机升级工具时，以 root 执行以下整行命令。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/go) && bash -c "${g:?}" -- upgrade
```

仅升级本机由 `gostc-6b` 软件包管理的角色。同版本跳过安装和重启，较新版本拒绝降级。升级会先校验下载，再停止原来运行的服务，在 `/var/backups/gostc/` 创建并核验快照，安装后按原状态启动。核对登录、账单、节点连接与流量后再开放业务。

### 从旧版升级到修订版 13

升级面板前暂停业务写入，另存数据库、配置、密钥和完整计量目录。外部 MySQL 数据库须单独做一致性备份。先在隔离环境验证恢复，再开始升级。

旧账号沿用原密码。首次通过密码登录及已启用的二步验证后，系统会更新密码存储格式。仍使用历史默认密码的管理员请立即改密。旧程序无法验证已升级的密码，回退时须同时恢复旧程序和升级前的配套备份，并先核对升级后的订单、余额和流量变化。

升级后用 `gostcctl version` 核对版本，执行 `sudo gostcctl check panel`，再登录面板检查业务。隧道套餐改价或更改支付方式、周期、数量后，原待付订单会在付款时关闭。请核对新报价后重新下单。已支付但权益尚未刷新的订单先同步权益，避免重复付款。

原来的短命令可继续使用。首次要启用新增的数据核对，请从上面的 `main/go` 在线命令进入，节点和客户端可用对应的固定入口。本机已是最新稳定版时只尝试刷新工具，不重装、不停服，也不追溯上次升级的数据。日后运行固定命令会获取届时的稳定版，以预检结果为准。

停服期间，脚本按当前主机的快照检查已有的三个角色数据目录，包括 `data/config.yaml`、SQLite 数据库、附属日志、默认节点队列和客户端文件。它还会对照环境配置与密钥摘要、密钥清单及属性，并恢复原先归 root 所有、仅一个硬链接的 `0400` 环境文件权限。核验通过后才恢复原活动服务。请为大数据库预留额外比对时间。

服务启动后，SQLite 会写入数据，待报队列会缩短。等待补报完成，通过「备份与恢复」的「核对流量」、原设备编号和双向请求核验业务。详见[设备指南第 8 节](https://github.com/jia42520/GOSTC-Releases/blob/main/DEVICES.md)，内含账单示例和中断处理。

### 升级前要确认什么

- 在有管理权限的终端执行 `gostcctl version` 和 `sudo gostcctl doctor`，记下版本和各服务状态。使用 `sudo gostc-update --check` 可单独验证最新安装器。首次使用还没有该命令时，可以用第 1 节的预检命令。预检不会替你排空业务队列。
- 确认配置使用标准目录，节点计量目录为 `/var/lib/gostc-node/traffic`。检查 `df -h /usr /var/tmp /var/backups`。下载完成后 `/usr` 和 `/var/tmp` 各需保留至少 256 MiB，备份分区需能容纳未压缩快照并额外留出 512 MiB。共享分区要按总空间预留。
- 自定义计量目录、指向外部数据的链接、自定义 systemd 配置、外置数据或旧式本机 Cap 密钥，请先人工核对并备份。使用外部 Cap 的站点需保留配对的 HTTPS 地址和密钥。遇到恢复暂停标记、服务异常、安装未完成或包锁定时，先查明原因。不要删除队列或强制解除保护。
- 维护窗口内禁止其他人并行升级、修改配置或重启服务。多机部署按面板、各节点、客户端依次升级。远端设备不会被面板自动替换。已手动停止的服务会保持停止。

### 突然断电与计量恢复

自修订版 12 起，按中继出口实际接受的有效载荷计量。升级节点和客户端后，普通 TCP 和 UDP 上传会等节点同步计量日志后再交给目标服务。Linux 节点也会在放行 UDP 回包和每次 TCP 写入的末段前同步本地日志。并发连接可以共用一次磁盘同步。

普通 TCP 下载的中间段会等节点同步本地日志，或等面板完成进度直写。Linux 面板在数据库旁使用一个 16 MiB 的隐藏文件 `.traffic-progress.v1` 保存进度，不保存业务载荷。面板不可用、系统不支持直写或进度空间已满时，节点等本地同步。请保留面板数据和节点队列中的隐藏文件。

如需每个 TCP 短段都等节点强制刷盘，请在 `/etc/gostc/node.env` 设置 `GOSTC_TCP_SYNC=always`。如需逐包同步 UDP，设置 `GOSTC_UDP_SYNC=always`。两项可以独立启用。在维护窗口执行 `sudo systemctl restart gostc-node` 使设置生效。重启会断开现有连接，逐段或逐包同步可能显著降低吞吐。删除相应设置并重启可恢复默认值。

断电后使用原地址、密钥和队列目录重连。节点先补报完整日志，再由面板按事件编号核对进度，只补入账缺口。等待队列清空后，在面板「备份与恢复」运行「核对流量」。若日志提示写入中断，保留 `.incomplete` 文件供排查。请勿清除队列、重复导入记录或手动扣费。

在途数据可能留在发送缓冲区，计量因此可能高于接收端已读字节。直写绕过来宾系统页缓存，设备自身仍可能有易失写缓存。两端存储同时失电、磁盘损坏或内核提前发送时，仍可能丢失尚未同步的尾部字节。使用易失写缓存且要求严格同步时，建议启用逐段同步，并确认存储设备支持断电保护。旧版端点、STCP 和不支持相应套接字选项的系统保留各自的转发方式。

### 执行过程和验收

1. 入口从公开仓库的 `releases/latest` 获取 GitHub 指定的稳定版，限定仓库和标签格式。每次查询会要求刷新缓存并加入一次性请求参数，避免刚发布后误用旧的跳转。锁定版本后，同一次执行只使用该标签的下载地址。下载过程中单个请求最多尝试 4 次，重试间隔为 1、2、4 秒。临时文件每次重新创建。清单不一致、缺项、重复、文件损坏或版本不符会阻止安装。
2. 确认有更新后，检查本机配置、服务状态和空间。依次停客户端、节点和面板，在 `/var/backups/gostc/时间-随机串/` 保存 `upgrade.txt`、`state.tar` 与 `SHA256SUMS`。完成比对后才执行单文件安装器的 `install` 操作。整个过程中都不会重跑初始化向导。
3. 安装后核对 dpkg 状态、程序文件、已有的角色配置及密钥，再按面板、节点、客户端顺序恢复原本运行的角色。运行中的面板还会检查本机登录页和数据库。服务已启动只代表进程通过初步检查，仍需管理员完成实际登录、节点握手、隧道连通性、待补报队列、订单及余额核对。
4. `/usr/local/sbin/gostc-update` 由新入口单独管理。如果发现已有其他同名文件，保留原文件，并在终端提示继续使用在线升级命令。当前版本已是最新时，首次运行在线升级命令也可以安装此工具。不会设置后台自动升级任务。

```bash
gostcctl version
sudo gostcctl doctor
sudo systemctl is-active gostc-panel
sudo gostcctl logs panel
```

最后两行适用于部署并启用面板的主机。节点或客户端主机将角色改为 `node` 或 `client`。不要公开未脱敏的日志。

### 快照的保存和验证

快照目录只允许 root 访问。快照包含 `/etc/gostc`、存在的 `/var/lib/gostc-panel`、`/var/lib/gostc-node` 和 `/var/lib/gostc-client`、程序及配套服务文件。归档为未加密的 tar，包含数据库、业务信息、密钥和流量队列。离机保存前先加密，备份密钥另行保管。外置证书、反向代理、系统覆盖配置及其他主机的队列需另外备份。请单独保留匹配旧版本的 DEB 和整机快照。

在 root 终端将第一行替换成程序打印的实际目录，校验并查看目录记录。切勿直接向运行中的根目录解包。

```bash
cd /var/backups/gostc/实际快照目录 && sha256sum --check SHA256SUMS && cat upgrade.txt
```

脚本会保留每次升级的快照。定期核对异机副本和恢复演练结果，再按自己的保留期限清理旧副本。

## 5. 出错时如何恢复

| 现象 | 处理方式 |
| --- | --- |
| 连接超时、断开或 5xx | 允许本机访问 raw.githubusercontent.com、github.com 和 GitHub 的发行附件下载域名。先检查时间、DNS、代理和 CA 证书。重试耗尽后可重跑原命令，或在另一台机器校验后使用同版离线包。 |
| 提示校验失败、标签异常 | 停止操作。检查代理缓存、目标版本和两份清单。不要绕过证书和 SHA-256 检查，也不要运行临时目录里的文件。 |
| 正在执行其他部署 | 等待当前任务结束。检查安装终端、systemd 和 dpkg 状态，不要强行删除锁。 |
| 浏览器向导中断 | 重新执行新装命令，会从 `/etc/gostc/wizard.pending` 读取初次选定的版本和端口。原版本已无法下载时使用同一版本的已校验离线包续装。 |
| 升级后文件清单、权限或内容不同 | 保持停服，保留 `upgrade.pending` 和快照，记录错误。归档比对失败时查看快照目录里的 `state.diff`，文件名可能敏感。先在隔离机核对差异，请勿强行重启或直接覆盖数据库。 |
| 停服或备份失败 | 脚本会尝试恢复原来运行的角色。检查原版服务状态、空间、权限、磁盘和配置，确认登录与计量正常后再安排升级。 |
| 替换程序或重新启动失败，或主机意外断电 | 暂停业务，保留现场。检查 `/var/backups/gostc/upgrade.pending` 中的原版本、目标版本、快照路径和原活动角色。若中断发生在备份期间，快照可能不完整。脚本不会自动降级或覆盖数据库。 |

出现升级未完成标记时，先记录以下结果，再决定是修复新版本还是隔离恢复旧版本。

```bash
sudo cat /var/backups/gostc/upgrade.pending
sudo dpkg --audit
gostcctl version
sudo gostcctl doctor
```

- 如果软件包已正确安装，先修复配置、权限或端口占用，再按原活动角色依次执行 `sudo gostcctl check panel`、`sudo gostcctl start panel`，验证后再启动原有节点和客户端。不要为未启用的角色新建密钥。
- 如果需要回退，先封存故障时刻的整套数据，在隔离环境恢复旧版整机快照，或使用旧版 DEB 配合相同时点的配置和数据。核对新增交易、续费和流量差额，始终保持只有一套面板可写。不得用旧程序直接连接可能已迁移的新库。
- **只有完成修复、核账和服务验收后**，才由管理员把 `/var/backups/gostc/upgrade.pending` 移入该次快照的私人目录留档。未确认前该标记会阻止下一次安装或升级。

## 6. 节点和客户端一键安装与升级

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
