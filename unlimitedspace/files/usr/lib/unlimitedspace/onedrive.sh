#!/bin/bash
# 微软 OneDrive 驱动模块
# 使用 rclone 的 onedrive 后端

. /usr/lib/unlimitedspace/common.sh

# Microsoft OAuth2 端点
ONEDRIVE_AUTH_URL="https://login.microsoftonline.com/common/oauth2/v2.0/authorize"
ONEDRIVE_TOKEN_URL="https://login.microsoftonline.com/common/oauth2/v2.0/token"

# rclone 内置 OneDrive 客户端凭证
ONEDRIVE_DEFAULT_CLIENT_ID="b15665d9-eda6-4092-8539-2f9e1d0e5d42"
ONEDRIVE_DEFAULT_CLIENT_SECRET="ONEDRIVE_CLIENT_SECRET_PLACEHOLDER"

# Microsoft Graph API 权限范围
ONEDRIVE_SCOPE="Files.ReadWrite offline_access"

# ============================================================
# OneDrive 账户管理
# ============================================================

# 生成 OneDrive OAuth2 授权 URL
onedrive_get_auth_url() {
    local client_id="${1:-$ONEDRIVE_DEFAULT_CLIENT_ID}"
    local redirect_uri="${2:-https://login.microsoftonline.com/common/oauth2/nativeclient}"
    local state="${3:-unlimitedspace}"

    local scope_encoded
    scope_encoded=$(echo "$ONEDRIVE_SCOPE" | sed 's| |%20|g')

    echo "${ONEDRIVE_AUTH_URL}?client_id=${client_id}&redirect_uri=${redirect_uri}&response_type=code&scope=${scope_encoded}&state=${state}&response_mode=query"
}

