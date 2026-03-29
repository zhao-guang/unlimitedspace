#!/bin/bash
# 谷歌网盘 (Google Drive) 驱动模块
# 使用 rclone 的 drive 后端

. /usr/lib/unlimitedspace/common.sh

# Google OAuth2 端点
GDRIVE_AUTH_URL="https://accounts.google.com/o/oauth2/v2/auth"
GDRIVE_TOKEN_URL="https://oauth2.googleapis.com/token"

# rclone 内置 Google Drive 客户端凭证（推荐用户创建自己的）
GDRIVE_DEFAULT_CLIENT_ID="202264815644.apps.googleusercontent.com"
GDRIVE_DEFAULT_CLIENT_SECRET="X4Z3ca8xfWDb1Voo-F9a7ZxJ"

# Google Drive OAuth2 权限范围
GDRIVE_SCOPE="https://www.googleapis.com/auth/drive"

# ============================================================
# 谷歌网盘账户管理
# ============================================================

# 生成 Google Drive OAuth2 授权 URL
gdrive_get_auth_url() {
    local client_id="${1:-$GDRIVE_DEFAULT_CLIENT_ID}"
    local redirect_uri="${2:-urn:ietf:wg:oauth:2.0:oob}"
    local state="${3:-unlimitedspace}"

    local scope_encoded
    scope_encoded=$(echo "$GDRIVE_SCOPE" | sed 's|:|%3A|g;s|/|%2F|g')

    echo "${GDRIVE_AUTH_URL}?client_id=${client_id}&redirect_uri=${redirect_uri}&response_type=code&scope=${scope_encoded}&access_type=offline&state=${state}&prompt=consent"
}

# 通过授权码添加 Google Drive 账户
gdrive_add_by_authcode() {
    local name="$1"
    local auth_code="$2"
    local client_id="${3:-$GDRIVE_DEFAULT_CLIENT_ID}"
    local client_secret="${4:-$GDRIVE_DEFAULT_CLIENT_SECRET}"
    local redirect_uri="${5:-urn:ietf:wg:oauth:2.0:oob}"

    if [ -z "$name" ] || [ -z "$auth_code" ]; then
        log_error "用法: gdrive_add_by_authcode <名称> <授权码> [client_id] [client_secret]"
        return 1
    fi

    # 验证名称格式
    if echo "$name" | grep -qE '[^a-zA-Z0-9_-]'; then
        log_error "账户名称只能包含字母、数字、下划线和连字符"
        return 1
    fi

    log_info "正在通过授权码获取 Google Drive Token..."

    # 使用授权码换取 tokens
    local response
    response=$(curl -s -X POST "$GDRIVE_TOKEN_URL" \
        -H "Content-Type: application/x-www-form-urlencoded" \
        --data-urlencode "client_id=${client_id}" \
        --data-urlencode "client_secret=${client_secret}" \
        --data-urlencode "grant_type=authorization_code" \
        --data-urlencode "code=${auth_code}" \
        --data-urlencode "redirect_uri=${redirect_uri}" \
        2>/dev/null)

    if [ -z "$response" ]; then
        log_error "获取 Token 失败：网络错误"
        return 1
    fi

    # 检查错误
    if echo "$response" | grep -q '"error"'; then
        local err_msg
        err_msg=$(json_get_value "$response" "error_description")
        log_error "获取 Token 失败: $err_msg"
        return 1
    fi

    local access_token refresh_token expires_in token_type
    access_token=$(json_get_value "$response" "access_token")
    refresh_token=$(json_get_value "$response" "refresh_token")
    expires_in=$(echo "$response" | grep -o '"expires_in":[0-9]*' | cut -d: -f2)
    token_type=$(json_get_value "$response" "token_type")

    if [ -z "$refresh_token" ]; then
        log_error "未获取到 refresh_token，请确保请求了 offline access"
        return 1
    fi

    # 计算过期时间
    local expiry
    expiry=$(date -u -d "+${expires_in} seconds" '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || \
             date -u -r $(($(date +%s) + expires_in)) '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || \
             echo "0001-01-01T00:00:00Z")

    # 构建 token JSON（rclone 格式）
    local token_json
    token_json="{\"access_token\":\"${access_token}\",\"token_type\":\"${token_type}\",\"refresh_token\":\"${refresh_token}\",\"expiry\":\"${expiry}\"}"

    log_info "正在写入 Google Drive 配置: $name"

    # 写入 rclone 配置
    write_remote_config "$name" \
        "type" "drive" \
        "client_id" "$client_id" \
        "client_secret" "$client_secret" \
        "scope" "drive" \
        "token" "$token_json"

    # 验证连接
    log_info "正在验证 Google Drive 连接..."
    if test_remote "$name" 20; then
        log_info "Google Drive 账户 '$name' 添加成功"
        return 0
    else
        log_error "Google Drive 连接验证失败"
        delete_remote "$name"
        return 1
    fi
}

