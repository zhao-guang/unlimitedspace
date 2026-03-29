#!/bin/bash
# WebDAV 服务管理模块

. /usr/lib/unlimitedspace/common.sh

PIDFILE="/var/run/unlimitedspace.pid"
LOGFILE="/var/log/unlimitedspace/service.log"

# ============================================================
# WebDAV 服务控制
# ============================================================

# 启动 WebDAV 服务
webdav_start() {
    if is_webdav_running; then
        log_warn "WebDAV 服务已在运行 (PID: $(get_webdav_pid))"
        return 0
    fi

    local webdav_port webdav_path webdav_user webdav_password
    local webdav_read_only log_level cache_dir vfs_cache_mode

    webdav_port=$(us_config_get settings webdav_port 8088)
    webdav_path=$(us_config_get settings webdav_path /webdav)
    webdav_user=$(us_config_get settings webdav_user admin)
    webdav_password=$(us_config_get settings webdav_password password)
    webdav_read_only=$(us_config_get settings webdav_read_only 0)
    log_level=$(us_config_get settings log_level ERROR)
    cache_dir=$(us_config_get settings cache_dir /tmp/unlimitedspace/cache)
    vfs_cache_mode=$(us_config_get settings vfs_cache_mode minimal)

    # 检查端口占用
    if port_in_use "$webdav_port"; then
        log_error "端口 $webdav_port 已被占用，请更换端口"
        return 1
    fi

    # 创建目录
    mkdir -p "$cache_dir"
    mkdir -p /var/log/unlimitedspace

    # 检查是否有配置的远端
    local remotes
    remotes=$(get_remotes)

    # 构建 rclone 参数
    local args=()
    args+=(serve webdav)
    args+=(--config "$RCLONE_CONFIG")
    args+=(--addr ":${webdav_port}")
    args+=(--baseurl "$webdav_path")
    args+=(--user "$webdav_user")
    args+=(--pass "$webdav_password")
    args+=(--vfs-cache-mode "$vfs_cache_mode")
    args+=(--cache-dir "$cache_dir")
    args+=(--log-level "$log_level")
    args+=(--log-file "$LOGFILE")
    args+=(--dir-cache-time "5m")
    args+=(--poll-interval "15s")
    args+=(--transfers 4)
    args+=(--checkers 8)
    args+=(--no-modtime)

    [ "$webdav_read_only" = "1" ] && args+=(--read-only)

    # 根目录：显示所有远端
    args+=(":")

    log_info "正在启动 WebDAV 服务，端口: $webdav_port"

    # 后台启动
    rclone "${args[@]}" &
    local pid=$!

    # 等待启动
    sleep 2

    if kill -0 "$pid" 2>/dev/null; then
        echo "$pid" > "$PIDFILE"
        log_info "WebDAV 服务已启动 (PID: $pid)"
        log_info "访问地址: http://localhost:${webdav_port}${webdav_path}"
        return 0
    else
        log_error "WebDAV 服务启动失败，请检查日志: $LOGFILE"
        return 1
    fi
}

# 停止 WebDAV 服务
webdav_stop() {
    local pid
    pid=$(get_webdav_pid)

    if [ -z "$pid" ]; then
        log_warn "WebDAV 服务未运行"
        rm -f "$PIDFILE"
        return 0
    fi

    log_info "正在停止 WebDAV 服务 (PID: $pid)..."
    kill "$pid" 2>/dev/null

    # 等待进程退出
    local count=0
    while kill -0 "$pid" 2>/dev/null && [ $count -lt 10 ]; do
        sleep 1
        count=$((count + 1))
    done

    if kill -0 "$pid" 2>/dev/null; then
        log_warn "进程未正常退出，强制终止..."
        kill -9 "$pid" 2>/dev/null
    fi

    rm -f "$PIDFILE"
    log_info "WebDAV 服务已停止"
    return 0
}

# 重启 WebDAV 服务
webdav_restart() {
    webdav_stop
    sleep 1
    webdav_start
}

# 获取服务状态（JSON 格式）
webdav_status() {
    get_service_status
}

# ============================================================
# WebDAV 配置管理
# ============================================================

# 更新 WebDAV 配置
webdav_configure() {
    local port="${1}"
    local path="${2}"
    local user="${3}"
    local password="${4}"
    local read_only="${5:-0}"

    [ -n "$port" ] && us_config_set settings webdav_port "$port"
    [ -n "$path" ] && us_config_set settings webdav_path "$path"
    [ -n "$user" ] && us_config_set settings webdav_user "$user"
    [ -n "$password" ] && us_config_set settings webdav_password "$password"
    us_config_set settings webdav_read_only "$read_only"

    log_info "WebDAV 配置已更新"
}

# 获取 WebDAV 访问 URL 列表
webdav_get_urls() {
    get_webdav_urls
}

# ============================================================
# 日志管理
# ============================================================

# 获取最新日志内容
webdav_get_logs() {
    local lines="${1:-100}"
    if [ -f "$LOGFILE" ]; then
        tail -n "$lines" "$LOGFILE"
    else
        echo "暂无日志"
    fi
}

# 清空日志
webdav_clear_logs() {
    if [ -f "$LOGFILE" ]; then
        > "$LOGFILE"
        log_info "日志已清空"
    fi
}

# ============================================================
# 诊断工具
# ============================================================

# 检查所有远端连接状态（JSON）
webdav_check_remotes() {
    local remotes
    remotes=$(get_remotes)

    echo "["
    local first=1
    while IFS= read -r remote; do
        [ -z "$remote" ] && continue

        local type status
        type=$(get_remote_type "$remote")

        if test_remote "$remote" 10; then
            status="connected"
        else
            status="error"
        fi

        [ "$first" = "1" ] && first=0 || echo ","
        cat <<EOF
    {
        "name": "$remote",
        "type": "$type",
        "status": "$status"
    }
EOF
    done <<< "$remotes"
    echo "]"
}

# 系统诊断报告
webdav_diagnose() {
    echo "=== UnlimitedSpace 诊断报告 ==="
    echo "时间: $(date)"
    echo ""
    echo "--- rclone 版本 ---"
    rclone --version 2>/dev/null || echo "rclone 未安装"
    echo ""
    echo "--- 服务状态 ---"
    webdav_status
    echo ""
    echo "--- 已配置远端 ---"
    get_remotes
    echo ""
    echo "--- 网络接口 ---"
    get_local_ips
    echo ""
    echo "--- 磁盘空间 ---"
    df -h /tmp 2>/dev/null
    echo ""
    echo "--- 最近日志 (20行) ---"
    webdav_get_logs 20
}
