# GOSTC 节点与客户端安装、升级和验收

[下载中心](https://github.com/jia42520/GOSTC-Releases) · [最新稳定版](https://github.com/jia42520/GOSTC-Releases/releases/latest) · [面板部署与升级](https://github.com/jia42520/GOSTC-Releases/blob/main/INSTALL.md)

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

**先在面板建立记录。** 管理员在「节点管理」创建节点，核对地址、端口和协议，查看该节点的连接密钥。普通用户在「客户端」添加设备，打开「连接方式」复制设备专属密钥。不要分享密钥或让两个实例同时使用同一密钥。面板一般应提供可信 HTTPS 和 WebSocket 转发。登录到目标主机时，请确认您能访问的是面板的域名和端口，节点业务端口和 SSH 端口另有用途。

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
4. 在「节点安装」或客户端「连接方式」中可直接复制固定命令。旧面板上的一次性命令仍走面板授权流程，不适用于长期保存。固定命令只从公开仓库下载程序，配对信息由你在本机提供。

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

只操作所选方式。编号节点下载对应架构的 `gostc-linux-架构.gz`，保留原有服务单元、部署标识、连接参数、密钥与队列。校验后将旧程序、单元和密钥备份到 `/var/backups/gostc/gostc-node-编号-随机值/`。该备份不包含队列，升级前另存原队列并确认没有待补报数据。程序相同时跳过替换。版本切换后若启动检查失败，尝试恢复旧程序和运行状态。自定义单元覆盖项、非标准目录或多个候选目标会要求人工确认，避免误操作。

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
