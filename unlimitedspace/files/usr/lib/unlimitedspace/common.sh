#!/bin/bash
# UnlimitedSpace 公共函数库
# 被其他脚本 source 引用

RCLONE_CONFIG="${RCLONE_CONFIG:-/etc/unlimitedspace/rclone.conf}"
LOG_FILE="${LOG_FILE:-/var/log/unlimitedspace/service.log}"
LOCK_FILE="/var/lock/unlimitedspace.lock"

# ============================================================
# 日志函数
# ============================================================

log_msg() {
    local level="$1"
    local msg="$2"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $msg" >> "$LOG_FILE" 2>/dev/null
    echo "[$level] $msg" >&2
}

log_info()  { log_msg "INFO"  "$1"; }
log_warn()  { log_msg "WARN"  "$1"; }
log_error() { log_msg "ERROR" "$1"; }
log_debug() { log_msg "DEBUG" "$1"; }

# ============================================================
# UCI 配置读取
# ============================================================

us_config_get() {
    local section="$1"
    local option="$2"
    local default="$3"
    local value
    value=$(uci -q get "unlimitedspace.${section}.${option}" 2>/dev/null)
    echo "${value:-$default}"
}

us_config_set() {
    local section="$1"
    local option="$2"
    local value="$3"
    uci -q set "unlimitedspace.${section}.${option}=${value}"
    uci commit unlimitedspace
}

# ============================================================
# rclone 操作封装
# ============================================================

# 获取所有已配置的远端列表
get_remotes() {
    rclone --config "$RCLONE_CONFIG" listremotes 2>/dev/null | sed 's/:$//'
}

# 检查指定远端是否存在
remote_exists() {
    local name="$1"
    get_remotes | grep -q "^${name}$"
}

# 获取远端类型
get_remote_type() {
    local name="$1"
    rclone --config "$RCLONE_CONFIG" config show "$name" 2>/dev/null | \
        grep '^type' | awk '{print $3}'
}

# 获取远端配置某个字段
get_remote_option() {
    local name="$1"
    local option="$2"
    rclone --config "$RCLONE_CONFIG" config show "$name" 2>/dev/null | \
        grep "^${option}" | awk '{print $3}'
}

# 删除远端配置
delete_remote() {
    local name="$1"
    if remote_exists "$name"; then
        rclone --config "$RCLONE_CONFIG" config delete "$name" 2>/dev/null
        log_info "已删除远端: $name"
        return 0
    else
        log_warn "远端不存在: $name"
        return 1
    fi
}

