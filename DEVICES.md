# GOSTC 节点与客户端安装、升级和验收

[复制部署命令](https://jia42520.github.io/GOSTC-Releases/r16/) · [修订版 16 下载](https://github.com/jia42520/GOSTC-Releases/releases/tag/v2.0.11-6b.20261231-16) · [最新稳定版](https://github.com/jia42520/GOSTC-Releases/releases/latest) · [面板部署与升级](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md)

R16 在公网 IP 上自动申请并续签受信任的 HTTPS 证书。先用 `sudo gostcctl address --trusted` 核对面板入口，再将相同 IP 和端口填入节点和客户端，保持 TLS 开启。公网证书会自动更新，不要把短期证书固定到设备上。使用域名反向代理时，需要匹配域名的证书和 WebSocket 转发。

### 自签名面板的节点安装

1. 在面板服务器上执行 `sudo gostcctl address`。用可信控制台核对登录地址和 HTTPS 证书的 64 位 SHA-256 指纹。只把公开证书交给节点，**不要复制包含私钥的 `panel-https.json`**。
2. 在「节点管理 → 一键安装」填写面板的 `https://IP:端口`，省略 `/login`。选择 SSH 自动安装时，先在目标主机控制台核对弹窗所示算法的 SSH 主机指纹，再确认登录。选择命令行安装时，核对弹窗里的面板证书指纹，把完整命令粘贴到目标主机的 root 终端。命令 10 分钟内有效，只能领取一次。命令中含临时授权，不要发给别人。
3. 只在使用内置自签名证书且 HTTPS 入口的 IP 和端口一致时，面板才会附带证书。命令从首次下载脚本起就校验证书。两种安装方式都把证书保存到 `/opt/gostc-node-编号/panel.crt`，由该节点服务的 `SSL_CERT_FILE` 引用。其他服务和系统 CA 保持原样。面板确认本次进程注册且服务检查成功后才显示安装成功。
4. 更换自签名证书后核对新指纹，再从原节点卡片重新执行 SSH 安装或生成新命令。重装会短暂中断连接，原命令无法使用新证书。改用公有可信域名后重新安装会清理旧证书引用。失败回滚会恢复原有程序、密钥、服务单元和证书。原证书已经失效时仍要更新证书才能联网。

**使用 Debian 固定入口时**，每个节点只选择一种安装方式。已有 `gostc-node.service` 的主机请保留原服务和队列。新装时，同机面板地址匹配会自动核对指纹。跨机交互安装若提示证书不受信任，请从面板控制台独立取得指纹。无人值守新装可用下列参数，需要 `openssl` 和 `coreutils`。请先从[本版入口](https://raw.githubusercontent.com/jia42520/GOSTC-Releases/v2.0.11-6b.20261231-16/node)取得 `node`，用[同版摘要](https://raw.githubusercontent.com/jia42520/GOSTC-Releases/v2.0.11-6b.20261231-16/node.sha256)核对。入口仍按最新稳定版下载程序。

```bash
bash node install --addr 192.0.2.15:18080 --key-file /root/node.key --panel-sha256 "$PANEL_SHA256"
```

将示例地址替换为真实面板地址，`PANEL_SHA256` 填入已核实的 64 位十六进制指纹。脚本核对证书摘要、用途、有效期和主机名后，单独保存公有证书到 `/etc/ssl/gostc-node-panel.crt`，由 `/etc/gostc/node.env` 引用。请将该文件纳入备份。已安装的 Debian 节点换证时，通过可信通道取得新 PEM 公有证书，核对指纹后换掉上述文件，保留原密钥和队列，再运行 `sudo gostcctl restart node` 并检查在线状态。指纹不匹配时先核实原因，勿改用明文。

## 1　先选运行方式

固定入口会识别操作系统、CPU 架构和安装方式，再从 GitHub 选择最新稳定版。无需登录 GitHub，命令没有有效期。先升级面板，再升级节点，最后升级客户端。生产环境先约定维护窗口，核对待补报的流量，确认旧版本和异机备份能用。

| 目标 | 执行身份 | 会发生什么 |
| --- | --- | --- |
| Debian 13 节点 | root | 安装或更新系统服务 `gostc-node` |
| Debian 13 后台客户端 | root | 安装或更新系统服务 `gostc-client` |
| 面板曾经通过 SSH 或临时命令下发的 Linux 节点 | root | 识别原有 `gostc-node-编号.service`，单独更新程序 |
| Linux 或 macOS 独立客户端 | 普通用户 | 放在 `~/GOSTC-Client`，按需前台运行 |
| Windows 独立客户端 | 普通用户 | 使用 PowerShell 7.4 或更新版，默认放在 `$HOME\GOSTC-Client` |

支持 x86_64（amd64、x64）和 ARM64（aarch64）。Linux 服务新装要求 Debian 13 和 systemd。其他 Linux 上已由面板下发的标准节点可原地升级。独立版需要本机支持该平台二进制。没有 32 位包。已手动解压客户端的用户**先看第 5 节**。将平台混合包的 `run.sh`、第三方容器或自行编排的进程与独立客户端分开管理。

**先在面板建立记录。** 管理员在「节点管理」创建节点，核对地址、端口和协议，查看该节点的连接密钥。普通用户在「客户端」添加设备，打开「连接方式」复制设备专属密钥。不要分享密钥或让两个实例同时使用同一密钥。面板一般应提供可信 HTTPS 和 WebSocket 转发。登录到目标主机时，请确认您能访问的是面板的 IP 或域名及端口，节点业务端口和 SSH 端口另有用途。

## 2　Debian 13 节点或后台客户端

### 2.1 准备

进入目标主机的 root 终端，例如先执行 `sudo -i`。下列命令假设使用 Bash。精简系统缺少下载工具时先安装。

```bash
apt-get -o Acquire::Retries=3 update
apt-get -o Acquire::Retries=3 install -y bash curl ca-certificates
dpkg --print-architecture
```

已有面板主机请先完成安装向导。在机器上只增加节点或客户端时，无需重新创建管理员，无需配置 Cap。全新安装默认只启用选定的角色，不会启动面板。若机器上已有正在运行的角色，先核对 `gostcctl doctor` 和维护计划，详见第 3 节。

### 2.2 节点命令

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/node) && bash -c "${g:?}"
```

### 2.3 客户端命令

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client) && bash -c "${g:?}"
```

一台机器同时运行两个角色时，分两次执行。用 root 安装系统服务。若用普通用户执行客户端命令，会选择个人目录中的独立版本。不要将同一台设备的同一把密钥用于两种运行方式。

### 2.4 首次输入与启动

1. 出现地址提示时，填入 `panel.example.test:443`，换成真实面板主机和端口。也接受 `192.0.2.10:443` 或 `[2001:db8::1]:443` 这样的格式。地址不带 `https://`、路径、用户名或密码。跨机部署时 `127.0.0.1` 指向设备自身。
2. 确认地址无误，按提示粘贴本角色的密钥并回车。输入期间没有字符或星号回显。不要在命令末尾拼接密钥，也不要把密钥发给他人。新装默认启用 TLS。
3. 下载和校验完成后，脚本设置连接地址、保存密钥、启动所选服务并设置开机自启。看到启动成功后，还要在面板确认在线并做一次真实业务测试。
4. 在「节点安装」或客户端「连接方式」中可直接复制固定命令。面板生成的一次性命令走面板授权流程，不适用于长期保存。固定命令只从公开仓库下载程序，配对信息由你在本机提供。

### 2.5 无人值守的新装

把密钥通过可信方式送至新主机，存为 root 拥有的普通文件，权限 `0400` 或 `0600`，只含一行密钥。每个角色用不同文件。请勿使用链接、带空格或带回车符的密钥，也不要把密钥明文写入 shell 历史。以下路径和域名需先替换。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/node) && bash -c "${g:?}" -- install --addr panel.example.test:443 --key-file /root/node.key
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client) && bash -c "${g:?}" -- install --addr panel.example.test:443 --key-file /root/client.key
```

程序将密钥导入 `/etc/gostc/`。源文件保留在原处，请按自己的密钥保管流程处理。生产环境保持默认 TLS。只有确认使用隔离测试网络和明文面板时，才在新装命令的参数中加 `--no-tls`。不要用它处理证书错误。

## 3　已安装的 Debian 服务怎么升级

### 3.1 预检与升级

预检会下载目标架构的安装器、核对两份清单、SHA-256、架构、包版本和依赖。不会安装软件、创建业务快照或重启服务。预检通过后仍需检查磁盘、备份、连接和维护窗口。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/node) && bash -c "${g:?}" -- check
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client) && bash -c "${g:?}" -- check
```

