#!/bin/bash
# GOSTC - https://github.com/jia42520/GOSTC-Releases
(
set +x
set -euo pipefail
umask 077
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset CDPATH BASH_ENV ENV
work=$(mktemp -d /var/tmp/gostc-bootstrap.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
trap 'exit 1' HUP INT TERM
cd "$work"
cat >deploy.sh <<'GOSTC_PAYLOAD'
#!/bin/bash
# GOSTC Debian 13 online installer and updater. Only official, tag-pinned assets.
set +x
set -euo pipefail
umask 077
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
unset CDPATH TAR_OPTIONS GZIP BASH_ENV ENV GOSTC_LOCAL_KEY
agent=''
adding=no
same=no
repo=jia42520/GOSTC-Releases
releases=https://github.com/$repo/releases
pending=/etc/gostc/wizard.pending
backups=/var/backups/gostc
command_path=/usr/local/sbin/gostc-update
roles=(panel node client)
active=''
phase=idle
snapshot=''
tmp=''
stored=''
port=''
access=''
panel_data=/var/lib/gostc-panel/data
panel_identity=$panel_data/panel-https.json
node_cert=/etc/ssl/gostc-node-panel.crt
previous_identity=$panel_identity.before-access
panel_before=''
identity_change=none
old=''
tag=''
fail() { printf 'GOSTC · %s\n' "$*" >&2; exit 1; }
note() { printf 'GOSTC · %s\n' "$*" >&2; }
exists() { [[ -e "$1" || -L "$1" ]]; }
running() { [[ " $active " == *" $1 "* ]]; }

usage() {
    cat <<'HELP'
GOSTC 6B / Debian 13 / amd64、arm64
  bash go [install] [--port 8080] [--access auto|local|IP]   新装或续装
  新装自动识别公网 IP，使用 Let's Encrypt 签发和续签证书。请预留公网 TCP 80 或 443。
  仅在本机或 SSH 转发时请选择 --access local。
  未初始化的 R13 或 R14 面板可显式指定 --access auto，保留原端口继续安装。
  bash go check                     校验最新稳定版和系统依赖
  bash go upgrade                   升级 gostc-6b 并为已有公网入口检查和续签证书
  bash go upgrade --access auto     升级已初始化面板，沿用原端口开启公网 HTTPS
  bash go node|client [install|upgrade|check] [选项]
  sudo gostc-update [node|client]     只升级，预检用 --check
  sudo gostcctl renew               检查公网证书并按需续签
  --addr 主机:端口 --key-file /root/private.key  服务新装，默认 TLS
  --panel-sha256 证书指纹             新装节点时指定自签名面板的 64 位 SHA-256 指纹
  --no-tls                           明文，仅用于隔离测试
  --code 节点编号 | --deb             选择面板下发的 Linux 节点或 Debian 服务
  --dir /完整路径                     普通用户独立客户端，默认 ~/GOSTC-Client
  省略操作自动识别新装或升级。密钥请按提示输入，请勿放进命令。
升级前请安排维护窗口、停止业务写入、等候流量补报并确认异机备份。
HELP
}

# A failed transfer must never append to the next attempt. Capture only the
# first Location on /latest, then pin every request to the validated tag.
fetch() {
    local url=$1 out=$2 limit=$3 seconds=$4 attempt result code
    local -a opts=(-qfsS --proto '=https' --proto-redir '=https' --connect-timeout 15
                   --speed-limit 512 --speed-time 60 --max-time "$seconds"
                   --max-filesize "$limit" --max-redirs 5)
    # A cached 302 can point to yesterday's release even after Latest changes.
    # Only the lookup varies. The checksum and binary URLs stay tag-pinned.
    if [[ "$out" == latest ]]; then
        opts+=(-H 'Cache-Control: no-cache')
        url+="?gostc=$(date +%s)-$RANDOM"
    else
        opts+=(-L)
    fi
    for attempt in 1 2 3 4; do
        rm -f -- "$out.part"
        # Keep the tag-side checksum independent of the Release attachment.
        # The contents API returns the same file at the already selected tag.
        if [[ "$out" == pins && "$attempt" == 3 ]]; then
            url="https://api.github.com/repos/$repo/contents/SHA256SUMS.txt?ref=$tag"
            opts+=(-H 'Accept: application/vnd.github.raw+json')
            note "正在通过 GitHub API 读取 $tag 的校验清单"
        fi
        if result=$(curl "${opts[@]}" -o "$out.part" -w '%{http_code} %{redirect_url}' "$url"); then
            code=${result%% *}
            if [[ "$out" == latest && "$code" == 302 ]]; then
                [[ "$result" == "302 $releases/tag/"* ]] || fail '最新版本跳转的仓库不匹配'
                tag=${result#"302 $releases/tag/"}
                return
            elif [[ "$out" != latest && "$code" == 200 && -s "$out.part" ]]; then
                mv -- "$out.part" "$out"
                return
            fi
        fi
        if (( attempt < 4 )); then
            note "$out 下载失败，$((1 << (attempt - 1))) 秒后重试 ($attempt/3)"
            sleep "$((1 << (attempt - 1)))"
        fi
    done
    fail "$out 下载失败，已尝试 4 次。请检查网络、GitHub 访问和 CA 证书。"
}

version_from_tag() {
    [[ "$tag" =~ ^v([0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5})-6b\.([0-9]{8})-([1-9][0-9]{0,8})$ ]] ||
        fail '发行标签不符合 GOSTC 6B 稳定版格式，未安装'
    target="${BASH_REMATCH[1]}+6b.${BASH_REMATCH[2]}-${BASH_REMATCH[3]}"
}

get_asset() {
    local base="$releases/download/$tag"
    note "正在核对 $tag 的两份清单，目标架构 $arch"
    fetch "https://raw.githubusercontent.com/$repo/$tag/SHA256SUMS.txt" pins 1048576 60
    fetch "$base/SHA256SUMS.txt" SHA256SUMS.txt 1048576 60
    cmp -s pins SHA256SUMS.txt || fail '标签与发行附件的校验清单不一致，请稍后重试'
    # Never pass an untrusted list of paths directly to sha256sum -c.
    expected=$(awk -v name="$app" '
        NF != 2 || length($1) != 64 || $1 !~ /^[0-9a-f]+$/ ||
            $2 !~ /^[a-zA-Z0-9][a-zA-Z0-9._-]*$/ || seen[$2]++ {bad=1}
        $2 == name {sum=$1}
        END {if (bad || !sum) exit 1; print sum}
    ' pins) || fail '校验清单格式错误、存在重复项或缺少当前架构'
    note "下载 $app"
    fetch "$base/$app" "$app" 268435456 900
    printf '%s  %s\n' "$expected" "$app" | check_hash ||
        fail '安装器或发行包 SHA-256 校验失败，未执行'
    note "$app SHA-256 已验证 $expected"
}

check_hash() {
    if command -v sha256sum >/dev/null; then
        sha256sum --check --status -
    else
        shasum -a 256 -c -s -
    fi
}

get_installer() {
    get_asset
    chmod 700 "$app"
    [[ "$(./"$app" version)" == "GOSTC 6B / $target / $arch" ]] ||
        fail '安装器报告的版本或架构与发行标签不符'
    if [[ "$mode" == install ]]; then
        local pkg
        local -a missing=()
        for pkg in systemd ca-certificates util-linux procps; do
            if [[ "$(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null || :)" != installed ]]; then
                missing+=("$pkg")
            fi
        done
        if (( ${#missing[@]} )); then
            apt-get -o Acquire::Retries=3 update
            DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=3 install -y \
                --no-remove --no-install-recommends "${missing[@]}"
        fi
    fi
    "./$app" check
}

package_state() {
    local info
    if info=$(dpkg-query -W -f='${db:Status-Status} ${Version} ${Architecture} ${db:Status-Want} ${db:Status-Eflag}' gostc-6b 2>/dev/null); then
        printf '%s\n' "$info"
    elif [[ $? != 1 ]]; then
        fail '无法读取 dpkg 软件包状态'
    fi
}

latest_release() {
    fetch "$releases/latest" latest 1048576 45
    version_from_tag
    note "GitHub 最新稳定版 $tag"
}

choose_release() {
    local state version addr dir
    state=$(package_state)
    if [[ -n "$state" ]]; then
        [[ "$state" =~ ^installed\ ([0-9][0-9a-zA-Z.+~-]*)\ (amd64|arm64)\ install\ ok$ &&
           "${BASH_REMATCH[2]}" == "$arch" ]] || fail '包被锁定、架构不符或 dpkg 状态异常。请检查 dpkg --audit 与 apt-mark showhold'
        old=${BASH_REMATCH[1]}
        note "已安装 $old / $arch"
    fi
    if [[ "$mode" != check ]]; then
        if exists "$backups/upgrade.pending"; then
            fail "上次升级尚未确认完成，请检查 $backups/upgrade.pending 和 gostcctl doctor"
        fi
        if [[ -n "$agent" ]]; then
            if exists "$pending"; then fail '请先完成面板向导，未修改任何角色'; fi
            prepare_service
        fi
        if exists "$pending"; then
            [[ "$mode" == install && -f "$pending" && ! -L "$pending" && ! -L /etc/gostc ]] ||
                fail '浏览器安装未完成。请使用新装命令继续向导'
            version=$(sed -n '1p' "$pending")
            addr=$(sed -n '2p' "$pending")
            [[ "$addr" =~ ^127\.0\.0\.1:([1-9][0-9]{3,4})$ ]] || fail '未完成标记的端口无效'
            [[ -z "$port" || "$addr" == "127.0.0.1:$port" ]] || fail '续装必须使用原端口'
            port=${addr##*:}
            (( port >= 1024 && port <= 65535 )) || fail '续装端口无效'
            tag=v${version/+/-}
            version_from_tag
            if [[ "$version" == 2.0.11+6b.20261231-14 && -z "$access" && -z "$(sed -n '3p' "$pending")" ]] && ! exists "$panel_data"; then
                access=auto
            fi
            if [[ ( "$version" == 2.0.11+6b.20261231-13 || "$version" == 2.0.11+6b.20261231-14 ) && -n "$access" && "$access" != local ]]; then
                [[ -n "$old" && ! -e /var/lib/gostc-panel/data && ! -L /var/lib/gostc-panel/data ]] ||
                    fail '原向导已有数据或未装好，请先用原版续装'
                latest_release
                if [[ "$old" != "$version" && "$old" != "$target" ]] ||
                    ! dpkg --compare-versions "$target" gt "$version"; then
                    fail '无法确认旧版未完成安装与稳定版的版本关系'
                fi
                note "仅在安装器确认没有数据与其他角色后，才从旧版续装 $tag，端口 $port"
                return
            fi
            [[ "$version" == "$target" && ( -z "$old" || "$old" == "$version" ) ]] ||
                fail '续装版本与安装记录不一致'
            if dpkg --compare-versions "$version" le 2.0.11+6b.20261231-13; then
                [[ -z "$access" || "$access" == local ]] || fail '此历史版本仅支持 SSH 续装'
                access=''
            fi
            note "继续原版本 $tag 的向导，端口 $port"
            return
        elif [[ "$mode" == install ]]; then
            [[ -z "$old" ]] || fail '已安装，请用 upgrade 升级。原配置未改动'
            for dir in /etc/gostc /usr/lib/gostc /var/lib/gostc-{panel,node,client}; do
                if exists "$dir"; then fail "检测到 $dir，请先检查原有安装"; fi
            done
        else
            [[ -n "$old" ]] || fail '未找到已安装的 gostc-6b，不能升级。全新部署请使用 install'
            if [[ "$access" == auto ]]; then check_access_host; fi
        fi
    fi
    latest_release
    if [[ -n "$old" && "$mode" == check ]]; then
        if dpkg --compare-versions "$old" gt "$target"; then
            note '本机版本高于稳定版，升级命令会拒绝降级'
        elif dpkg --compare-versions "$old" lt "$target"; then
            note "可升级 $old → $target"
        else
            note '本机已是最新稳定版，继续校验发行文件'
        fi
    fi
    if [[ -n "$old" && "$mode" == upgrade ]]; then
        if dpkg --compare-versions "$old" gt "$target"; then fail '本机版本更高，拒绝降级'; fi
        if dpkg --compare-versions "$old" eq "$target"; then
            if [[ "$access" == auto ]]; then
                same=yes
                note '软件包已是最新，继续检查公网 HTTPS 入口'
                return
            elif [[ "$adding" == yes ]]; then
                same=yes
                note "软件包已是最新，仅配置 $agent，不重启其他服务"
                return
            fi
            note '已是最新稳定版，无需下载程序、备份或重启服务'
            save_command
            renew_existing_panel
            exit 0
        fi
        dpkg --compare-versions "$old" lt "$target" || fail '版本比较失败'
    fi
}

# Preserve unrelated administrator commands. Install via rename in the same
# directory, using the verified script file, never bytes from the working dir.
save_command() {
    local dest=${command_path%/*}
    if [[ -L "$dest" ]]; then
        note "已跳过符号链接目录 $dest，后续请使用在线 upgrade 命令"
        return
    fi
    if exists "$command_path"; then
        if [[ -L "$command_path" || ! -f "$command_path" ]] ||
           ! grep -qxF '# GOSTC Debian 13 online installer and updater. Only official, tag-pinned assets.' "$command_path"; then
            note "已保留同名文件 $command_path，后续请使用在线 upgrade 命令"
            return
        fi
        if cmp -s "$self" "$command_path" && [[ -x "$command_path" ]]; then
            note '后续可继续使用 sudo gostc-update'
            return
        fi
    fi
    if [[ ! -d "$dest" ]]; then install -d -m 755 "$dest"; fi
    stored=$(mktemp "$dest/.gostc-update.XXXXXXXX")
    install -m 0755 "$self" "$stored"
    mv -fT -- "$stored" "$command_path"
    stored=''
    note '已安装本机升级命令 sudo gostc-update'
}

# Parse the small set of supported settings as data. Never source a service
# EnvironmentFile as root. Unusual layouts need their own backup procedure.
setting() {
    sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" "$2"
}

check_access_host() {
    local addr port_number
    [[ -d "$panel_data" && ! -L /var/lib/gostc-panel && ! -L "$panel_data" &&
       -s "$panel_data/config.yaml" && ! -L "$panel_data/config.yaml" ]] ||
        fail '需要已初始化的面板。节点、客户端和未完成的安装不能使用公网升级命令'
    if exists "$panel_data/RECOVERY_PAUSED"; then fail '恢复副本不启用公网入口'; fi
    if exists "$previous_identity"; then fail '存在未完成的入口切换，请先核实 panel-https.json.before-access'; fi
    if exists "$panel_identity"; then
        [[ -f "$panel_identity" && ! -L "$panel_identity" ]] || fail '面板 HTTPS 文件异常'
    fi
    [[ -f /etc/gostc/panel.env && ! -L /etc/gostc && ! -L /etc/gostc/panel.env ]] ||
        fail '请检查面板环境配置'
    # gostcctl reads the exact assignment, without whitespace around '='.
    addr=$(setting GOSTC_ADMIN_ADDR /etc/gostc/panel.env)
    grep -qxF "GOSTC_ADMIN_ADDR=$addr" /etc/gostc/panel.env ||
        fail '请在 panel.env 保留一行 GOSTC_ADMIN_ADDR=127.0.0.1:端口'
    [[ "$addr" =~ ^127\.0\.0\.1:([1-9][0-9]{3,4})$ ]] ||
        fail '公网 HTTPS 需要原 HTTP 监听为 127.0.0.1:端口，未改动自定义监听'
    port_number=${BASH_REMATCH[1]}
    (( port_number >= 1024 && port_number <= 65535 )) || fail '面板原端口超出范围'
    panel_addr=$addr
    panel_before=$(systemctl show --value -p ActiveState gostc-panel.service)
    [[ "$panel_before" == active || "$panel_before" == inactive ]] ||
        fail "面板状态为 $panel_before，请先检查服务"
    /usr/bin/gostcctl check panel >/dev/null
}

# Upgrading preserves the operator's choice of public, LAN or loopback access.
# Only the new control tool knows whether a saved identity is publicly routable.
renew_existing_panel() {
    if [[ -z "$agent" && -s "$panel_identity" && ! -L "$panel_identity" ]]; then
        note '正在检查已有公网 IP 证书，正常续签无需重启面板'
        /usr/bin/gostcctl renew || fail '证书检查未完成，软件包已保留。请检查公网 TCP 80 或 443，运行 sudo gostcctl renew 重试'
    fi
}

# The CLI verifies the entire chain against system roots, the IP SAN, and the
# leaf actually served at /login. R14 self-signed identities cannot pass.
public_address() {
    local details
    [[ -s "$panel_identity" && ! -L "$panel_identity" ]] || return 1
    details=$(/usr/bin/gostcctl address --trusted 2>/dev/null) || return 1
    [[ "$details" =~ https://([0-9.]+|\[[0-9a-f:]+\]):([0-9]+)/login ]] || return 1
    [[ "${BASH_REMATCH[2]}" == "${panel_addr##*:}" ]] || return 1
    systemctl is-active --quiet gostc-panel-cert.timer || return 1
    printf '%s\n' "$details"
}

# This phase starts only after the normal package and snapshot checks have
# succeeded. The installed tool writes a new identity by atomic rename.
enable_public_panel() {
    [[ "$(package_state)" == "installed $target $arch install ok" ]] || fail '软件包状态发生变化，未切换面板入口'
    flock -n /run/gostc-install.lock true || fail '已有离线安装任务正在执行'
    check_access_host
    if exists "$panel_identity"; then
        /usr/bin/gostcctl renew >/dev/null || fail '证书申请或检查失败，保留原入口。请检查公网 TCP 80 或 443 后重试'
    fi
    phase=access
    if [[ "$panel_before" == inactive ]] && exists "$panel_identity"; then
        /usr/bin/gostcctl start panel
    fi
    if public_address; then
        phase=complete
        note '已核对受信任的公网 HTTPS 证书、原端口和自动续签定时器'
        return
    fi
    # Finish the potentially slow network validation before interrupting a
    # working panel. The stopped phase reuses the verified certificate.
    /usr/bin/gostcctl prepare auto || fail '未取得公网 IP 证书，原入口未切换。请检查 TCP 80 或 443 的入站和端口占用'
    note '正在切换面板访问方式，HTTP 仍只监听本机'
    if [[ "$panel_before" == active ]] || exists "$panel_identity"; then
        /usr/bin/gostcctl stop panel
    fi
    if exists "$panel_identity"; then
        runuser -u gostc-panel -- ln -T -- "$panel_identity" "$previous_identity"
        identity_change=replace
    else
        identity_change=create
    fi
    /usr/bin/gostcctl access auto >/dev/null
    /usr/bin/gostcctl start panel
    public_address || fail 'HTTPS 登录页或证书未通过检查'
    phase=complete
    if [[ "$identity_change" == replace ]]; then
        runuser -u gostc-panel -- rm -- "$previous_identity"
    fi
    note "已核对公网 IP 证书和自动续签定时器。面板 TCP ${panel_addr##*:} 仅向可信来源开放。续签需要公网 TCP 80 或 443"
}

restore_panel_access() {
    note '公网入口切换未完成，正在恢复原访问配置和面板运行状态'
    if [[ "$identity_change" != none ]]; then
        systemctl stop gostc-panel.service || return 1
        if [[ "$identity_change" == create ]]; then
            if exists "$panel_identity"; then /usr/bin/gostcctl access local >/dev/null || return 1; fi
        elif [[ "$panel_identity" -ef "$previous_identity" ]]; then
            runuser -u gostc-panel -- rm -- "$previous_identity" || return 1
        else
            runuser -u gostc-panel -- mv -fT -- "$previous_identity" "$panel_identity" || return 1
        fi
    fi
    if [[ "$panel_before" == active ]]; then
        systemctl start gostc-panel.service && systemctl is-active --quiet gostc-panel.service
    else
        systemctl stop gostc-panel.service
    fi
}

panel_probe() {
    local response
    response=$(curl -qfsS --noproxy '*' --connect-timeout 2 --max-time 3 --max-filesize 1048576 \
        -o login.html -w '%{http_code}' "http://$panel_addr/login" 2>/dev/null) &&
        [[ "$response" == 200 ]] && grep -qi '</html>' login.html &&
        [[ -s /var/lib/gostc-panel/data/data.db ]]
}

inspect_host() {
    local dir role state addr queue bad size free partition
    flock -n /run/gostc-install.lock true || fail '已有离线安装任务正在执行'
    for partition in /usr /var/tmp; do
        free=$(df -Pk "$partition" | awk 'END {print $4}')
        (( free > 262144 )) || fail "$partition 可用空间不足，请至少保留 256 MiB"
    done
    [[ -d /etc/gostc && ! -L /etc/gostc && -x /usr/bin/gostcctl ]] || fail '请检查已安装的配置和管理命令'
    if exists /var/lib/gostc-panel/data/RECOVERY_PAUSED; then fail '恢复副本尚未解除暂停，请先核账'; fi
    paths=(etc/gostc usr/bin/gostcctl usr/lib/gostc usr/share/gostc)
    if exists "$node_cert"; then
        [[ -f "$node_cert" && ! -L "$node_cert" ]] || fail '节点面板证书文件异常'
        paths+=("${node_cert#/}")
    fi
    for role in "${roles[@]}"; do
        dir="/var/lib/gostc-$role"
        if exists "$dir"; then
            [[ -d "$dir" && ! -L "$dir" ]] || fail "$dir 布局异常，请按手册备份升级"
            paths+=("${dir#/}")
        fi
        paths+=("usr/lib/systemd/system/gostc-$role.service")
        [[ -f "/etc/gostc/$role.env" && ! -L "/etc/gostc/$role.env" ]] || fail "$role 配置文件异常"
        [[ "$(systemctl show --value -p LoadState "gostc-$role.service")" == loaded ]] ||
            fail "$role 服务未正常加载，请先运行 gostcctl doctor"
        state=$(systemctl show --value -p ActiveState "gostc-$role.service")
        case "$state" in
            active)
                /usr/bin/gostcctl check "$role"
                active="${active:+$active }$role" ;;
            inactive) ;;
            *) fail "$role 状态为 $state，请先运行 gostcctl doctor" ;;
        esac
    done
    queue=$(setting GOSTC_TRAFFIC_DIR /etc/gostc/node.env)
    [[ -z "$queue" || "$queue" == /var/lib/gostc-node/traffic ]] ||
        fail '检测到自定义节点队列，请额外备份该目录并按手册升级'
    if exists /etc/gostc/cap.key; then
        [[ -f /etc/gostc/cap.key && ! -L /etc/gostc/cap.key ]] || fail '外部验证密钥文件异常'
        if grep -q '^gostc_local_' /etc/gostc/cap.key; then fail '请先按手册迁移旧式本地 Cap 配置'; fi
    fi
    if running panel; then
        addr=$(setting GOSTC_ADMIN_ADDR /etc/gostc/panel.env)
        panel_addr=${addr:-127.0.0.1:8080}
        [[ "$panel_addr" =~ ^(localhost|[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+|\[[0-9a-fA-F:]+\])?:[0-9]{1,5}$ ]] ||
            fail '面板监听地址无法安全探测，请按手册升级'
        case "$panel_addr" in
            :*|localhost:*|0.0.0.0:*) panel_addr=127.0.0.1:${panel_addr##*:} ;;
            '[::]:'*) panel_addr="[::1]:${panel_addr##*:}" ;;
        esac
        panel_probe || fail '原面板登录页或本机数据库不可用，请先排查故障'
    fi
    if ! exists "$backups"; then install -d -m 700 "$backups"; fi
    [[ -d "$backups" && ! -L "$backups" && "$(stat -c %u:%a "$backups")" == 0:700 ]] ||
        fail "$backups 需为 root 所有的 0700 普通目录"
    (
        cd /
        bad=$(find "${paths[@]}" -type l ! \( -path var/lib/gostc-panel/data/node-packages \
            -lname /usr/share/gostc/node-packages \) -print -quit)
        [[ -z "$bad" ]] || fail '包含指向其他路径的链接，请单独核实并备份后手动升级'
        size=$(du --apparent-size -skc -- "${paths[@]}" | awk 'END {print $1}')
        free=$(df -Pk "$backups" | awk 'END {print $4}')
        (( free > size + 524288 )) || fail '备份分区空间不足，请为快照和升级额外留出 512 MiB'
    )
    [[ "$(package_state)" == "installed $old $arch install ok" ]] || fail '下载期间已安装的软件包状态发生变化'
}

take_snapshot() {
    local role
    snapshot=$(mktemp -d "$backups/$(date -u +%Y%m%dT%H%M%SZ)-XXXXXXXX")
    printf 'snapshot=%s\nfrom=%s\nto=%s\narch=%s\nrunning=%s\n' "$snapshot" "$old" "$target" \
        "$arch" "$active" >"$snapshot/upgrade.txt"
    cp "$snapshot/upgrade.txt" "$backups/upgrade.pending"
    phase=stopping
    sync -f "$snapshot"
    note "停服前运行的角色 ${active:-无}，备份目录 $snapshot"
    for role in client node panel; do
        if running "$role"; then systemctl stop "gostc-$role.service"; fi
    done
    for role in "${roles[@]}"; do
        [[ "$(systemctl show --value -p ActiveState "gostc-$role.service")" == inactive ]] ||
            fail "$role 未正常停止，已取消升级"
    done
    state_inventory >state.before || fail '无法读取停服数据目录或密钥属性'
    (
        cd "$snapshot"
        tar --acls --xattrs --numeric-owner -cpf state.tar.part -C / -- "${paths[@]}"
        tar --acls --xattrs --numeric-owner -df state.tar.part -C /
        mv state.tar.part state.tar
        sha256sum state.tar upgrade.txt >SHA256SUMS
        sha256sum --check --status SHA256SUMS
        sync -f .
    )
    note '已校验停服快照。请妥善保管，内含数据库、配置与密钥'
}

start_services() {
    local role i pid
    for role in "${roles[@]}"; do
        if ! running "$role"; then continue; fi
        /usr/bin/gostcctl check "$role"
        systemctl start "gostc-$role.service"
        if [[ "$role" == panel ]]; then
            for ((i=0; i<90; i++)); do
                if panel_probe; then break; fi
                sleep 1
            done
            (( i < 90 )) || fail '升级后面板未就绪，请检查 gostcctl logs panel'
        fi
        pid=$(systemctl show --value -p MainPID "gostc-$role.service")
        sleep 2
        if [[ ! "$pid" =~ ^[1-9][0-9]*$ || "$pid" != "$(systemctl show --value -p MainPID "gostc-$role.service")" ]] ||
           ! systemctl is-active --quiet "gostc-$role.service"; then
            fail "$role 启动后不稳定，请检查服务日志"
        fi
        note "$role 已启动"
    done
}

# Compare the stopped host to its own snapshot. Once services start, WAL
# replay and SQLite recovery can legitimately change the same files.
state_inventory() {
    local role dir file
    (
        cd /
        for role in "${roles[@]}"; do
            dir="var/lib/gostc-$role"
            if exists "$dir"; then
                [[ -d "$dir" && ! -L "$dir" ]] || exit 1
                find "$dir" -print0 || exit 1
            fi
        done
        for file in etc/gostc/{node,client,cap}.key; do
            if exists "$file"; then
                [[ -f "$file" && ! -L "$file" ]] || exit 1
                printf '%s\0' "$file"
                stat -c '%u:%g:%a:%h:%n' "$file" || exit 1
                printf '\0'
            fi
        done
    ) | sort -z
}

verify_stopped_state() {
    local item
    local -a data=()
    state_inventory >state.after || fail '无法读取升级后的数据目录或密钥属性'
    cmp -s state.before state.after || fail '升级后数据文件清单或密钥权限发生变化，请核查快照'
    # GNU tar compares archived bytes, metadata and symlinks but ignores
    # new files. The NUL-delimited inventory above catches additions too.
    for item in "${paths[@]}"; do
        if [[ "$item" == var/lib/gostc-* || "$item" == "${node_cert#/}" ]]; then data+=("$item"); fi
    done
    if (( ${#data[@]} )); then
        tar --acls --xattrs --numeric-owner -df "$snapshot/state.tar" -C / -- "${data[@]}" \
            >"$snapshot/state.diff" 2>&1 || fail '升级后数据与停服快照不符，请检查快照目录中的 state.diff'
        rm -- "$snapshot/state.diff"
    fi
    note '已核对配置、密钥和停服数据，准备恢复原服务'
}

upgrade_host() {
    inspect_host
    take_snapshot
    # dpkg reports edited conffiles too. Verify their pre-upgrade content separately.
    local secret cfg
    local -a protected_env=()
    sha256sum /etc/gostc/{panel,node,client}.env >settings.sha256
    for cfg in /etc/gostc/{panel,node,client}.env; do
        if [[ "$(stat -c '%u:%a:%h' -- "$cfg")" == 0:400:1 ]]; then protected_env+=("$cfg"); fi
    done
    for secret in /etc/gostc/{cap,node,client}.key; do
        if [[ -f "$secret" ]]; then sha256sum "$secret" >>settings.sha256; fi
    done
    # The network and snapshot may have taken time. Never install over a
    # package concurrently changed by an external package manager.
    phase=installing
    [[ "$(package_state)" == "installed $old $arch install ok" ]] || fail '软件包状态发生变化，中止升级'
    "./$app" install </dev/null
    [[ "$(package_state)" == "installed $target $arch install ok" ]] || fail '升级后 dpkg 版本或状态异常'
    local verify
    sha256sum --check --status settings.sha256 || fail '升级后配置或密钥发生变化，请核查快照'
    verify=$(dpkg --verify gostc-6b | awk '
        NF==3 && $2=="c" && $3 ~ /^\/etc\/gostc\/(panel|node|client)\.env$/ {next}
        {print}
    ')
    [[ -z "$verify" ]] || fail '已安装的程序文件校验失败'
    # postinst defaults the .env files to 0600. Retain stricter read-only
    # files after the digest check, without granting any new permissions.
    if (( ${#protected_env[@]} )); then
        for cfg in "${protected_env[@]}"; do
            [[ -f "$cfg" && ! -L "$cfg" && "$(stat -c '%u:%a:%h' -- "$cfg")" =~ ^0:(400|600):1$ ]] ||
                fail '只读配置文件属性异常，请核查快照'
            chmod 0400 "$cfg"
        done
    fi
    verify_stopped_state
    phase=starting
    start_services
    rm -- "$backups/upgrade.pending"
    phase=complete
    note "本机已升级 $old → $target，快照 $snapshot"
    note '请核对登录、账单、流量补报和设备连接，再恢复业务'
}

cleanup() {
    local rc=$? role restored=yes
    trap - EXIT
    trap '' INT TERM HUP
    set +e
    if [[ -n "$agent" ]]; then cleanup_agent; fi
    if [[ "$phase" == access ]]; then
        if (( rc == 0 )); then rc=1; fi
        if restore_panel_access; then
            note '已恢复原入口和服务状态，未回退已完成的软件包升级'
        else
            note '自动恢复失败，请检查 gostcctl doctor 和原入口配置'
        fi
    elif [[ "$phase" == stopping ]]; then
        if (( rc == 0 )); then rc=1; fi
        note '升级在替换程序前中断，正在恢复原服务'
        rm -f -- "$snapshot/state.tar.part"
        for role in "${roles[@]}"; do
            if running "$role"; then
                systemctl start "gostc-$role.service" && systemctl is-active --quiet "gostc-$role.service" || restored=no
            fi
        done
        if [[ "$restored" == yes ]]; then rm -f -- "$backups/upgrade.pending"; else note '请检查 gostcctl doctor'; fi
    elif [[ "$phase" == installing || "$phase" == starting ]]; then
        if (( rc == 0 )); then rc=1; fi
        if [[ "$phase" == starting ]]; then
            for role in client node panel; do
                if running "$role"; then systemctl stop "gostc-$role.service" || note "请检查 $role 服务"; fi
            done
        fi
        note "升级未完成，保留现场和快照 $snapshot。请先检查 dpkg --audit 和 gostcctl doctor"
        note "禁止直接覆盖数据库或降级。核实服务与账务后按手册处理 $backups/upgrade.pending"
    fi
    if [[ -n "$stored" ]]; then rm -f -- "$stored"; fi
    if [[ -n "$tmp" ]]; then rm -rf -- "$tmp"; fi
    exit "$rc"
}

# shellcheck shell=bash
# Debian package roles. Only the online entry points call these functions.
parse_agent() {
    layout=auto
    address=''
    key_source=''
    panel_pin=''
    cert_staged=no
    tls=true
    selected=''
    client_dir=''
    service_stage=''
    op_lock=''
    managed_tmp=''
    portable_tmp=''
    while (( $# )); do
        case "$1" in
            --addr) [[ -z "$address" && -n "${2:-}" ]] || fail '请提供一次 --addr 主机:端口'
                address=$2; shift ;;
            --no-tls) [[ "$tls" == true ]] || fail '选项重复'
                tls=false ;;
            --key-file) [[ -z "$key_source" && "${2:-}" == /* ]] || fail '请指定一次密钥文件的绝对路径'
                key_source=$2; shift ;;
            --panel-sha256) [[ -z "$panel_pin" && "${2:-}" =~ ^[a-fA-F0-9]{64}$ ]] ||
                    fail '请提供一次面板证书 SHA-256 指纹，须为 64 位十六进制'
                panel_pin=$2; shift ;;
            --deb) [[ "$layout" == auto ]] || fail '部署方式冲突'
                layout=deb ;;
            --dir) [[ "$layout" == auto && "$agent" == client && "${2:-}" == /* ]] || fail '请指定独立客户端的绝对路径'
                layout=portable; client_dir=$2; shift ;;
            --code) [[ "$layout" == auto && "$agent" == node && "${2:-}" =~ ^[a-zA-Z0-9_-]{1,100}$ ]] || fail '请核对节点编号'
                layout=managed; selected=$2; shift ;;
            *) fail '参数错误，请用 --help 查看选项。不要把密钥写入命令行' ;;
        esac
        shift
    done
    os=$(uname -s)
    case "$os" in Linux|Darwin) ;; *) fail '不支持此操作系统' ;; esac
    if [[ "$agent" == client && "$layout" == auto ]]; then
        if [[ "$os" == Darwin || "$(id -u)" != 0 ]]; then layout=portable; fi
    fi
    if [[ "$layout" == portable ]]; then
        [[ "$(id -u)" != 0 ]] || fail '请用普通用户安装独立客户端，勿使用 sudo'
        client_dir=${client_dir:-"${HOME:?}/GOSTC-Client"}
    else
        [[ "$os" == Linux ]] || fail '节点和系统服务需要 Linux'
        if [[ "$mode" != check && "$(id -u)" != 0 ]]; then fail '请以 root 安装或升级系统服务'; fi
        if [[ "$agent" == node && "$layout" == auto ]]; then detect_managed_node; fi
        if [[ "$layout" == auto ]]; then layout=deb; fi
    fi
    if [[ -n "$panel_pin" && ( "$agent" != node || "$tls" != true ) ]]; then
        fail '--panel-sha256 仅适用于启用 TLS 的 Debian 节点'
    fi
    if [[ -n "$address$key_source$panel_pin" || "$tls" == false ]]; then
        [[ "$layout" == deb && ( "$mode" == auto || "$mode" == install ) ]] ||
            fail '地址、TLS 和密钥选项仅用于首次安装 Debian 服务'
    fi
    if [[ "$layout" != deb ]]; then
        case "$(uname -m)" in
            amd64|x86_64) arch=amd64 ;;
            aarch64|arm64) arch=arm64 ;;
            *) fail '仅支持 64 位 Intel、AMD 或 ARM 主机' ;;
        esac
    fi
}

valid_address() {
    local host=${1%:*} number=${1##*:}
    [[ "$1" == *:* && "$number" =~ ^[1-9][0-9]{0,4}$ && "$number" -le 65535 &&
        -n "$host" && ${#host} -le 253 ]] || return 1
    if [[ "$host" =~ ^\[([a-fA-F0-9:]+)\]$ ]]; then
        # Numeric IPv6 only. Do not perform DNS lookups here.
        awk -v ip="${BASH_REMATCH[1]}" 'BEGIN {
            if (ip ~ /:::|^:[^:]|[^:]:$/) exit 1
            compressed = gsub(/::/,":",ip)
            n = split(ip,parts,":")
            for (i=1;i<=n;i++) {
                if (length(parts[i])>4) exit 1
                if (length(parts[i])) fields++
            }
            exit !((compressed==1 && fields<8) || (!compressed && fields==8))
        }'
    elif [[ "$host" =~ ^[0-9.]+$ ]]; then
        awk -v ip="$host" 'BEGIN {
            if (split(ip,p,"[.]")!=4) exit 1
            for(i=1;i<=4;i++) if(!length(p[i]) || p[i]~/^0[0-9]/ || p[i]+0>255) exit 1
        }'
    else
        [[ "$host" =~ ^[A-Za-z0-9.-]+$ ]] &&
        awk -v host="$host" 'BEGIN {
            n=split(host,p,"[.]")
            for(i=1;i<=n;i++) if(!length(p[i]) || length(p[i])>63 || p[i]~/^-|-$/) exit 1
        }'
    fi
}

private_key() {
    if ! [[ -f "$1" && ! -L "$1" && "$(stat -c '%u:%a:%h' -- "$1")" =~ ^0:(400|600):1$ &&
        "$(stat -c %s -- "$1")" -le 4097 ]] ||
        ! awk 'NR!=1 || !length || length>4096 || /[[:space:][:cntrl:]]/{exit 1} END {if (NR!=1) exit 1}' "$1"; then
        fail '密钥必须是 root 独占的 400/600 普通文件，单行、非空且没有空白字符'
    fi
}

safe_env() {
    [[ -d /etc/gostc && ! -L /etc/gostc && "$(stat -c %u:%a /etc/gostc)" == 0:700 &&
       -f "$env_file" && ! -L "$env_file" && "$(stat -c %u:%a:%h "$env_file")" =~ ^0:(400|600):1$ ]] ||
        fail '服务配置文件缺失或权限异常，未覆盖'
}

unused_service() {
    local state
    safe_env
    if exists "$agent_key"; then fail '已存在密钥，不会覆盖'; fi
    state=$(systemctl show --value -p ActiveState "$agent_unit")
    [[ "$state" == inactive && "$(systemctl show --value -p UnitFileState "$agent_unit")" == disabled ]] ||
        fail "请先检查 $agent_unit 的启用状态，未修改"
    # A modified address without a key may indicate a lost credential.
    awk '
        /^[[:space:]]*GOSTC_CLIENT_ADDR[[:space:]]*=/ {a++; if ($0!="GOSTC_CLIENT_ADDR=") exit 1}
        /^[[:space:]]*GOSTC_CLIENT_TLS[[:space:]]*=/ {t++; if ($0!="GOSTC_CLIENT_TLS=true") exit 1}
        END {if (a!=1 || t!=1) exit 1}
    ' "$env_file" || fail '发现已有连接配置但密钥缺失，请先核对原配置和密钥。未自动覆盖'
}

prepare_service() {
    env_file=/etc/gostc/$agent.env
    agent_key=/etc/gostc/$agent.key
    agent_unit=gostc-$agent.service
    if [[ -n "$old" ]]; then
        safe_env
        if exists "$agent_key"; then
            [[ "$mode" != install && -z "$address$key_source$panel_pin" && "$tls" == true ]] ||
                fail '角色已经配置，不会重新录入地址或密钥。升级时请去掉新装参数'
            private_key "$agent_key"
            /usr/bin/gostcctl check "$agent"
            mode=upgrade
            note "将沿用 $env_file 和 $agent_key。同机服务共享 Debian 软件包"
            return
        fi
        unused_service
    fi
    [[ "$mode" != upgrade ]] || fail "未配置 $agent，upgrade 不会新建服务"
    adding=yes
    if [[ -n "$old" ]]; then
        mode=upgrade
        note "本机已有共享软件包。如有更新，将先备份并升级原有角色，再添加 $agent"
    else
        mode=install
    fi
}

# Only a local, verified panel identity or an independently supplied fingerprint
# can authorize an extra leaf. The certificate probe never sends the node key.
prepare_panel_certificate() {
    local details host="${address%:*}" verify=-verify_hostname status
    if [[ -z "$panel_pin" && -s "$panel_identity" && ! -L "$panel_identity" ]]; then
        if details=$(/usr/bin/gostcctl address 2>/dev/null) &&
           [[ "$details" == *'本机自签名证书'* && "$details" == *" https://$address/login" ]]; then
            panel_pin=$(printf '%s\n' "$details" | awk '/^HTTPS .* SHA-256 / {print $NF}')
            [[ "$panel_pin" =~ ^[a-fA-F0-9]{64}$ ]] || fail '无法核对同机面板指纹，请检查 gostcctl address'
        fi
    fi
    # For a remote panel, ask for an out-of-band fingerprint only when the
    # normal HTTPS trust check fails. Never offer the peer's own value as a default.
    if [[ -z "$panel_pin" ]]; then
        if curl -qfgs --connect-timeout 5 --max-time 10 -o /dev/null "https://$address/login"; then
            return 0
        else
            status=$?
        fi
        if [[ "$status" == 60 ]]; then
            note '系统未能验证面板证书。自签名入口请在面板主机运行 gostcctl address。'
            [[ -t 0 && -z "$key_source" ]] ||
                fail '请检查证书链，或用 --panel-sha256 指定独立核对的自签名证书指纹'
            IFS= read -r -p '请输入独立核对的 HTTPS 证书 SHA-256 指纹，回车取消 > ' panel_pin ||
                fail '未读取到面板证书指纹'
            [[ "$panel_pin" =~ ^[a-fA-F0-9]{64}$ ]] || fail '请核对面板地址、证书有效期或 64 位指纹'
        fi
    fi
    [[ -n "$panel_pin" ]] || return 0
    if exists "$node_cert"; then fail "已有 $node_cert，请先核对原节点证书，未覆盖"; fi
    command -v openssl >/dev/null && command -v timeout >/dev/null || fail '核对面板指纹需要 openssl 和 coreutils'
    if [[ "$host" == \[*\] || "$host" =~ ^[0-9.]+$ ]]; then
        host=${host#\[}; host=${host%\]}
        verify=-verify_ip
    fi
    timeout 10 openssl s_client -connect "$address" -showcerts </dev/null 2>/dev/null |
        openssl x509 -out panel.crt 2>/dev/null || fail '未能取得面板证书，请检查 HTTPS 地址和端口'
    openssl x509 -in panel.crt -outform DER -out panel.der
    printf '%s  panel.der\n' "$panel_pin" | check_hash || fail '面板证书指纹不匹配，未写入密钥或信任证书'
    openssl x509 -in panel.crt -noout -ext basicConstraints | grep -Fq 'CA:FALSE' &&
        openssl verify -trusted panel.crt -check_ss_sig -purpose sslserver "$verify" "$host" panel.crt >/dev/null ||
        fail '请核对自签名面板证书的用途、主机名和有效期'
    note "已核实 HTTPS 面板证书 SHA-256 $panel_pin，仅供节点服务使用"
}

collect_settings() {
    local value
    if [[ -z "$address" ]]; then
        [[ -t 0 ]] || fail '新装需要终端，或指定 --addr 和 --key-file'
        IFS= read -r -p '面板主机和端口（例如 panel.example.test:443）> ' address || fail '未提供地址'
    fi
    valid_address "$address" || fail '请输入有效的 主机:端口 或 [IPv6]:端口，不能包含路径、协议或密码'
    note "初始化 $agent，连接 $address，TLS=$tls"
    if [[ "$tls" == false ]]; then note '明文连接仅用于隔离测试，公网请使用可信 TLS'; fi
    if [[ "$agent" == node && "$tls" == true ]]; then prepare_panel_certificate; fi
    if [[ -n "$key_source" ]]; then
        private_key "$key_source"
        # Match the single trailing newline written by gostcctl and the panel.
        printf '%s\n' "$(<"$key_source")" >private.key
    else
        [[ -t 0 ]] || fail '非交互模式须使用 --key-file /绝对路径'
        IFS= read -r -s -p "请核实地址后输入 $agent 密钥（不回显）> " value || fail '未读取到密钥'
        printf '\n' >&2
        printf '%s\n' "$value" >private.key
        unset value
    fi
    private_key private.key
    if [[ "$agent" == node ]]; then
        local existing
        for existing in /opt/gostc-node-*/node.key; do
            if [[ -f "$existing" && ! -L "$existing" ]] && cmp -s private.key "$existing"; then
                fail '同一节点已由面板下发，请使用 --code 编号 升级，避免重复启动'
            fi
        done
    fi
}

stable_service() {
    local pid
    pid=$(systemctl show --value -p MainPID "$1")
    sleep 2
    [[ "$pid" =~ ^[1-9][0-9]*$ && "$pid" == "$(systemctl show --value -p MainPID "$1")" ]] &&
        systemctl is-active --quiet "$1"
}

provision_service() {
    [[ "$(package_state)" == "installed $target $arch install ok" ]] || fail '请先检查 Debian 软件包状态'
    unused_service
    service_stage=$(mktemp -d /etc/gostc/.setup.XXXXXXXX)
    cp -p "$env_file" "$service_stage/original"
    awk -v addr="$address" -v tls="$tls" '
        /^GOSTC_CLIENT_ADDR=/ {$0="GOSTC_CLIENT_ADDR="addr}
        /^GOSTC_CLIENT_TLS=/ {$0="GOSTC_CLIENT_TLS="tls}
        {print}
    ' "$service_stage/original" > "$service_stage/updated"
    cmp -s "$env_file" "$service_stage/original" || fail '配置在安装期间已更改'
    if [[ -n "$panel_pin" ]]; then
        # /etc/gostc is private to root. Publish only the verified leaf outside
        # the system CA directory so the unprivileged service can read it.
        if grep -Eq '^[[:space:]]*SSL_CERT_FILE[[:space:]]*=' "$env_file"; then
            fail '已配置自定义 SSL_CERT_FILE，请核实原信任设置，未覆盖'
        fi
        printf 'SSL_CERT_FILE=%s\n' "$node_cert" >>"$service_stage/updated"
        (set -C; cat panel.crt >"$node_cert") || fail "无法保存面板证书，未覆盖 $node_cert"
        cert_staged=yes
        chmod 0644 "$node_cert"
    fi
    /usr/bin/gostcctl init "$agent" --file "$tmp/private.key"
    mv -fT "$service_stage/updated" "$env_file"
    cert_staged=no
    /usr/bin/gostcctl check "$agent"
    if ! /usr/bin/gostcctl enable "$agent" || ! stable_service "$agent_unit"; then
        systemctl disable --now "$agent_unit" || note '请检查服务状态'
        fail "启动未通过，已保留地址与密钥。排查后运行 sudo gostcctl enable $agent"
    fi
    note "$agent 服务已启动并设为开机自启。请在面板核对在线状态并测试隧道"
}

cleanup_agent() {
    if [[ "$cert_staged" == yes ]] && ! grep -Fxq "SSL_CERT_FILE=$node_cert" "$env_file"; then
        rm -f -- "$node_cert"
    fi
    if [[ -n "$service_stage" ]]; then rm -rf -- "$service_stage"; fi
    if [[ -n "$managed_tmp" ]]; then cleanup_managed; fi
    if [[ -n "$portable_tmp" ]]; then cleanup_portable; fi
    if [[ -n "$op_lock" ]]; then rmdir -- "$op_lock" || note "请检查锁目录 $op_lock"; fi
}

# shellcheck shell=bash
# Preserve the per-code systemd units created by the panel (command or SSH).
detect_managed_node() {
    local item code
    for item in /etc/systemd/system/gostc-node-*.service /opt/gostc-node-*; do
        exists "$item" || continue
        code=${item##*/gostc-node-}
        if [[ "$item" == /etc/* ]]; then code=${code%.service}; fi
        [[ "$code" =~ ^[a-zA-Z0-9_-]{1,100}$ ]] || fail '节点目录不明确，请检查 /opt 与 systemd 配置'
        if [[ -n "$selected" && "$selected" != "$code" ]] || exists /etc/gostc/node.key; then
            fail '检测到多个节点，请用 --code 编号 或 --deb 指定目标'
        fi
        selected=$code
        layout=managed
    done
}

# Portable and per-code installs have no dpkg database. Validate a marker
# written by this installer before comparing the five numeric tag fields.
check_previous_tag() {
    local prior
    if ! exists "$1"; then return; fi
    [[ -f "$1" && ! -L "$1" ]] || fail '本地版本记录异常'
    prior=$(cat "$1")
    [[ "$prior" =~ ^v[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}-6b\.[0-9]{8}-[1-9][0-9]{0,8}$ ]] ||
        fail '本地版本记录无效，未覆盖'
    awk -v prev="$prior" -v latest="$tag" 'BEGIN {
        split(substr(prev,2),a,/[.-]/); split(substr(latest,2),b,/[.-]/)
        for(i=1;i<=6;i++) if(a[i]+0!=b[i]+0) exit (a[i]+0>b[i]+0)
    }' || fail '本机版本更高，拒绝降级'
}

managed_node() {
    local state check_file overrides home_fix=no
    [[ "$mode" != install ]] || fail '面板下发的节点已存在，请使用 upgrade'
    [[ -d /run/systemd/system && "$(id -u)" == 0 ]] || fail '请在 Linux systemd 主机使用 root 核对已有节点'
    node_name="gostc-node-$selected"
    node_dir="/opt/$node_name"
    node_unit="/etc/systemd/system/$node_name.service"
    node_mark="$node_dir/.gostc-release"
    managed_override="$node_unit.d/90-gostc-home.conf"
    override_added=no
    overrides=$(systemctl show --value -p DropInPaths "$node_name")
    if [[ -n "$overrides" ]]; then
        if [[ "$overrides" != "$managed_override" || ! -f "$managed_override" || -L "$managed_override" || -L "$node_unit.d" ]] ||
            ! cmp -s "$managed_override" <(printf '[Service]\nEnvironment=HOME=/root\n'); then
            fail '检测到自定义 systemd 覆盖项，请先核对原服务及队列，未改动'
        fi
    fi
    if [[ "$mode" != check ]]; then
        exec 9>/run/gostc-online.lock
        flock -n 9 || fail '已有部署任务正在进行'
        exec 8>"/run/$node_name.lock"
        flock -n 8 || fail '此节点正在由面板安装'
    fi
    [[ -d "$node_dir" && ! -L "$node_dir" && "$(stat -c %u:%a "$node_dir")" == 0:700 ]] ||
        fail '找不到受管节点目录，或原目录权限异常'
    for check_file in "$node_unit" "$node_dir/gostc"; do
        [[ -f "$check_file" && ! -L "$check_file" &&
            "$(stat -c %u:%a:%h "$check_file")" =~ ^0:[0-7][0145][0145]:1$ ]] ||
            fail '原节点单元或程序文件异常，未替换'
    done
    private_key "$node_dir/node.key"
    if ! grep -Fxq "# Managed by GOSTC: $node_name" "$node_unit" ||
        ! grep -Fxq "WorkingDirectory=$node_dir" "$node_unit" ||
        ! grep -F "ExecStart=$node_dir/gostc -s " "$node_unit" | grep -Fq " -key-file $node_dir/node.key " ||
        ! [[ "$(systemctl show --value -p FragmentPath "$node_name")" == "$node_unit" &&
           -z "$(systemctl show --value -p User "$node_name")" ]]; then
        fail '该节点不是面板的标准单元或存在服务覆盖项，请先核对部署方式'
    fi
    local -a identity=("$node_dir/node.key" "$node_unit")
    if grep -Fxq "Environment=SSL_CERT_FILE=$node_dir/panel.crt" "$node_unit"; then
        [[ -s "$node_dir/panel.crt" && -f "$node_dir/panel.crt" && ! -L "$node_dir/panel.crt" &&
           "$(stat -c %u:%a:%h "$node_dir/panel.crt")" == 0:600:1 ]] ||
            fail '面板证书缺失或属性异常，请核对节点证书后再升级'
        identity+=("$node_dir/panel.crt")
    fi
    sha256sum "${identity[@]}" >identity.sha256
    latest_release
    check_previous_tag "$node_mark"
    app="gostc-linux-$arch.gz"
    get_asset
    gzip -dc -- "$app" >agent
    chmod 700 agent
    ./agent -version >/dev/null || fail '节点程序无法在本机运行'
    if [[ "$mode" == check ]]; then note "节点 $selected 预检通过，未停服"; return; fi
    state=$(systemctl show --value -p ActiveState "$node_name")
    # Old system units without User= may have no HOME. Retain XDG and any
    # explicit queue location; never move pending reports to a different path.
    if [[ "$state" != active && -z "$overrides" ]] &&
       ! grep -Eq '^(Environment(File)?=.*(HOME|GOSTC_TRAFFIC_DIR)|EnvironmentFile=|PassEnvironment=)' "$node_unit"; then
        home_fix=yes
        if [[ "$state" == activating && "$(systemctl show --value -p SubState "$node_name")" == auto-restart ]] &&
           journalctl --no-pager -u "$node_name" -b -n 12 -o cat | grep -F '无法初始化本地流量队列' >/dev/null; then
            note '检测到旧节点因流量队列目录未设置而循环重启'
        elif [[ "$state" != inactive ]]; then
            fail '服务状态异常，请先检查该节点'
        fi
        if exists "$node_unit.d"; then
            [[ -d "$node_unit.d" && ! -L "$node_unit.d" && "$(stat -c %u:%a "$node_unit.d")" =~ ^0:7[05][05]$ ]] ||
                fail '节点单元目录权限异常'
        fi
        if exists "$managed_override"; then fail '已存在同名 systemd 配置，请先检查'; fi
    elif [[ "$state" != active && "$state" != inactive ]]; then
        fail '服务状态异常，请先检查该节点'
    fi
    if [[ "$home_fix" == no ]] && cmp -s agent "$node_dir/gostc"; then
        note "节点 $selected 已是相同程序，无需重启"
        return
    fi
    if ! exists "$backups"; then install -d -m 700 "$backups"; fi
    [[ ! -L "$backups" && -d "$backups" && "$(stat -c %u:%a "$backups")" == 0:700 ]] ||
        fail '备份目录须归 root 所有且权限为 700'
    snapshot=$(mktemp -d "$backups/$node_name-XXXXXXXX")
    cp -p "$node_dir/gostc" "${identity[@]}" "$snapshot/"
    if exists "$node_mark"; then cp -p "$node_mark" "$snapshot/release"; fi
    printf '%s\n' "$state" >"$snapshot/state"
    (cd "$snapshot"; sha256sum gostc "${identity[@]##*/}" state >SHA256SUMS; sha256sum -c --status SHA256SUMS)
    note "仅更新 $node_name，程序、密钥和单元备份位于 $snapshot"
    managed_phase=prepare
    managed_active=$state
    managed_tmp=$(mktemp -d "$node_dir/.update.XXXXXXXX")
    install -m 700 agent "$managed_tmp/new"
    cmp -s agent "$managed_tmp/new"
    ln "$node_dir/gostc" "$managed_tmp/old"
    printf '%s\n' "$tag" >"$managed_tmp/release"
    sha256sum -c --status identity.sha256 || fail '下载期间密钥或单元发生了改变'
    [[ "$state" == "$(systemctl show --value -p ActiveState "$node_name")" ]] || fail '节点状态已变化'
    managed_phase=stopping
    if [[ "$state" != inactive ]]; then systemctl stop "$node_name"; fi
    [[ "$(systemctl show --value -p ActiveState "$node_name")" == inactive ]] || fail '节点停止失败'
    managed_phase=switching
    if [[ "$home_fix" == yes ]]; then
        if ! exists "$node_unit.d"; then install -d -m 755 "$node_unit.d"; fi
        printf '[Service]\nEnvironment=HOME=/root\n' >"$managed_tmp/home.conf"
        install -m 644 "$managed_tmp/home.conf" "$managed_override"
        override_added=yes
        systemctl daemon-reload
        note "已通过 $managed_override 补齐旧服务的 HOME，保留原单元与队列"
    fi
    mv -fT "$managed_tmp/new" "$node_dir/gostc"
    if [[ "$state" != inactive ]]; then
        systemctl start "$node_name"
        stable_service "$node_name" || fail '新进程未通过启动检查'
    fi
    sha256sum -c --status identity.sha256 || fail '节点身份文件发生变化，请核对备份'
    mv -fT "$managed_tmp/release" "$node_mark"
    managed_phase=complete
    note "已升级 $node_name，当前 $(systemctl show --value -p ActiveState "$node_name")。请在面板核对连接和流量补报"
}

cleanup_managed() {
    local failed=no
    if [[ "$managed_phase" == switching ]]; then
        if [[ "$managed_active" != inactive ]]; then systemctl stop "$node_name" || failed=yes; fi
        if [[ "$override_added" == yes ]]; then
            rm -f -- "$managed_override" && systemctl daemon-reload || failed=yes
        fi
        if [[ ! "$managed_tmp/old" -ef "$node_dir/gostc" ]]; then
            mv -fT "$managed_tmp/old" "$node_dir/gostc" || failed=yes
        fi
        if [[ ! -e "$managed_tmp/release" ]]; then
            if [[ -f "$snapshot/release" ]]; then
                cp -p "$snapshot/release" "$node_mark" || failed=yes
            else
                rm -f -- "$node_mark" || failed=yes
            fi
        fi
    fi
    if [[ "$managed_phase" == switching || "$managed_phase" == stopping ]]; then
        if [[ "$managed_active" != inactive && "$failed" == no ]]; then
            systemctl start "$node_name" && stable_service "$node_name" || failed=yes
        fi
        if [[ "$failed" == yes ]]; then note "恢复未完成，请检查 $snapshot 与 $managed_tmp"; return; fi
        note '已恢复节点原程序和运行状态'
    fi
    rm -rf -- "$managed_tmp"
}

# shellcheck shell=bash
# Non-root Linux/macOS desktop installs. Do not replace the agent directory:
# it can contain local configuration, certificates or application state.
private_dir() {
    local perm
    [[ -d "$1" && -O "$1" && ! -L "$1" ]] || fail '请选择属于当前用户的真实目录'
    if [[ "$os" == Darwin ]]; then perm=$(stat -f '%Lp' "$1"); else perm=$(stat -c '%a' "$1"); fi
    (( (8#$perm & 022) == 0 )) || fail '请先收紧目录权限，不能允许组或其他用户写入'
}

inspect_portable() {
    local f
    if ! exists "$client_dir"; then
        [[ "$mode" != upgrade ]] || fail '未发现独立客户端，upgrade 不会新建目录。旧版可用 --dir 指定解压目录'
        return
    fi
    [[ "$mode" != install ]] || fail '目标目录已存在，未覆盖'
    private_dir "$client_dir"
    private_dir "$client_dir/agent"
    if exists "$client_dir/settings"; then
        private_dir "$client_dir/settings"
        for f in panel.txt client.key; do
            if exists "$client_dir/settings/$f"; then
                [[ -f "$client_dir/settings/$f" && ! -L "$client_dir/settings/$f" ]] || fail '原连接配置路径异常'
            fi
        done
    fi
    for f in "${client_files[@]}"; do
        [[ -f "$client_dir/$f" && -O "$client_dir/$f" && ! -L "$client_dir/$f" ]] ||
            fail '目标并非完整的独立客户端，未覆盖。请指定原客户端包的解压目录'
    done
    check_previous_tag "$client_dir/.gostc-release"
}

unpack_client() {
    local name=$1 f
    # Read each literal member into an installer-owned path. Never let tar
    # create links, traverse directories or overwrite user files.
    mkdir -p new/agent
    printf '%s\n' "${client_files[@]}" | sort >expected.names
    tar -tzf "$app" | awk -v root="$name/" 'index($0,root)!=1 {exit 1} {print substr($0,length(root)+1)}' |
        sort >actual.names
    cmp -s expected.names actual.names || fail '压缩包存在额外、重复或缺少的文件'
    tar -tvzf "$app" | awk 'substr($1,1,1)!="-" {exit 1}' || fail '客户端包含非普通文件'
    for f in "${client_files[@]}"; do
        tar -xOzf "$app" "$name/$f" >"new/$f"
        [[ -s "new/$f" ]] || fail '压缩包内容不完整'
    done
    awk 'NF!=2 || length($1)!=64 || $1!~/^[0-9a-f]+$/ {exit 1} {print $2}' new/SHA256SUMS.txt | sort >inner.names
    grep -vxF 'SHA256SUMS.txt' expected.names >wanted.names
    if ! cmp -s inner.names wanted.names || ! (cd new && check_hash <SHA256SUMS.txt); then
        fail '客户端内部 SHA-256 清单校验失败'
    fi
    chmod 700 new/agent/gostc new/connect.sh
    if [[ "$os" == Darwin ]]; then chmod 700 new/connect.command; fi
    new/agent/gostc -version >/dev/null || fail '程序无法在当前系统运行'
    printf '%s\n' "$tag" >new/.gostc-release
}

portable_client() {
    local parent name f different=no
    if [[ "$os" == Darwin ]]; then
        platform=darwin
        if [[ "$(sysctl -in hw.optional.arm64 2>/dev/null || :)" == 1 ]]; then arch=arm64; fi
    else
        platform=linux
    fi
    client_dir=${client_dir%/}
    [[ "$client_dir" == /* && "$client_dir" != / && ! "$client_dir" =~ [[:cntrl:]] &&
        "/${client_dir#/}/" != */../* && "/${client_dir#/}/" != */./* ]] || fail '请选择完整的客户端目录路径'
    client_files=(agent/gostc connect.sh FRP-NOTICES.txt START.txt SHA256SUMS.txt)
    if [[ "$os" == Darwin ]]; then client_files+=(connect.command); fi
    name="gostc-client-6b-$platform-$arch"
    app="$name.tar.gz"
    if [[ "$mode" != check ]]; then
        parent=${client_dir%/*}
        private_dir "$parent"
        mkdir "$client_dir.install-lock" || fail '目标目录正在更新或存在上一次中断的锁，请先检查'
        op_lock="$client_dir.install-lock"
    fi
    latest_release
    if [[ "$mode" != check ]]; then inspect_portable; fi
    get_asset
    unpack_client "$name"
    if [[ "$mode" == check ]]; then note '独立客户端预检通过，未安装'; return; fi
    inspect_portable
    portable_phase=prepare
    portable_tmp=$(mktemp -d "$parent/.gostc-client.XXXXXXXX")
    cp -pR new "$portable_tmp/new"
    (cd "$portable_tmp/new"; check_hash <SHA256SUMS.txt)
    if ! exists "$client_dir"; then
        mv "$portable_tmp/new" "$client_dir"
    else
        for f in "${client_files[@]}"; do
            if ! cmp -s "new/$f" "$client_dir/$f"; then different=yes; fi
        done
        if [[ "$different" == no ]]; then
            note '独立客户端已是相同程序，保留原文件'
            note "启动命令  \"$client_dir/connect.sh\""
            return
        fi
        portable_backup=$(mktemp -d "$client_dir/.backup.XXXXXXXX")
        mkdir "$portable_backup/agent"
        client_files+=(.gostc-release)
        for f in "${client_files[@]}"; do
            if exists "$client_dir/$f"; then cp -p "$client_dir/$f" "$portable_backup/$f"; fi
        done
        portable_phase=switching
        for f in "${client_files[@]}"; do
            mv -f "$portable_tmp/new/$f" "$client_dir/$f"
        done
        (cd "$client_dir"; check_hash <"$tmp/new/SHA256SUMS.txt")
        portable_phase=complete
        note "已备份旧程序 $portable_backup。settings、证书与自定义配置保持原位"
    fi
    note "独立客户端 $tag 已就绪。请先退出旧进程，再运行 \"$client_dir/connect.sh\""
}

cleanup_portable() {
    local f failed=no
    if [[ "$portable_phase" == switching ]]; then
        for f in "${client_files[@]}"; do
            if [[ -f "$portable_backup/$f" ]]; then
                mv -f "$portable_backup/$f" "$client_dir/$f" || failed=yes
            elif [[ "$f" == .gostc-release ]]; then
                rm -f -- "$client_dir/$f" || failed=yes
            fi
        done
        if [[ "$failed" == yes ]]; then note "恢复未完成，请检查 $portable_backup"; else note '已恢复原客户端'; fi
    fi
    rm -rf -- "$portable_tmp"
}


main() {
    mode=install
    case "${1:-}" in
        node|client) agent=$1; mode=auto; shift ;;
    esac
    if [[ "${0##*/}" == gostc-update ]]; then mode=upgrade; fi
    case "${1:-}" in
        -h|--help|help) usage; return ;;
        install|upgrade|check) mode=$1; shift ;;
        --check) mode=check; shift ;;
    esac
    if [[ -n "$agent" ]]; then
        declare -F parse_agent >/dev/null || fail '请使用正式入口 go、node 或 client'
        parse_agent "$@"
        shift "$#"
    fi
    if [[ "$mode" == install && -z "$agent" ]]; then
        while (( $# >= 2 )); do
            case "$1" in
                --port)
                    if [[ -n "$port" || ! "$2" =~ ^[1-9][0-9]{3,4}$ ]] || (( $2 < 1024 || $2 > 65535 )); then
                        fail '请指定一次 1024 到 65535 的端口'
                    fi
                    port=$2 ;;
                --access)
                    [[ -z "$access" && ( "$2" == auto || "$2" == local || "$2" =~ ^[a-fA-F0-9.:]+$ ) ]] ||
                        fail '请指定一次 --access auto、local 或 IP 地址'
                    access=$2 ;;
                *) break ;;
            esac
            shift 2
        done
    fi
    if [[ "$mode" == upgrade && -z "$agent" && $# == 2 && "$1" == --access && "$2" == auto ]]; then
        access=auto
        shift 2
    fi
    if (( $# )); then usage >&2; fail '参数错误。升级面板只支持可选的 --access auto，沿用原端口'; fi
    command -v curl >/dev/null || fail '请先安装 curl 和 ca-certificates'
    self=$(cd "$(dirname -- "$0")" && printf '%s/%s' "$PWD" "${0##*/}")
    [[ -f "$self" ]] || fail '请通过正式入口或保存后的脚本运行'
    trap cleanup EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
    tmp=$(mktemp -d /var/tmp/gostc-online.XXXXXXXX)
    cd "$tmp"
    if [[ -n "$agent" ]]; then
        case "$layout" in
            portable) portable_client; return ;;
            managed) managed_node; return ;;
        esac
    fi
    if [[ ! -f /etc/os-release ]] || ! grep -Eq '^ID="?debian"?$' /etc/os-release ||
       ! grep -Eq '^VERSION_ID="?13"?$' /etc/os-release; then
        fail '仅支持 Debian 13'
    fi
    [[ -d /run/systemd/system ]] || fail '需要运行 systemd 的 Debian 13 主机'
    arch=$(dpkg --print-architecture)
    case "$arch" in amd64|arm64) ;; *) fail "暂不支持 $arch 架构" ;; esac
    app="gostc-debian13-$arch"
    if [[ "$mode" != check ]]; then
        [[ "$(id -u)" == 0 ]] || fail '请以 root 身份执行安装或升级'
        exec 9>/run/gostc-online.lock
        flock -n 9 || fail '另一个部署任务正在进行，请稍后重试'
    fi
    choose_release
    if [[ "$adding" == yes ]]; then collect_settings; fi
    if [[ "$same" == no ]]; then get_installer; fi
    case "$mode" in
        check) note '预检完成，未安装软件、备份或重启服务'; return ;;
        upgrade)
            if [[ "$same" == no ]]; then upgrade_host; fi
            if [[ "$access" == auto ]]; then
                enable_public_panel
            else
                renew_existing_panel
            fi ;;
        install)
            if [[ -n "$agent" ]]; then
                [[ -z "$(package_state)" ]] || fail '软件包状态在下载期间发生变化'
                "./$app" install </dev/null
            else
                set -- wizard --port "${port:-8080}"
                if [[ -n "$access" ]]; then set -- "$@" --access "$access"; fi
                "./$app" "$@" </dev/null
            fi ;;
    esac
    if [[ "$adding" == yes ]]; then provision_service; fi
    save_command
}
main "$@"
GOSTC_PAYLOAD
expected='291725a709637c98ca97131fab3d3674b2d1975571524d04028dfd1f6397369f'
if command -v sha256sum >/dev/null; then
    printf '%s  deploy.sh\n' "$expected" | sha256sum --check --status -
else
    printf '%s  deploy.sh\n' "$expected" | shasum -a 256 -c -s -
fi || {
    echo 'GOSTC bootstrap checksum mismatch' >&2
    exit 1
}
bash ./deploy.sh "$@"
)
