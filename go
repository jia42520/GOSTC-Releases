#!/bin/bash
# GOSTC Debian 13 - https://github.com/jia42520/GOSTC-Releases
(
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
set -euo pipefail
umask 077
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
unset CDPATH TAR_OPTIONS BASH_ENV ENV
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
old=''
tag=''
fail() { printf 'GOSTC · %s\n' "$*" >&2; exit 1; }
note() { printf 'GOSTC · %s\n' "$*" >&2; }
exists() { [[ -e "$1" || -L "$1" ]]; }
running() { [[ " $active " == *" $1 "* ]]; }

usage() {
    cat <<'HELP'
GOSTC 6B / Debian 13 / amd64、arm64
  bash go [install] [--port 8080]   全新安装或继续本机向导
  bash go check                     校验最新稳定版和系统依赖
  bash go upgrade                   仅升级已有 gostc-6b 软件包
  sudo gostc-update                 后续升级本机，预检用 --check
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

get_installer() {
    local base="$releases/download/$tag" expected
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
    printf '%s  %s\n' "$expected" "$app" | sha256sum --check --status - ||
        fail '安装器 SHA-256 校验失败，未执行'
    chmod 700 "$app"
    [[ "$(./"$app" version)" == "GOSTC 6B / $target / $arch" ]] ||
        fail '安装器报告的版本或架构与发行标签不符'
    note "安装器 SHA-256 已验证 $expected"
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
            [[ "$version" == "$target" && ( -z "$old" || "$old" == "$version" ) ]] ||
                fail '续装版本与安装记录不一致'
            note "继续原版本 $tag 的向导，端口 $port"
            return
        elif [[ "$mode" == install ]]; then
            [[ -z "$old" ]] || fail '已安装，请用 upgrade 升级。原配置未改动'
            for dir in /etc/gostc /usr/lib/gostc /var/lib/gostc-{panel,node,client}; do
                if exists "$dir"; then fail "检测到 $dir，请先检查原有安装"; fi
            done
        else
            [[ -n "$old" ]] || fail '未找到已安装的 gostc-6b，不能升级。全新部署请使用 install'
        fi
    fi
    fetch "$releases/latest" latest 1048576 45
    version_from_tag
    note "GitHub 最新稳定版 $tag"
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
            note '已是最新稳定版，无需下载程序、备份或重启服务'
            save_command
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

upgrade_host() {
    inspect_host
    take_snapshot
    # dpkg reports edited conffiles too. Verify their pre-upgrade content separately.
    sha256sum /etc/gostc/{panel,node,client}.env >settings.sha256
    local secret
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
    if [[ "$phase" == stopping ]]; then
        note '升级在替换程序前中断，正在恢复原服务'
        rm -f -- "$snapshot/state.tar.part"
        for role in "${roles[@]}"; do
            if running "$role"; then
                systemctl start "gostc-$role.service" && systemctl is-active --quiet "gostc-$role.service" || restored=no
            fi
        done
        if [[ "$restored" == yes ]]; then rm -f -- "$backups/upgrade.pending"; else note '请检查 gostcctl doctor'; fi
    elif [[ "$phase" == installing || "$phase" == starting ]]; then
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

main() {
    mode=install
    if [[ "${0##*/}" == gostc-update ]]; then mode=upgrade; fi
    case "${1:-}" in
        -h|--help|help) usage; return ;;
        install|upgrade|check) mode=$1; shift ;;
        --check) mode=check; shift ;;
    esac
    if [[ "$mode" == install && $# == 2 && "$1" == --port ]]; then
        port=$2
        if [[ ! "$port" =~ ^[1-9][0-9]{3,4}$ ]] || (( port < 1024 || port > 65535 )); then
            fail '请选择 1024 到 65535 的端口'
        fi
        shift 2
    fi
    if (( $# )); then usage >&2; fail '参数错误。仅新装或续装时可指定端口'; fi
    if [[ ! -f /etc/os-release ]] || ! grep -Eq '^ID="?debian"?$' /etc/os-release ||
       ! grep -Eq '^VERSION_ID="?13"?$' /etc/os-release; then
        fail '仅支持 Debian 13'
    fi
    [[ -d /run/systemd/system ]] || fail '需要运行 systemd 的 Debian 13 主机'
    command -v curl >/dev/null || fail '请先安装 curl 和 ca-certificates'
    arch=$(dpkg --print-architecture)
    case "$arch" in amd64|arm64) ;; *) fail "暂不支持 $arch 架构" ;; esac
    app="gostc-debian13-$arch"
    if [[ "$mode" != check ]]; then
        [[ "$(id -u)" == 0 ]] || fail '请以 root 身份执行安装或升级'
        exec 9>/run/gostc-online.lock
        flock -n 9 || fail '另一个部署任务正在进行，请稍后重试'
    fi
    self=$(readlink -f -- "$0")
    [[ -f "$self" ]] || fail '请通过正式入口或保存后的脚本运行'
    trap cleanup EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
    tmp=$(mktemp -d /var/tmp/gostc-online.XXXXXXXX)
    cd "$tmp"
    choose_release
    get_installer
    case "$mode" in
        check) note '预检完成，未安装软件、备份或重启服务'; return ;;
        upgrade) upgrade_host ;;
        install)
            "./$app" wizard --port "${port:-8080}" </dev/null ;;
    esac
    save_command
}
main "$@"
GOSTC_PAYLOAD
printf '%s  deploy.sh\n' '24cc2629cccb386f8b2747c39ea62f31d3e04681891b86ecd3e3071561f0081a' | sha256sum --check --status - || {
    echo 'GOSTC bootstrap checksum mismatch' >&2
    exit 1
}
bash ./deploy.sh "$@"
)