旧主机第一次使用新版工具时，以 root 在**对应主机**执行目标角色的升级命令。若服务从未配置，`upgrade` 会拒绝新装。切勿附加新地址或新密钥。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/node) && bash -c "${g:?}" -- upgrade
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client) && bash -c "${g:?}" -- upgrade
```

通过本版入口装好或升级后，后续可直接使用本机命令。先确认该命令为 GOSTC 安装的版本。若同名文件属于别的工具，脚本会保留该文件，请继续用上面的固定入口。

```bash
sudo gostc-update node
sudo gostc-update client
```

### 3.2 同一主机上的影响

- 三个 Debian 服务共用 `gostc-6b`。只升级指定设备，其他主机需要分别执行。同一台机器上的面板、节点和客户端采用相同包版本，实际变更版本时，会暂停同机正在运行的这些服务。已有同版软件包时只添加新角色，重复升级跳过程序下载、停服和备份。
- 完整升级会在下载和校验后停服，按 `client → node → panel` 顺序停止，核验 `/var/backups/gostc/时间-随机值/` 的停服快照，再安装和检查配置、密钥，按反向顺序恢复原本运行中的服务。停用的角色保持停用，开机自启策略保留。
- `/etc/gostc/node.env`、`client.env`、`node.key`、`client.key` 保留原值。`/var/lib/gostc-node/traffic` 的待补报数据和 `/var/lib/gostc-client` 的本地状态也保留。不要为了重新安装删除这些目录。自定义队列、非标准链接或未完成的恢复可能需要按[面板维护指南](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md)另行备份和升级。
- 旧程序版本更高、软件包被锁定、安装中断标记仍在、配置不完整或密钥权限不符时，应先核实问题。更新脚本不会询问新密钥来覆盖已有密钥。重置、换机、迁移队列属于单独的运维操作。
- 新机器支持 `install`，只允许在尚未配置该角色时初始化。省略操作时根据现有角色决定新装或升级。若添加角色时同一主机的 Debian 包版本较旧，会先执行共享包升级。事先做好整个主机的停服计划。

## 4　面板下发的旧 Linux 节点

先执行 `systemctl list-unit-files 'gostc-node*'` 核对服务名。旧方式的典型目录是 `/opt/gostc-node-编号`，内含 `gostc` 和 `node.key`，服务位于 `/etc/systemd/system/`。单个受管节点可直接使用第 2.2 节命令。多个节点或同时存在 Debian 节点时，显式选择编号或 Debian 包。把 `NODE_CODE` 换成服务名中的真实编号，**不要填密钥**。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/node) && bash -c "${g:?}" -- upgrade --code NODE_CODE
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/node) && bash -c "${g:?}" -- upgrade --deb
```

