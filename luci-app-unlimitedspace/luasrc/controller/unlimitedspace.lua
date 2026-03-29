-- UnlimitedSpace LuCI 控制器
-- 提供 Web 界面路由

module("luci.controller.unlimitedspace", package.seeall)

function index()
    -- 注册主菜单项
    entry({"admin", "services", "unlimitedspace"}, firstchild(), _("UnlimitedSpace"), 60).dependent = false
    
    -- 状态概览页
    entry({"admin", "services", "unlimitedspace", "index"}, template("unlimitedspace/index"), _("概览"), 10)
    
    -- 账户管理页
    entry({"admin", "services", "unlimitedspace", "accounts"}, cbi("unlimitedspace/accounts"), _("账户管理"), 20)
    
    -- 服务设置页
    entry({"admin", "services", "unlimitedspace", "settings"}, cbi("unlimitedspace/settings"), _("服务设置"), 30)
    
    -- 文件浏览器页
    entry({"admin", "services", "unlimitedspace", "filebrowser"}, template("unlimitedspace/filebrowser"), _("文件浏览"), 40)
    
    -- OAuth 授权页
    entry({"admin", "services", "unlimitedspace", "oauth"}, template("unlimitedspace/oauth"), _("OAuth 授权"), 50)
    
    -- API 接口
    entry({"admin", "services", "unlimitedspace", "api", "status"}, call("api_status")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "remotes"}, call("api_remotes")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "remote_info"}, call("api_remote_info")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "list_dir"}, call("api_list_dir")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "test_remote"}, call("api_test_remote")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "delete_remote"}, call("api_delete_remote")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "add_alidrive"}, call("api_add_alidrive")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "add_gdrive"}, call("api_add_gdrive")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "add_onedrive"}, call("api_add_onedrive")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "get_auth_url"}, call("api_get_auth_url")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "service_control"}, call("api_service_control")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "get_logs"}, call("api_get_logs")).leaf = true
    entry({"admin", "services", "unlimitedspace", "api", "diagnose"}, call("api_diagnose")).leaf = true
end

-- ============================================================
-- API 接口实现
-- ============================================================

-- 获取服务状态
function api_status()
    local uci = require("luci.model.uci").cursor()
    local json = require("luci.json")
    local sys = require("luci.sys")
    
    local enabled = uci:get("unlimitedspace", "settings", "enabled") or "0"
    local port = uci:get("unlimitedspace", "settings", "webdav_port") or "8088"
    local path = uci:get("unlimitedspace", "settings", "webdav_path") or "/webdav"
    
    -- 检查进程是否运行
    local running = false
    local pid = ""
    local pidfile = "/var/run/unlimitedspace.pid"
    local fs = require("nixio.fs")
    
    if fs.access(pidfile) then
        pid = fs.readfile(pidfile):gsub("%s+", "")
        if pid and pid ~= "" then
            local proc = sys.process.info("pid", tonumber(pid))
            if proc and proc.pid then
                running = true
            end
        end
    end
    
    -- 获取远端数量
    local remote_count = 0
    local remotes = sys.exec("rclone --config /etc/unlimitedspace/rclone.conf listremotes 2>/dev/null")
    if remotes and remotes ~= "" then
        for _ in remotes:gmatch("[^\n]+") do
            remote_count = remote_count + 1
        end
    end
    
    -- 获取 rclone 版本
    local rclone_version = sys.exec("rclone --version 2>/dev/null | head -1 | awk '{print $2}'"):gsub("%s+", "")
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({
        enabled = enabled == "1",
        running = running,
        pid = pid,
        port = tonumber(port),
        path = path,
        remote_count = remote_count,
        rclone_version = rclone_version
    })
end

-- 获取所有远端列表
function api_remotes()
    local sys = require("luci.sys")
    local json = require("luci.json")
    
    local remotes = sys.exec("rclone --config /etc/unlimitedspace/rclone.conf listremotes 2>/dev/null")
    local result = {}
    
    if remotes and remotes ~= "" then
        for remote in remotes:gmatch("([^:\n]+):") do
            local type = sys.exec("rclone --config /etc/unlimitedspace/rclone.conf config show " .. remote .. " 2>/dev/null | grep '^type' | awk '{print $3}'"):gsub("%s+", "")
            local display_name = get_display_name(type)
            
            table.insert(result, {
                name = remote,
                type = type,
                display_name = display_name
            })
        end
    end
    
    luci.http.prepare_content("application/json")
    luci.http.write_json(result)
end

