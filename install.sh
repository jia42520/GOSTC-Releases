#!/bin/sh
# Public Debian bootstrap. The release tag and both hashes travel with this file.
set -eu
umask 077
PATH=/usr/sbin:/usr/bin:/sbin:/bin
export PATH
unset CDPATH
tag=v2.0.11-6b.20261231-16
sha_amd64=944bd924cb9df6b0930ccaa8b8e8c04037aefff105856026273f9694c0838514
sha_arm64=eb3eae8c923850dde93668e8721de45d65c9ba42aa83a850b355e9a5d29fcc57
base="https://github.com/jia42520/GOSTC-Releases/releases/download/$tag"

fail() { printf '%s\n' "$*" >&2; exit 1; }
usage() {
    echo '用法：sudo sh install.sh [--online | --offline] [--port 8080] [--access auto|local|IP] [--check]'
    echo '在线识别公网 IP 并申请受信任证书，需 TCP 80 或 443 入站。--offline 默认仅本机，也可以显式指定 IP。'
    echo '默认优先使用脚本目录内的完整离线包，找不到时从 GitHub 公开下载。'
    echo '--offline 只使用本地安装包，缺少系统依赖时停止，不调用 APT。'
    echo '--check 仅校验程序和系统，不安装软件、启动服务或更改配置。'
}

fetch() {
    printf '从公开发行版 %s 下载 %s\n' "$tag" "$app"
    if command -v curl >/dev/null 2>&1; then
        curl -qfsSL --proto '=https' --proto-redir '=https' --connect-timeout 20 \
            --max-time 900 --retry 3 --max-filesize 268435456 -o "$tmp/$app" "$base/$app"
    elif command -v wget >/dev/null 2>&1; then
        HOME="$tmp" wget --no-config --no-hsts --https-only --timeout=30 --tries=3 \
            -q -O "$tmp/$app" "$base/$app"
    else
        fail '在线安装需要 curl 或 wget。请安装 curl 和 ca-certificates，或使用离线包。'
    fi
}

main() {
    mode=auto
    check=0
    port=''
    access=''
    while [ "$#" -gt 0 ]; do
        case "$1" in
            -h|--help) usage; exit 0 ;;
            --online|--offline)
                [ "$mode" = auto ] || fail '只能选择一种下载方式'
                mode=$1 ;;
            --check) check=1 ;;
            --access)
                [ "$#" -ge 2 ] && [ -z "$access" ] || fail '请指定一次访问方式'
                shift
                case "$1" in auto|local) ;; ''|*[!0-9a-fA-F:.]*) fail '请指定 auto、local 或 IP 地址' ;; esac
                access=$1 ;;
            --port)
                [ "$#" -ge 2 ] && [ -z "$port" ] || fail '请指定一个端口'
                shift
                case "$1" in ''|*[!0-9]*) fail '端口必须为整数' ;; esac
                [ "$1" -ge 1024 ] && [ "$1" -le 65535 ] || fail '端口范围为 1024 到 65535'
                port=$1 ;;
            *) usage >&2; fail "不支持的参数 $1" ;;
        esac
        shift
    done
    if [ "$mode" = --offline ]; then
        [ "$access" != auto ] || fail '离线模式不查询公网 IP，请使用 local 或指定 IP'
        access=${access:-local}
        export GOSTC_WIZARD_OFFLINE=1
    fi
    [ -f /etc/os-release ] || fail '请在 Debian 13 主机上运行'
    . /etc/os-release
    [ "${ID:-}" = debian ] && [ "${VERSION_ID:-}" = 13 ] || fail '仅支持 Debian 13'
    [ "$check" = 1 ] || [ "$(id -u)" = 0 ] || fail '请使用 sudo sh install.sh 或以 root 身份运行'
    [ -d /run/systemd/system ] || fail '需要正在运行 systemd 的主机'
    arch=$(dpkg --print-architecture)
    case "$arch" in
        amd64) expected=$sha_amd64 ;;
        arm64) expected=$sha_arm64 ;;
        *) fail "不支持的架构 $arch" ;;
    esac
    if [ "$check" = 0 ] && [ ! -f /etc/gostc/wizard.pending ] &&
        { [ -e /var/lib/gostc-panel ] || [ -L /var/lib/gostc-panel ] || [ -e /etc/gostc ] ||
          [ -L /etc/gostc ] || [ -e /usr/lib/gostc ] || [ -L /usr/lib/gostc ]; }; then
        fail '检测到已有安装，未改动原配置。请使用 sudo gostcctl doctor 检查现有服务。'
    fi

    app="gostc-debian13-$arch"
    printf '\n[1/3] 校验 Debian 13 %s 安装程序\n' "$arch"
    tmp=$(mktemp -d /var/tmp/gostc-verify.XXXXXXXX)
    trap 'rm -rf -- "$tmp"' EXIT
    trap 'exit 1' HUP INT TERM
    # Piped input always uses the pinned network release. Never inspect $PWD in that case.
    if [ "$mode" != --online ] && [ -f "$0" ]; then
        cd "$(dirname -- "$0")"
        if [ ! -e "$app" ] && [ ! -e "$app.sha256" ] && [ -d "release/debian13/$arch" ]; then
            cd "release/debian13/$arch"
        fi
        if [ -e "$app" ] || [ -e "$app.sha256" ]; then
            [ -f "$app" ] && [ ! -L "$app" ] && [ -f "$app.sha256" ] && [ ! -L "$app.sha256" ] ||
                fail "离线文件不完整，请检查 $app 与 .sha256 文件"
            recorded=$(awk -v app="$app" 'NF==2 && $2==app { print $1 }' "$app.sha256")
            [ "$recorded" = "$expected" ] || fail '离线校验值与此脚本不匹配，请使用同一构建的脚本和安装包'
            cp -- "$app" "$tmp/$app"
        fi
    fi
    if [ ! -f "$tmp/$app" ]; then
        [ "$mode" != --offline ] || fail "缺少 $app 离线文件"
        fetch || fail '下载失败，未运行安装器。请检查网络及 CA 证书，或使用离线包。'
    fi
    cd "$tmp"
    printf '%s  %s\n' "$expected" "$app" | sha256sum -c - || fail 'SHA-256 校验失败，未运行安装器。'
    chmod 700 "$app"
    if [ "$check" = 1 ]; then
        "./$app" check
        return
    fi
    "./$app" --help | grep -q ' wizard ' || fail '请使用带有 wizard 命令的新版安装包'

    printf '\n[2/3] 检查系统依赖\n'
    missing=''
    for package in systemd ca-certificates util-linux procps; do
        if [ "$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || true)" != installed ]; then
            missing="$missing $package"
        fi
    done
    if [ -n "$missing" ]; then
        if [ "$mode" = --offline ]; then
            fail "离线安装需要先安装或配置以下系统包：$missing。请补齐依赖后重试。"
        fi
        echo "正在安装缺少的依赖$missing"
        apt-get update
        # All package names come from the fixed list above.
        DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove --no-install-recommends $missing
    else
        echo '系统依赖已安装，跳过 APT。'
    fi

    printf '\n[3/3] 安装程序并启动浏览器向导\n'
    set --
    if [ -n "$port" ]; then set -- --port "$port"; fi
    if [ -n "$access" ]; then set -- "$@" --access "$access"; fi
    "./$app" wizard "$@"
}

main "$@"