只操作所选方式。编号节点下载对应架构的 `gostc-linux-架构.gz`，保留原有服务单元、部署标识、连接参数、密钥与队列。校验后将旧程序、单元、密钥和已配置的 `panel.crt` 备份到 `/var/backups/gostc/gostc-node-编号-随机值/`。该备份不包含队列，升级前另存原队列并确认没有待补报数据。程序相同时跳过替换。版本切换后若启动检查失败，尝试恢复旧程序和运行状态。自定义单元覆盖项、非标准目录或多个候选目标会要求人工确认，避免误操作。

部分旧版 systemd 服务未指定 HOME，可能循环报告「无法初始化本地流量队列」。对符合旧模板且缺少 HOME 和自定义队列设置的停用或相关循环重启实例，工具可以在原单元的 `.service.d/90-gostc-home.conf` 补充 `HOME=/root`。已有单元及密钥保持原样。若服务明确设置了队列位置，请保留原路径并自行检查权限和可用空间。编号节点后续仍使用在线节点命令。

## 5　普通用户独立客户端

### Linux 与 macOS

用普通用户在终端运行第 2.3 节的固定命令，程序安装到 `$HOME/GOSTC-Client`。第一次连接执行下列命令，按提示输入面板地址和密钥。连接期间保持终端打开，按 Ctrl+C 停止。

