-- UnlimitedSpace 服务设置页面
-- 配置 WebDAV 服务参数

m = Map("unlimitedspace", translate("UnlimitedSpace 服务设置"), 
    translate("配置 WebDAV 服务参数和基本设置"))

-- 服务启用开关
s = m:section(TypedSection, "settings", translate("服务设置"))
s.anonymous = true
s.addremove = false

-- 启用服务
enabled = s:option(Flag, "enabled", translate("启用服务"))
enabled.default = "0"
enabled.rmempty = false

-- WebDAV 端口
port = s:option(Value, "webdav_port", translate("WebDAV 端口"))
port.default = "8088"
port.datatype = "port"
port.rmempty = false

-- WebDAV 路径
path = s:option(Value, "webdav_path", translate("WebDAV 路径"))
path.default = "/webdav"
path.rmempty = false

-- WebDAV 用户名
user = s:option(Value, "webdav_user", translate("WebDAV 用户名"))
user.default = "admin"
user.rmempty = false

-- WebDAV 密码
password = s:option(Value, "webdav_password", translate("WebDAV 密码"))
password.default = "password"
password.password = true
password.rmempty = false

-- 只读模式
readonly = s:option(Flag, "webdav_read_only", translate("只读模式"))
readonly.default = "0"
readonly.rmempty = false

-- 日志级别
log_level = s:option(ListValue, "log_level", translate("日志级别"))
log_level:value("ERROR", translate("错误"))
log_level:value("WARNING", translate("警告"))
log_level:value("NOTICE", translate("通知"))
log_level:value("INFO", translate("信息"))
log_level:value("DEBUG", translate("调试"))
log_level.default = "ERROR"
log_level.rmempty = false

-- 缓存目录
cache_dir = s:option(Value, "cache_dir", translate("缓存目录"))
cache_dir.default = "/tmp/unlimitedspace/cache"
cache_dir.rmempty = false

-- VFS 缓存模式
vfs_cache_mode = s:option(ListValue, "vfs_cache_mode", translate("VFS 缓存模式"))
vfs_cache_mode:value("off", translate("关闭"))
vfs_cache_mode:value("minimal", translate("最小"))
vfs_cache_mode:value("writes", translate("写入"))
vfs_cache_mode:value("full", translate("完全"))
vfs_cache_mode.default = "minimal"
vfs_cache_mode.rmempty = false

-- 高级设置
s2 = m:section(TypedSection, "settings", translate("高级设置"))
s2.anonymous = true
s2.addremove = false

-- rclone 配置文件路径
rclone_config = s2:option(Value, "rclone_config", translate("rclone 配置文件"))
rclone_config.default = "/etc/unlimitedspace/rclone.conf"
rclone_config.rmempty = false

-- 目录缓存时间
dir_cache_time = s2:option(Value, "dir_cache_time", translate("目录缓存时间"))
dir_cache_time.default = "5m"
dir_cache_time.rmempty = false

-- 轮询间隔
poll_interval = s2:option(Value, "poll_interval", translate("轮询间隔"))
poll_interval.default = "15s"
poll_interval.rmempty = false

-- 传输数
transfers = s2:option(Value, "transfers", translate("并发传输数"))
transfers.default = "4"
transfers.datatype = "uinteger"
transfers.rmempty = false

-- 检查器数
checkers = s2:option(Value, "checkers", translate("并发检查器数"))
checkers.default = "8"
checkers.datatype = "uinteger"
checkers.rmempty = false

-- 按钮区域
local apply = luci.http.formvalue("cbi.apply")
if apply then
    -- 重启服务
    luci.sys.call("/etc/init.d/unlimitedspace restart >/dev/null 2>&1")
end

return m