-- 获取远端详细信息
function api_remote_info()
    local sys = require("luci.sys")
    local json = require("luci.json")
    local name = luci.http.formvalue("name")
    
    if not name or name == "" then
        luci.http.status(400, "Bad Request")
        luci.http.write_json({error = "缺少参数: name"})
        return
    end
    
    -- 检查远端是否存在
    local exists = sys.exec("rclone --config /etc/unlimitedspace/rclone.conf listremotes 2>/dev/null | grep -q '^" .. name .. ":' && echo 'yes'")
    if exists ~= "yes\n" then
        luci.http.status(404, "Not Found")
        luci.http.write_json({error = "远端不存在"})
        return
    end
    
    -- 获取远端类型
    local type = sys.exec("rclone --config /etc/unlimitedspace/rclone.conf config show " .. name .. " 2>/dev/null | grep '^type' | awk '{print $3}'"):gsub("%s+", "")
    
    -- 获取存储信息
    local about = sys.exec("rclone --config /etc/unlimitedspace/rclone.conf about " .. name .. ": 2>/dev/null")
    local total, used, free = "", "", ""
    
    if about and about ~= "" then
        for line in about:gmatch("[^\n]+") do
            if line:match("^Total:") then
                total = line:match("Total:%s*(.+)$")
            elseif line:match("^Used:") then
                used = line:match("Used:%s*(.+)$")
            elseif line:match("^Free:") then
                free = line:match("Free:%s*(.+)$")
            end
        end
    end
    
    -- 测试连接
    local connected = false
    local test_result = sys.exec("rclone --config /etc/unlimitedspace/rclone.conf --contimeout 10s --timeout 10s lsd " .. name .. ": 2>&1")
    if test_result and not test_result:match("error") and not test_result:match("failed") then
        connected = true
    end
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({
        name = name,
        type = type,
        display_name = get_display_name(type),
        total = total,
        used = used,
        free = free,
        connected = connected
    })
end

-- 列出目录内容
function api_list_dir()
    local sys = require("luci.sys")
    local json = require("luci.json")
    local name = luci.http.formvalue("name")
    local path = luci.http.formvalue("path") or ""
    
    if not name or name == "" then
        luci.http.status(400, "Bad Request")
        luci.http.write_json({error = "缺少参数: name"})
        return
    end
    
    local cmd = "rclone --config /etc/unlimitedspace/rclone.conf lsjson " .. name .. ":" .. path .. " 2>/dev/null"
    local result = sys.exec(cmd)
    
    if result and result ~= "" then
        luci.http.prepare_content("application/json")
        luci.http.write(result)
    else
        luci.http.status(500, "Internal Server Error")
        luci.http.write_json({error = "获取目录列表失败"})
    end
end

-- 测试远端连接
function api_test_remote()
    local sys = require("luci.sys")
    local json = require("luci.json")
    local name = luci.http.formvalue("name")
    
    if not name or name == "" then
        luci.http.status(400, "Bad Request")
        luci.http.write_json({error = "缺少参数: name"})
        return
    end
    
    local cmd = "rclone --config /etc/unlimitedspace/rclone.conf --contimeout 15s --timeout 15s lsd " .. name .. ": 2>&1"
    local result = sys.exec(cmd)
    
    local success = false
    if result and not result:match("error") and not result:match("failed") then
        success = true
    end
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({
        success = success,
        message = success and "连接成功" or "连接失败: " .. (result or "未知错误")
    })
end

-- 删除远端
function api_delete_remote()
    local sys = require("luci.sys")
    local json = require("luci.json")
    local name = luci.http.formvalue("name")
    
    if not name or name == "" then
        luci.http.status(400, "Bad Request")
        luci.http.write_json({error = "缺少参数: name"})
        return
    end
    
    local cmd = "rclone --config /etc/unlimitedspace/rclone.conf config delete " .. name .. " 2>&1"
    local result = sys.exec(cmd)
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({
        success = result and result:match("deleted") ~= nil,
        message = result or "未知错误"
    })
end

-- 添加阿里云盘账户
function api_add_alidrive()
    local sys = require("luci.sys")
    local json = require("luci.json")
    local name = luci.http.formvalue("name")
    local refresh_token = luci.http.formvalue("refresh_token")
    local client_id = luci.http.formvalue("client_id")
    
    if not name or not refresh_token then
        luci.http.status(400, "Bad Request")
        luci.http.write_json({error = "缺少必要参数"})
        return
    end
    
    -- 构建命令
    local cmd = "/usr/bin/unlimitedspace add-alidrive \"" .. name .. "\" \"" .. refresh_token .. "\""
    if client_id and client_id ~= "" then
        cmd = cmd .. " \"" .. client_id .. "\""
    end
    
    local result = sys.exec(cmd)
    local success = result and result:match("添加成功") ~= nil
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({
        success = success,
        message = result or "未知错误"
    })
end