# 测试远端连接
test_remote() {
    local name="$1"
    local timeout="${2:-15}"
    if rclone --config "$RCLONE_CONFIG" \
        --contimeout "${timeout}s" \
        --timeout "${timeout}s" \
        lsd "${name}:" >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

# 列出远端目录内容（JSON 格式）
list_remote_dir() {
    local remote="$1"
    local path="$2"
    local full_path="${remote}:${path}"

    rclone --config "$RCLONE_CONFIG" lsjson "$full_path" 2>/dev/null
}

# 获取远端磁盘使用情况
get_remote_usage() {
    local name="$1"
    rclone --config "$RCLONE_CONFIG" about "${name}:" 2>/dev/null
}

# ============================================================
# rclone.conf 直接操作
# ============================================================

# 写入远端配置段
write_remote_config() {
    local name="$1"
    shift
    # 先删除旧配置（如果存在）
    delete_remote "$name" 2>/dev/null

    # 使用临时文件安全写入
    local tmpfile
    tmpfile=$(mktemp /tmp/rclone_add.XXXXXX)

    echo "[$name]" > "$tmpfile"
    # 逐对解析 key=value 参数
    while [ $# -ge 2 ]; do
        echo "$1 = $2" >> "$tmpfile"
        shift 2
    done

    # 追加到 rclone.conf
    echo "" >> "$RCLONE_CONFIG"
    cat "$tmpfile" >> "$RCLONE_CONFIG"
    rm -f "$tmpfile"

    log_info "已写入远端配置: $name"
}

# 更新 rclone.conf 中某个远端的 token
update_remote_token() {
    local name="$1"
    local token="$2"

    if ! remote_exists "$name"; then
        log_error "远端不存在: $name"
        return 1
    fi

    # 使用 rclone config update 命令更新 token
    rclone --config "$RCLONE_CONFIG" config update "$name" token "$token" 2>/dev/null
    log_info "已更新远端 token: $name"
}

# ============================================================
# 进程/服务管理
# ============================================================

# 获取 WebDAV 服务的 PID
get_webdav_pid() {
    local pidfile="/var/run/unlimitedspace.pid"
    if [ -f "$pidfile" ]; then
        local pid
        pid=$(cat "$pidfile")
        if kill -0 "$pid" 2>/dev/null; then
            echo "$pid"
            return 0
        fi
    fi
    # 备选：通过进程名查找
    pgrep -f "rclone serve webdav" 2>/dev/null | head -1
}

# 检查 WebDAV 服务是否运行
is_webdav_running() {
    local pid
    pid=$(get_webdav_pid)
    [ -n "$pid" ] && return 0
    return 1
}

# 获取服务状态信息（JSON）
get_service_status() {
    local enabled webdav_port webdav_path
    enabled=$(us_config_get settings enabled 0)
    webdav_port=$(us_config_get settings webdav_port 8088)
    webdav_path=$(us_config_get settings webdav_path /webdav)

    local running="false"
    local pid=""
    if is_webdav_running; then
        running="true"
        pid=$(get_webdav_pid)
    fi

    local remote_count
    remote_count=$(get_remotes | wc -l | tr -d ' ')
    [ -z "$(get_remotes)" ] && remote_count=0

    cat <<EOF
{
    "enabled": $([ "$enabled" = "1" ] && echo true || echo false),
    "running": $running,
    "pid": "${pid}",
    "port": $webdav_port,
    "path": "$webdav_path",
    "remote_count": $remote_count,
    "rclone_version": "$(rclone --version 2>/dev/null | head -1 | awk '{print $2}')"
}
EOF
}

# ============================================================
# 网络工具
# ============================================================

# 检查端口是否被占用
port_in_use() {
    local port="$1"
    netstat -tlnp 2>/dev/null | grep -q ":${port} " || \
    ss -tlnp 2>/dev/null | grep -q ":${port} "
}

# 获取本机 IP 地址列表
get_local_ips() {
    ip -4 addr show 2>/dev/null | grep 'inet ' | awk '{print $2}' | cut -d/ -f1 | \
        grep -v '127.0.0.1'
}

# 获取外部访问 URL
get_webdav_urls() {
    local port
    port=$(us_config_get settings webdav_port 8088)
    local path
    path=$(us_config_get settings webdav_path /webdav)

    get_local_ips | while read -r ip; do
        echo "http://${ip}:${port}${path}"
    done
}

# ============================================================
# 互斥锁
# ============================================================

acquire_lock() {
    local lockfile="$LOCK_FILE"
    local timeout="${1:-30}"
    local count=0
    while [ -f "$lockfile" ] && [ $count -lt $timeout ]; do
        sleep 1
        count=$((count + 1))
    done
    if [ -f "$lockfile" ]; then
        log_error "无法获取锁: $lockfile"
        return 1
    fi
    echo $$ > "$lockfile"
    return 0
}

release_lock() {
    rm -f "$LOCK_FILE"
}

# ============================================================
# JSON 工具（轻量级，不依赖 jq）
# ============================================================

json_escape() {
    local str="$1"
    str="${str//\\/\\\\}"
    str="${str//\"/\\\"}"
    str="${str//	/\\t}"
    str="${str//$'\n'/\\n}"
    echo "$str"
}

json_get_value() {
    local json="$1"
    local key="$2"
    echo "$json" | grep -o "\"${key}\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" | \
        sed "s/\"${key}\"[[:space:]]*:[[:space:]]*\"//;s/\"$//"
}
