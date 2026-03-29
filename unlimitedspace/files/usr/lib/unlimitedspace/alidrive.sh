#!/bin/bash
# 阿里云盘 驱动模块
# 使用 rclone 的 alidrive 后端

. /usr/lib/unlimitedspace/common.sh

# 阿里云盘 OAuth2 端点
ALIDRIVE_AUTH_URL="https://openapi.aliyundrive.com/oauth/authorize"
ALIDRIVE_TOKEN_URL="https://openapi.aliyundrive.com/oauth/access_token"

# 阿里云盘开放平台默认应用参数（用户可替换为自己的）
# 注意：这里使用 rclone 内置的阿里云盘客户端凭证
ALIDRIVE_DEFAULT_CLIENT_ID="76917ccccd4441c39457a1a5c56d1f53"
ALIDRIVE_DEFAULT_CLIENT_SECRET="ALIYUN_DRIVE_CLIENT_SECRET_PLACEHOLDER"

# ============================================================
# 阿里云盘账户管理
# ============================================================

# 添加阿里云盘账户（通过 refresh_token 方式）
alidrive_add_by_token() {
    local name="$1"
    local refresh_token="$2"
    local client_id="${3:-$ALIDRIVE_DEFAULT_CLIENT_ID}"

    if [ -z "$name" ] || [ -z "$refresh_token" ]; then
        log_error "用法: alidrive_add_by_token <名称> <refresh_token> [client_id]"
        return 1
    fi

    # 验证名称格式
    if echo "$name" | grep -qE '[^a-zA-Z0-9_-]'; then
        log_error "账户名称只能包含字母、数字、下划线和连字符"
        return 1
    fi

    log_info "正在添加阿里云盘账户: $name"

    # 构建 token JSON（rclone alidrive 格式）
    local token_json
    token_json="{\"access_token\":\"\",\"token_type\":\"Bearer\",\"refresh_token\":\"${refresh_token}\",\"expiry\":\"0001-01-01T00:00:00Z\"}"

    # 写入 rclone 配置
    write_remote_config "$name" \
        "type" "alidrive" \
        "client_id" "$client_id" \
        "token" "$token_json"

    # 验证连接（刷新 token）
    log_info "正在验证阿里云盘连接..."
    if test_remote "$name" 20; then
        log_info "阿里云盘账户 '$name' 添加成功"
        return 0
    else
        log_error "阿里云盘连接验证失败，请检查 refresh_token 是否正确"
        delete_remote "$name"
        return 1
    fi
}

# 添加阿里云盘账户（通过 OAuth2 授权码方式）
alidrive_add_by_authcode() {
    local name="$1"
    local auth_code="$2"
    local client_id="${3:-$ALIDRIVE_DEFAULT_CLIENT_ID}"
    local client_secret="${4:-$ALIDRIVE_DEFAULT_CLIENT_SECRET}"
    local redirect_uri="${5:-urn:ietf:wg:oauth:2.0:oob}"

    if [ -z "$name" ] || [ -z "$auth_code" ]; then
        log_error "用法: alidrive_add_by_authcode <名称> <授权码> [client_id] [client_secret]"
        return 1
    fi

    log_info "正在通过授权码获取阿里云盘 Token..."

    # 使用授权码换取 access_token 和 refresh_token
    local response
    response=$(curl -s -X POST "$ALIDRIVE_TOKEN_URL" \
        -H "Content-Type: application/json" \
        -d "{
            \"client_id\": \"${client_id}\",
            \"client_secret\": \"${client_secret}\",
            \"grant_type\": \"authorization_code\",
            \"code\": \"${auth_code}\",
            \"redirect_uri\": \"${redirect_uri}\"
        }" 2>/dev/null)

    if [ -z "$response" ]; then
        log_error "获取 Token 失败：网络错误"
        return 1
    fi

    local refresh_token
    refresh_token=$(json_get_value "$response" "refresh_token")

    if [ -z "$refresh_token" ]; then
        log_error "获取 Token 失败，响应: $response"
        return 1
    fi

    alidrive_add_by_token "$name" "$refresh_token" "$client_id"
}

# 获取 OAuth2 授权 URL
alidrive_get_auth_url() {
    local client_id="${1:-$ALIDRIVE_DEFAULT_CLIENT_ID}"
    local redirect_uri="${2:-urn:ietf:wg:oauth:2.0:oob}"
    local state="${3:-unlimitedspace}"

    echo "${ALIDRIVE_AUTH_URL}?client_id=${client_id}&redirect_uri=${redirect_uri}&response_type=code&scope=user:base,file:all:read,file:all:write&state=${state}"
}

# 刷新阿里云盘 Token
alidrive_refresh_token() {
    local name="$1"

    if ! remote_exists "$name"; then
        log_error "远端不存在: $name"
        return 1
    fi

    log_info "正在刷新阿里云盘 Token: $name"
    # rclone 会在需要时自动刷新 token，这里强制触发一次连接
    rclone --config "$RCLONE_CONFIG" lsd "${name}:" >/dev/null 2>&1
    log_info "Token 刷新完成"
}

# 获取阿里云盘账户信息（JSON）
alidrive_get_info() {
    local name="$1"

    if ! remote_exists "$name"; then
        echo "{\"error\": \"远端不存在\"}"
        return 1
    fi

    local type
    type=$(get_remote_type "$name")

    if [ "$type" != "alidrive" ]; then
        echo "{\"error\": \"不是阿里云盘类型\"}"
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
    "type": "alidrive",
    "display_name": "阿里云盘",
    "total": "$total",
    "used": "$used",
    "free": "$free",
    "connected": true
}
EOF
}

# 列出阿里云盘目录
alidrive_list() {
    local name="$1"
    local path="${2:-}"

    list_remote_dir "$name" "$path"
}

# 获取阿里云盘下载链接
alidrive_get_download_url() {
    local name="$1"
    local file_path="$2"

    rclone --config "$RCLONE_CONFIG" link "${name}:${file_path}" 2>/dev/null
}