# 通过授权码添加 OneDrive 账户
onedrive_add_by_authcode() {
    local name="$1"
    local auth_code="$2"
    local client_id="${3:-$ONEDRIVE_DEFAULT_CLIENT_ID}"
    local client_secret="${4:-$ONEDRIVE_DEFAULT_CLIENT_SECRET}"
    local redirect_uri="${5:-https://login.microsoftonline.com/common/oauth2/nativeclient}"
    local drive_type="${6:-personal}"   # personal / business / sharepoint

    if [ -z "$name" ] || [ -z "$auth_code" ]; then
        log_error "用法: onedrive_add_by_authcode <名称> <授权码> [client_id] [client_secret] [redirect_uri] [drive_type]"
        return 1
    fi

    # 验证名称格式
    if echo "$name" | grep -qE '[^a-zA-Z0-9_-]'; then
        log_error "账户名称只能包含字母、数字、下划线和连字符"
        return 1
    fi

    log_info "正在通过授权码获取 OneDrive Token..."

    # 使用授权码换取 tokens
    local response
    response=$(curl -s -X POST "$ONEDRIVE_TOKEN_URL" \
        -H "Content-Type: application/x-www-form-urlencoded" \
        --data-urlencode "client_id=${client_id}" \
        --data-urlencode "client_secret=${client_secret}" \
        --data-urlencode "grant_type=authorization_code" \
        --data-urlencode "code=${auth_code}" \
        --data-urlencode "redirect_uri=${redirect_uri}" \
        --data-urlencode "scope=${ONEDRIVE_SCOPE}" \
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
        log_error "未获取到 refresh_token"
        return 1
    fi

    # 计算过期时间
    local expiry
    expiry=$(date -u -d "+${expires_in} seconds" '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || \
             date -u -r $(($(date +%s) + expires_in)) '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || \
             echo "0001-01-01T00:00:00Z")

    # 构建 token JSON
    local token_json
    token_json="{\"access_token\":\"${access_token}\",\"token_type\":\"${token_type}\",\"refresh_token\":\"${refresh_token}\",\"expiry\":\"${expiry}\"}"

    # 获取 Drive ID
    log_info "正在获取 OneDrive Drive ID..."
    local drive_id
    drive_id=$(onedrive_get_drive_id "$access_token" "$drive_type")

    if [ -z "$drive_id" ] && [ "$drive_type" = "personal" ]; then
        log_warn "无法获取 Drive ID，将使用默认配置"
        drive_id=""
    fi

    log_info "正在写入 OneDrive 配置: $name"

    # 写入 rclone 配置
    if [ -n "$drive_id" ]; then
        write_remote_config "$name" \
            "type" "onedrive" \
            "client_id" "$client_id" \
            "client_secret" "$client_secret" \
            "token" "$token_json" \
            "drive_id" "$drive_id" \
            "drive_type" "$drive_type"
    else
        write_remote_config "$name" \
            "type" "onedrive" \
            "client_id" "$client_id" \
            "client_secret" "$client_secret" \
            "token" "$token_json" \
            "drive_type" "$drive_type"
    fi

    # 验证连接
    log_info "正在验证 OneDrive 连接..."
    if test_remote "$name" 25; then
        log_info "OneDrive 账户 '$name' 添加成功"
        return 0
    else
        log_error "OneDrive 连接验证失败"
        delete_remote "$name"
        return 1
    fi
}

# 通过 Microsoft Graph API 获取 Drive ID
onedrive_get_drive_id() {
    local access_token="$1"
    local drive_type="${2:-personal}"

    local api_url
    if [ "$drive_type" = "personal" ]; then
        api_url="https://graph.microsoft.com/v1.0/me/drive"
    else
        api_url="https://graph.microsoft.com/v1.0/me/drives"
    fi

    local response
    response=$(curl -s -H "Authorization: Bearer ${access_token}" "$api_url" 2>/dev/null)

    if [ "$drive_type" = "personal" ]; then
        json_get_value "$response" "id"
    else
        # 对于企业版，返回第一个 drive 的 ID
        echo "$response" | grep -o '"id":"[^"]*"' | head -1 | sed 's/"id":"//;s/"//'
    fi
}

# 获取 OneDrive 账户信息
onedrive_get_info() {
    local name="$1"

    if ! remote_exists "$name"; then
        echo "{\"error\": \"远端不存在\"}"
        return 1
    fi

    local type
    type=$(get_remote_type "$name")

    if [ "$type" != "onedrive" ]; then
        echo "{\"error\": \"不是 OneDrive 类型\"}"
        return 1
    fi

    local drive_type
    drive_type=$(get_remote_option "$name" "drive_type")

    # 获取存储配额信息
    local about_info
    about_info=$(rclone --config "$RCLONE_CONFIG" about "${name}:" 2>/dev/null)

    local total used free
    total=$(echo "$about_info" | grep "^Total:" | awk '{print $2 $3}')
    used=$(echo "$about_info" | grep "^Used:" | awk '{print $2 $3}')
    free=$(echo "$about_info" | grep "^Free:" | awk '{print $2 $3}')

    local display_name
    case "$drive_type" in
        business)  display_name="OneDrive for Business" ;;
        sharepoint) display_name="SharePoint" ;;
        *)         display_name="OneDrive 个人版" ;;
    esac

    cat <<EOF
{
    "name": "$name",
    "type": "onedrive",
    "drive_type": "$drive_type",
    "display_name": "$display_name",
    "total": "$total",
    "used": "$used",
    "free": "$free",
    "connected": true
}
EOF
}

# 列出 OneDrive 目录
onedrive_list() {
    local name="$1"
    local path="${2:-}"

    list_remote_dir "$name" "$path"
}

# 获取 OneDrive 文件分享链接
onedrive_get_share_url() {
    local name="$1"
    local file_path="$2"

    rclone --config "$RCLONE_CONFIG" link "${name}:${file_path}" 2>/dev/null
}

# 配置 OneDrive for Business (SharePoint)
onedrive_configure_sharepoint() {
    local name="$1"
    local sharepoint_url="$2"  # 如: https://company.sharepoint.com/sites/mysite

    if ! remote_exists "$name"; then
        log_error "远端不存在: $name"
        return 1
    fi

    rclone --config "$RCLONE_CONFIG" config update "$name" \
        sharepoint_url "$sharepoint_url" \
        drive_type "sharepoint" \
        2>/dev/null
    log_info "已配置 SharePoint URL: $sharepoint_url"
}