```bash
"$HOME/GOSTC-Client/connect.sh"
```

已有默认目录时，退出旧进程，再执行第 2.3 节命令，或明确只升级。早期手动解压过独立客户端时，用第二行指定完整的旧目录。选用所需的一行，不要把路径指向 `agent` 或 `settings` 子目录。

```bash
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client) && bash -c "${g:?}" -- upgrade
g=$(curl -qfsSm30 --retry 3 --retry-all-errors https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client) && bash -c "${g:?}" -- upgrade --dir "$HOME/原客户端目录"
```

目录需要包含原包的 `connect.sh`、`agent/gostc`、校验清单和说明文件。在 macOS 手动解压的目录还应包含 `connect.command`。目录须由当前用户拥有且其他用户不能写。旧目录需要完整保留，指定后仍从该目录运行 `connect.sh`。旧版本若只有一个独立二进制文件，先手工备份配置并按原部署方式升级。

### Windows

在 **PowerShell 7.4 或更新版** 中执行，使用普通用户和个人目录。x64 和 ARM64 根据操作系统原生架构选择。首次安装或更新默认目录时，先关闭旧客户端和图形界面，再执行以下整行命令。

```powershell
& ([scriptblock]::Create((Invoke-RestMethod https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client.ps1 -MaximumRetryCount 3 -RetryIntervalSec 2 -ConnectionTimeoutSeconds 30)))
```

启动客户端。屏幕提示输入密钥时再粘贴，保留终端窗口。若组织禁用脚本运行，请采用经管理员审核的安装方法。

```powershell
& "$HOME\GOSTC-Client\connect.ps1"
```

以下三行分别用于只预检、只升级、在旧解压目录中升级。使用最后一行时先改成原来的路径。

```powershell
& ([scriptblock]::Create((Invoke-RestMethod https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client.ps1 -MaximumRetryCount 3 -RetryIntervalSec 2 -ConnectionTimeoutSeconds 30))) -Mode check
& ([scriptblock]::Create((Invoke-RestMethod https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client.ps1 -MaximumRetryCount 3 -RetryIntervalSec 2 -ConnectionTimeoutSeconds 30))) -Mode upgrade
& ([scriptblock]::Create((Invoke-RestMethod https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main/client.ps1 -MaximumRetryCount 3 -RetryIntervalSec 2 -ConnectionTimeoutSeconds 30))) -Mode upgrade -Directory "$HOME\原客户端目录"
```

### 独立版升级后

独立版替换清单内的程序和随包文件。保留 `settings/panel.txt`、`settings/client.key` 及 `agent` 下的自建配置和证书，旧程序保存在原目录的 `.backup.*` 子目录。请另外备份用户配置，不要把整个旧目录交给他人。Windows GUI 的个人数据不会转换为命令行配置。退出旧进程并重新启动后，到面板核对原设备仍在线。旧手动解压目录可能没有历史版本记录，请先自行确认其版本不高于官方稳定版。

## 6　下载失败、完整性和信任