# 通过服务账户 JSON 文件添加 Google Drive 账户
gdrive_add_by_service_account() {
    local name="$1"
    local sa_json_file="$2"

    if [ -z "$name" ] || [ -z "$sa_json_file" ]; then
        log_error "用法: gdrive_add_by_service_account <名称> <服务账户JSON文件路径>"
        return 1
    fi

    if [ ! -f "$sa_json_file" ]; then
        log_error "服务账户文件不存在: $sa_json_file"
        return 1
    fi

    # 复制服务账户文件到安全位置
    local dest_file="/etc/unlimitedspace/sa_${name}.json"
    cp "$sa_json_file" "$dest_file"
    chmod 600 "$dest_file"

    log_info "正在写入 Google Drive (服务账户) 配置: $name"

    write_remote_config "$name" \
        "type" "drive" \
        "scope" "drive" \
        "service_account_file" "$dest_file"

    # 验证连接
    if test_remote "$name" 20; then
        log_info "Google Drive 服务账户 '$name' 添加成功"
        return 0
    else
        log_error "Google Drive 连接验证失败"
        delete_remote "$name"
        rm -f "$dest_file"
        return 1
    fi
}

# 获取 Google Drive 账户信息
gdrive_get_info() {
    local name="$1"

    if ! remote_exists "$name"; then
        echo "{\"error\": \"远端不存在\"}"
        return 1
    fi

    local type
    type=$(get_remote_type "$name")

    if [ "$type" != "drive" ]; then
        echo "{\"error\": \"不是 Google Drive 类型\"}"
        return 1
    fi

    # 获取存储配额信息
    local about_info
    about_info=$(rclone --config "$RCLONE_CONFIG" about "${name}:" 2>/dev/null)

    local total used free
    total=$(echo "$about_info" | grep "^Total:" | awk '{print $2 $3}')
    used=$(echo "$about_info" | grep "^Used:" | awk '{print $2 $3}')
    free=$(echo "$about_info" | grep "^Free:" | awk '{print $2 $3}')

    cat <<EOF
{
    "name": "$name",
    "type": "drive",
    "display_name": "Google Drive",
    "total": "$total",
    "used": "$used",
    "free": "$free",
    "connected": true
}
EOF
}

# 列出 Google Drive 目录
gdrive_list() {
    local name="$1"
    local path="${2:-}"

    list_remote_dir "$name" "$path"
}

# 获取 Google Drive 文件分享链接
gdrive_get_share_url() {
    local name="$1"
    local file_path="$2"

    rclone --config "$RCLONE_CONFIG" link "${name}:${file_path}" 2>/dev/null
}

# 设置共享团队盘 (Shared Drive)
gdrive_set_team_drive() {
    local name="$1"
    local team_drive_id="$2"

    if ! remote_exists "$name"; then
        log_error "远端不存在: $name"
        return 1
    fi

    rclone --config "$RCLONE_CONFIG" config update "$name" \
        team_drive "$team_drive_id" \
        2>/dev/null
    log_info "已设置团队盘 ID: $team_drive_id"
}
