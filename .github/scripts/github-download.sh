# 默认按顺序尝试。修改列表后运行 sync_download_helpers.py 更新三个独立脚本。
if [ -z "${GITHUB_PROXIES+x}" ]; then
    GITHUB_PROXIES='https://gh-proxy.com
https://fastly.jsdelivr.net
https://gh.acmsz.top
https://gh.jjj.gv.uy
https://cdn.jsdelivr.net
https://github.chenc.dev'
fi
export GITHUB_PROXIES

# 部分代理会改写脚本中的 GitHub 链接，因此在运行时拼接原始地址。
GITHUB_HTTPS='https://'

download_file() {
    local url="$1" output="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -fSL --compressed --connect-timeout 8 --max-time 900 --speed-limit 1024 --speed-time 30 -o "$output" "$url"
    elif command -v wget >/dev/null 2>&1; then
        if command -v timeout >/dev/null 2>&1; then
            timeout 900 wget --timeout=20 --tries=1 -O "$output" "$url"
        else
            wget --timeout=20 --tries=1 -O "$output" "$url"
        fi
    else
        echo "❌ 需要 curl 或 wget。" >&2
        return 1
    fi
}

proxy_url() {
    local proxy="${1%/}" url="$2" owner repo ref path
    case "$proxy" in
        http://*|https://*) ;;
        *) proxy="https://$proxy" ;;
    esac
    case "$proxy" in
        https://fastly.jsdelivr.net|https://cdn.jsdelivr.net)
            # jsDelivr 仅支持仓库文件，不能代理 GitHub API、ZIP 或 Release。
            local raw_base="${GITHUB_HTTPS}raw.githubusercontent.com/"
            [[ "$url" == "$raw_base"* ]] || return 1
            IFS=/ read -r owner repo ref path <<< "${url#"$raw_base"}"
            printf '%s/gh/%s/%s@%s/%s\n' "$proxy" "$owner" "$repo" "$ref" "$path"
            ;;
        *) printf '%s/%s\n' "$proxy" "$url" ;;
    esac
}

smart_download() {
    local url="$1" output="$2" validator="$3" proxy source
    local proxies=() sources=()
    if [ -n "${GITHUB_PROXY+x}" ]; then
        # 保留单代理覆盖行为；显式空值表示只使用直连。
        if [ -n "$GITHUB_PROXY" ]; then proxies=("$GITHUB_PROXY"); fi
    else
        read -r -a proxies <<< "${GITHUB_PROXIES//$'\n'/ }"
    fi
    for proxy in "${proxies[@]:-}"; do
        [ -n "$proxy" ] || continue
        if source=$(proxy_url "$proxy" "$url"); then
            sources+=("$source")
            # 兼容原有单代理设置使用的不带协议前缀的 GitHub 地址。
            if [ -n "${GITHUB_PROXY+x}" ] && [[ "$source" == */"$url" ]]; then
                sources+=("${source%"$url"}${url#https://}")
            fi
        fi
    done
    sources+=("$url")
    for source in "${sources[@]}"; do
        rm -f -- "$output"
        echo "🔗 尝试下载：$source"
        if download_file "$source" "$output" && [ -s "$output" ] && "$validator" "$output"; then
            echo "✅ 下载并校验成功：$source"
            return 0
        fi
        echo "⚠️ 下载或校验失败：$source" >&2
    done
    rm -f -- "$output"
    return 1
}