- 入口通过 GitHub HTTPS 下载。Linux 和 macOS 的首条命令使用 curl，超时 30 秒并最多重试 3 次。Windows 入口使用 PowerShell 的请求重试参数。只执行受信任的官方地址，切勿执行他人转发的改写命令。
- 工具查询 [GitHub Latest](https://github.com/jia42520/GOSTC-Releases/releases/latest)，只接受本仓库规定的稳定标签，固定该标签后再取清单和附件。每一步下载最多 4 次，失败后依次等待 1、2、4 秒。失败或中断的旧内容不会拼到安装包里。
- 先对比标签中的 `SHA256SUMS.txt` 与发行版同名附件，再检查目标文件 SHA-256。Debian 还检查安装器版本、架构和内嵌软件包，独立客户端核对压缩包内白名单及内部校验清单，Windows 另核对 PE 架构。校验不通过时停止，不执行下载的程序。
- SHA-256 能查出损坏和混版。入口和摘要由同一发布账号提供，无法独立证明账号没有被接管。高安全要求下，先审查脚本和指定提交，通过独立可信渠道核对摘要，再运行已审核的本地副本。下载失败时不要关闭证书校验。

需要先审查 Linux 脚本时，可使用下列命令。将 `node` 换成 `client` 即可检查客户端。预检后仍需要单独决定是否正式安装。

```bash
work=$(mktemp -d) && cd "$work" || exit 1
base=https://raw.githubusercontent.com/jia42520/GOSTC-Releases/main
curl -qfsS --retry 3 --retry-all-errors "$base/node" -o node
curl -qfsS --retry 3 --retry-all-errors "$base/node.sha256" -o node.sha256
sha256sum -c node.sha256 && bash -n node
# 阅读文件并核对可信摘要后再预检
bash node check
```

## 7　升级验收与排错

### Debian 快速验收

```bash
sudo gostcctl version
sudo gostcctl doctor
sudo gostcctl check node
sudo gostcctl status node
sudo gostcctl check client
sudo gostcctl status client
```

仅检查这台主机实际部署的角色。面板下发的节点改用 `systemctl status gostc-node-编号`。对日志、截图和配置先脱敏再交给支持人员。

1. **查身份**。节点和客户端都应显示原设备编号与在线状态，不能多出一台同名设备。检查原套餐、绑定规则和端口。
2. **查链路**。在目标设备直连业务服务，再从外部发一条可核对内容的请求。确认规则生效、无持续重连，节点流量有补报且没有重复记录。
3. **查状态**。升级前关闭的服务保持关闭。需要开机自启时，确认 `systemctl is-enabled gostc-node` 或 `gostc-client` 的结果。暂不删除旧包、配置、队列和升级快照。

| 现象 | 处理顺序 |
| --- | --- |
| 无法下载或清单不一致 | 检查 DNS、系统时间、CA 和对 GitHub、raw.githubusercontent.com、发行附件域名的访问。等待发布同步后重新运行预检。 |
| 原地址存在但密钥丢失 | 暂停操作，核对设备编号，从可信备份恢复匹配密钥。不要让同一密钥在两台设备同时运行。 |
| 第一次启动未通过 | 检查面板域名、证书链、WebSocket、业务端口和密钥归属。初始化后的配置保留。修好后用 `sudo gostcctl enable node` 或 `sudo gostcctl enable client` 启用，不要重复生成密钥。 |
| 部署任务忙或残留锁 | 先确认另一进程已退出。独立版检查同级 `.install-lock` 和原目录的备份，确认文件状态后再清理该锁。 |
| 看见 `upgrade.pending` | 记录快照路径，检查 `dpkg --audit`、`sudo gostcctl doctor` 和原服务状态。按面板升级文档完成核验后再处理标记。不要直接删标记或用旧程序打开新库。 |
| 客户端未连上 | 优先用原用户和原目录运行启动脚本，检查 `settings`、面板公网可达性、时间与 TLS。不要公开密钥或将证书验证关闭。 |

**恢复原则**　先停止受影响的实例并备份失败现场。独立版在确认版本兼容后可恢复备份的程序文件，保留原 `settings`。编号节点核对备份清单后单独恢复程序和单元。Debian 共用包涉及面板和数据库时，在隔离机验证旧软件及其配套快照，核对升级后的新增数据和补报，再安排切换。

## 8　升级后逐项核对配置与流量

升级到修订版 16 时，先备份并更新面板，再依次升级节点、客户端和 P2P 访问端。Debian 服务用 `gostcctl version` 核对 `2.0.11+6b.20261231-16`，独立程序用 `gostc -version` 核对 `v2.0.11-6b.20261231-16`。设备上报的协议版本保持兼容，核对安装结果请以程序输出为准。

升级前后都要保留流量队列目录及其隐藏文件。原连接在重启时断开，重新建立隧道后才会协商计量方式。确认原设备编号和地址不变，核验 TCP 与 UDP 往返，等待补报完成后复核账单。中途断电后，出口已接收的在途字节可能高于对端已完成请求的字节数。

### 修订版 10 升至 11 的历史示例

适用于 Debian 13 的 `gostc-6b` 标准服务。验证版本从 `2.0.11+6b.20261227-10` 升至 `2.0.11+6b.20261227-11`。固定入口始终跟随 GitHub 当前稳定版，日后执行前请看预检显示的实际标签。编号节点用第 4 节，独立客户端用第 5 节。

### 8.1 先更新哪台机器

1. **记录基线。** 在面板记下用户、套餐、流量包总量与已用量、统计周期、节点编号、客户端编号、隧道和端口。停止新业务，等在线节点报完流量。进入「备份与恢复」运行「核对流量」。若已有差异，先保存结果、数据库和节点队列，查清原因再升级。在跨日、套餐重置或流量包到期前后，分别记录时间和有效额度。
2. **备好恢复材料。** 做加密异机备份和恢复演练。保留旧版 DEB、主机快照、外置证书、反向代理、系统覆盖配置及各节点计量目录。在线升级还会创建本机快照，未加密且含密钥。先留出空间，避免备份分区写满。
3. **在各目标主机执行固定入口。** 先面板，再节点，最后客户端。面板用[安装与升级说明第 4 节](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md)的 `go` 命令，节点和客户端用第 3.1 节。分别先用 `-- check` 再用 `-- upgrade`，升级不要传入新地址或密钥。同机角色共享一个包，一次升级即可，运行中的连接会短暂中断。
4. **刷新已有工具。** 修订版 10 保存的本机命令仍能获取稳定版。首次使用本次增加的停服核验，请直接运行上面的完整在线升级命令。若已是最新版本，在线入口只尝试刷新本机工具，跳过安装、停服与数据比对。受保护的同名文件会保留。后续使用 `sudo gostc-update`、`sudo gostc-update node` 或 `sudo gostc-update client`。

### 8.2 识别升级停在哪一步

| 时点 | 成功信号 | 异常时怎么做 |
| --- | --- | --- |
| 下载与预检 | 目标标签、架构和 SHA-256 已核对 | 网络失败可重跑预检。摘要不同先核实两份清单、缓存和代理，不要跳过校验 |
| 停服备份 | 打印快照目录并提示「已校验停服快照」 | 留意原服务是否已恢复，检查空间、磁盘和权限。未完成的快照不能直接用于恢复 |
| 安装后、服务启动前 | 提示「已核对配置、密钥和停服数据，准备恢复原服务」 | 此时若报差异，保留停服状态，检查 `/var/backups/gostc/upgrade.pending` 指向的快照。归档内容比对失败时还会保留 `state.diff`，仅在受信终端查看 |
| 恢复服务 | 版本正确、原活动服务就绪、原停用服务保持停止 | 暂停业务，运行 `sudo dpkg --audit` 和 `sudo gostcctl doctor`，按[中断与恢复步骤](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md)在隔离机验证。不要直接删除标记、清空队列或覆盖现有库 |

新增核验会比对三份角色 `.env`、已有的节点与客户端密钥和可选外部 Cap 密钥，并检查密钥文件清单、所有者、组、权限和链接数。由 root 拥有、仅有一个硬链接的 `0400` 环境文件会恢复只读。已有的 `/var/lib/gostc-panel`、`/var/lib/gostc-node` 和 `/var/lib/gostc-client` 目录同时按停服快照核对文件清单和归档内容，覆盖默认数据库、面板配置、节点队列及客户端数据。数据越多，停服比对可能越久。

### 8.3 重新开放业务前

- **版本和权限。** 运行第 7 节的状态命令。检查机器对应的角色，按需用 `sudo stat -c '%n %a %U:%G' /etc/gostc/node.env /etc/gostc/node.key` 查看属性。客户端把路径中的 `node` 改成 `client`。不要在共享终端打印密钥、数据库或配置全文。
- **身份和连接。** 原账号可登录，设备编号不变，地址、TLS、端口和规则与基线一致。发送一次可核对内容的双向请求，记录前后读数。HTTP 头等协议开销会计入转发，文件大小和计量值可能不同。
- **队列和账务。** 等原节点的待报记录补齐后，再次运行「核对流量」。检查用户、节点、客户端及隧道的统计与流量包扣减。它们是同一批流量的不同视角，不应相加。服务启动后，数据库与队列会自然变化。此时看账本、事件及业务结果，文件摘要只适合在同一停写点比较。
- **记录异常。** 暂停新增写入并保存时间、版本、角色、脱敏结果和对应快照。若有未结算事件，应保留原设备和队列。不要复制旧队列到生产机重放，也不要以手工改余额来抵消差异。

### 8.4 如何读懂验证结果

在隔离的 Debian 13.8 amd64 和 arm64 虚拟机中，用同一条真实隧道完成双向传输。升级前后的入站均为 1,048,774 字节，出站均为 1,048,725 字节。随后再次传输，累计值分别增至 2,097,548 和 2,097,450 字节。原身份、密钥、定制参数和服务启用状态保持一致。

另用 8 路 TCP 和 8 路 UDP 同时收发。每轮各方向传输 1,114,112 字节，升级后累计值保持不变。第二轮结束时各方向均为 2,228,224 字节。测试账号未超过套餐额度，面板和数据库均显示 0 次流量包扣减。

另在 arm64 隔离机设置 1 GiB 套餐额度和 1 GiB 流量包，以原始 TCP 载荷验证断线与重复上报。1 GiB 等于 1,024 MiB。以下是该测试的示例读数，实际账户按自己的计费方式和周期核对。

| 测试时点 | 累计上行与下行 | 流量包已用 | 流量包剩余 |
| --- | --- | --- | --- |
| 修订版 10 首次结算 | 4 MiB + 1,024 MiB | 4 MiB | 1,020 MiB |
| 断线期间新增 3 MiB，升级后原节点补报完成 | 5 MiB + 1,026 MiB | 7 MiB | 1,017 MiB |
| 仅在测试机重复提交同一批记录 | 5 MiB + 1,026 MiB | 7 MiB | 1,017 MiB |
| 修订版 11 再传 6 MiB，并重复执行同版本升级 | 7 MiB + 1,030 MiB | 13 MiB | 1,011 MiB |

断线时，一部分流量可能已经到达面板。此次验证按事件标识去重，检查已入账字节加上队列中尚未入账的字节等于实际载荷。升级前后在停服点检查了数据库和待报文件的 SHA-256。另一次测试故意改动队列目录内的文件，工具阻止了服务启动，并保留快照和未完成标记。

此验证覆盖已写盘的数据与待补报记录。突然断电仍可能丢失尚未落盘且尚未上报的末尾载荷。有关 TCP、STCP 计量及 UDP 同步设置，请参阅[安装与升级说明第 4 节](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md)。