-- 添加谷歌网盘账户
function api_add_gdrive()
    local sys = require("luci.sys")
    local json = require("luci.json")
    local name = luci.http.formvalue("name")
    local auth_code = luci.http.formvalue("auth_code")
    local client_id = luci.http.formvalue("client_id")
    local client_secret = luci.http.formvalue("client_secret")
    
    if not name or not auth_code then
        luci.http.status(400, "Bad Request")
        luci.http.write_json({error = "缺少必要参数"})
        return
    end
    
    local cmd = "/usr/bin/unlimitedspace add-gdrive \"" .. name .. "\" \"" .. auth_code .. "\""
    if client_id and client_id ~= "" then
        cmd = cmd .. " \"" .. client_id .. "\""
        if client_secret and client_secret ~= "" then
            cmd = cmd .. " \"" .. client_secret .. "\""
        end
    end
    
    local result = sys.exec(cmd)
    local success = result and result:match("添加成功") ~= nil
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({
        success = success,
        message = result or "未知错误"
    })
end

-- 添加 OneDrive 账户
function api_add_onedrive()
    local sys = require("luci.sys")
    local json = require("luci.json")
    local name = luci.http.formvalue("name")
    local auth_code = luci.http.formvalue("auth_code")
    local client_id = luci.http.formvalue("client_id")
    local client_secret = luci.http.formvalue("client_secret")
    local drive_type = luci.http.formvalue("drive_type") or "personal"
    
    if not name or not auth_code then
        luci.http.status(400, "Bad Request")
        luci.http.write_json({error = "缺少必要参数"})
        return
    end
    
    local cmd = "/usr/bin/unlimitedspace add-onedrive \"" .. name .. "\" \"" .. auth_code .. "\""
    if client_id and client_id ~= "" then
        cmd = cmd .. " \"" .. client_id .. "\""
        if client_secret and client_secret ~= "" then
            cmd = cmd .. " \"" .. client_secret .. "\""
        end
    end
    cmd = cmd .. " \"" .. drive_type .. "\""
    
    local result = sys.exec(cmd)
    local success = result and result:match("添加成功") ~= nil
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({
        success = success,
        message = result or "未知错误"
    })
end

-- 获取 OAuth2 授权 URL
function api_get_auth_url()
    local sys = require("luci.sys")
    local json = require("luci.json")
    local service = luci.http.formvalue("service")
    local client_id = luci.http.formvalue("client_id")
    local redirect_uri = luci.http.formvalue("redirect_uri")
    local drive_type = luci.http.formvalue("drive_type")
    
    if not service then
        luci.http.status(400, "Bad Request")
        luci.http.write_json({error = "缺少参数: service"})
        return
    end
    
    local cmd = "/usr/bin/unlimitedspace auth-" .. service
    if client_id and client_id ~= "" then
        cmd = cmd .. " \"" .. client_id .. "\""
        if redirect_uri and redirect_uri ~= "" then
            cmd = cmd .. " \"" .. redirect_uri .. "\""
            if service == "onedrive" and drive_type and drive_type ~= "" then
                cmd = cmd .. " \"" .. drive_type .. "\""
            end
        end
    end
    
    local url = sys.exec(cmd):gsub("%s+", "")
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({
        url = url
    })
end

-- 服务控制
function api_service_control()
    local sys = require("luci.sys")
    local json = require("luci.json")
    local action = luci.http.formvalue("action")
    
    if not action then
        luci.http.status(400, "Bad Request")
        luci.http.write_json({error = "缺少参数: action"})
        return
    end
    
    local valid_actions = {"start", "stop", "restart", "enable", "disable"}
    local valid = false
    for _, a in ipairs(valid_actions) do
        if a == action then
            valid = true
            break
        end
    end
    
    if not valid then
        luci.http.status(400, "Bad Request")
        luci.http.write_json({error = "无效的操作: " .. action})
        return
    end
    
    local cmd = "/usr/bin/unlimitedspace " .. action
    local result = sys.exec(cmd)
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({
        success = true,
        message = result or "操作执行完成"
    })
end

-- 获取日志
function api_get_logs()
    local sys = require("luci.sys")
    local json = require("luci.json")
    local lines = luci.http.formvalue("lines") or "100"
    
    local logfile = "/var/log/unlimitedspace/service.log"
    local fs = require("nixio.fs")
    
    if not fs.access(logfile) then
        luci.http.prepare_content("application/json")
        luci.http.write_json({logs = "暂无日志"})
        return
    end
    
    local cmd = "tail -n " .. lines .. " " .. logfile .. " 2>/dev/null"
    local logs = sys.exec(cmd)
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({logs = logs or "获取日志失败"})
end

-- 生成诊断报告
function api_diagnose()
    local sys = require("luci.sys")
    local json = require("luci.json")
    
    local cmd = "/usr/bin/unlimitedspace diagnose"
    local result = sys.exec(cmd)
    
    luci.http.prepare_content("application/json")
    luci.http.write_json({report = result or "生成诊断报告失败"})
end

-- 辅助函数：获取显示名称
function get_display_name(type)
    if type == "alidrive" then
        return "阿里云盘"
    elseif type == "drive" then
        return "谷歌网盘"
    elseif type == "onedrive" then
        return "OneDrive"
    else
        return type
    end
end
