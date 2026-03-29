-- UnlimitedSpace 账户管理页面
-- 管理网盘账户的添加、删除和测试

m = SimpleForm("unlimitedspace", translate("网盘账户管理"), 
    translate("添加、删除和管理网盘账户"))

m.reset = false
m.submit = false

-- 显示当前账户列表
local sys = require("luci.sys")
local json = require("luci.json")

-- 获取当前账户列表
local function get_remotes()
    local remotes = sys.exec("rclone --config /etc/unlimitedspace/rclone.conf listremotes 2>/dev/null")
    local result = {}
    
    if remotes and remotes ~= "" then
        for remote in remotes:gmatch("([^:\n]+):") do
            local type = sys.exec("rclone --config /etc/unlimitedspace/rclone.conf config show " .. remote .. " 2>/dev/null | grep '^type' | awk '{print $3}'"):gsub("%s+", "")
            local display_name = ""
            
            if type == "alidrive" then
                display_name = "阿里云盘"
            elseif type == "drive" then
                display_name = "谷歌网盘"
            elseif type == "onedrive" then
                display_name = "OneDrive"
            else
                display_name = type
            end
            
            table.insert(result, {
                name = remote,
                type = type,
                display_name = display_name
            })
        end
    end
    
    return result
end

-- 账户列表显示
local section = m:section(SimpleSection, translate("已配置的账户"))
local remotes = get_remotes()

if #remotes == 0 then
    section:option(DummyValue, "_empty", translate("暂无已配置的账户"))
else
    for _, remote in ipairs(remotes) do
        local row = section:option(DummyValue, remote.name, remote.display_name .. " (" .. remote.name .. ")")
        row.template = "cbi/unlimitedspace_account_row"
        row.remote = remote
    end
end

-- 添加新账户部分
local add_section = m:section(SimpleSection, translate("添加新账户"))
add_section.anonymous = true

-- 账户类型选择
local account_type = add_section:option(ListValue, "account_type", translate("账户类型"))
account_type:value("", translate("请选择账户类型"))
account_type:value("alidrive", translate("阿里云盘"))
account_type:value("gdrive", translate("谷歌网盘"))
account_type:value("onedrive", translate("OneDrive"))
account_type.default = ""
account_type.rmempty = false

-- 账户名称
local account_name = add_section:option(Value, "account_name", translate("账户名称"))
account_name.datatype = "string"
account_name.rmempty = false
account_name:depends("account_type", "alidrive")
account_name:depends("account_type", "gdrive")
account_name:depends("account_type", "onedrive")

-- 阿里云盘配置
local alidrive_refresh_token = add_section:option(Value, "alidrive_refresh_token", translate("Refresh Token"))
alidrive_refresh_token.password = true
alidrive_refresh_token.rmempty = false
alidrive_refresh_token:depends("account_type", "alidrive")

local alidrive_client_id = add_section:option(Value, "alidrive_client_id", translate("客户端 ID (可选)"))
alidrive_client_id.optional = true
alidrive_client_id:depends("account_type", "alidrive")

-- 谷歌网盘配置
local gdrive_auth_code = add_section:option(Value, "gdrive_auth_code", translate("授权码"))
gdrive_auth_code.rmempty = false
gdrive_auth_code:depends("account_type", "gdrive")

local gdrive_client_id = add_section:option(Value, "gdrive_client_id", translate("客户端 ID (可选)"))
gdrive_client_id.optional = true
gdrive_client_id:depends("account_type", "gdrive")

local gdrive_client_secret = add_section:option(Value, "gdrive_client_secret", translate("客户端密钥 (可选)"))
gdrive_client_secret.password = true
gdrive_client_secret.optional = true
gdrive_client_secret:depends("account_type", "gdrive")

-- OneDrive 配置
local onedrive_auth_code = add_section:option(Value, "onedrive_auth_code", translate("授权码"))
onedrive_auth_code.rmempty = false
onedrive_auth_code:depends("account_type", "onedrive")

local onedrive_client_id = add_section:option(Value, "onedrive_client_id", translate("客户端 ID (可选)"))
onedrive_client_id.optional = true
onedrive_client_id:depends("account_type", "onedrive")

local onedrive_client_secret = add_section:option(Value, "onedrive_client_secret", translate("客户端密钥 (可选)"))
onedrive_client_secret.password = true
onedrive_client_secret.optional = true
onedrive_client_secret:depends("account_type", "onedrive")

local onedrive_drive_type = add_section:option(ListValue, "onedrive_drive_type", translate("账户类型"))
onedrive_drive_type:value("personal", translate("个人版"))
onedrive_drive_type:value("business", translate("企业版"))
onedrive_drive_type:value("sharepoint", translate("SharePoint"))
onedrive_drive_type.default = "personal"
onedrive_drive_type:depends("account_type", "onedrive")

-- 添加按钮
local add_button = add_section:option(Button, "_add", translate("添加账户"))
add_button.inputstyle = "apply"
add_button:depends("account_type", "alidrive")
add_button:depends("account_type", "gdrive")
add_button:depends("account_type", "onedrive")

function add_button.write(self, section, value)
    local account_type = luci.http.formvalue("cbid.unlimitedspace.account_type")
    local account_name = luci.http.formvalue("cbid.unlimitedspace.account_name")
    
    if not account_name or account_name == "" then
        m.message = translate("错误：请输入账户名称")
        return
    end
    
    local cmd = ""
    local success = false
    local message = ""
    
    if account_type == "alidrive" then
        local refresh_token = luci.http.formvalue("cbid.unlimitedspace.alidrive_refresh_token")
        local client_id = luci.http.formvalue("cbid.unlimitedspace.alidrive_client_id")
        
        if not refresh_token or refresh_token == "" then
            m.message = translate("错误：请输入 Refresh Token")
            return
        end
        
        cmd = "/usr/bin/unlimitedspace add-alidrive \"" .. account_name .. "\" \"" .. refresh_token .. "\""
        if client_id and client_id ~= "" then
            cmd = cmd .. " \"" .. client_id .. "\""
        end
        
    elseif account_type == "gdrive" then
        local auth_code = luci.http.formvalue("cbid.unlimitedspace.gdrive_auth_code")
        local client_id = luci.http.formvalue("cbid.unlimitedspace.gdrive_client_id")
        local client_secret = luci.http.formvalue("cbid.unlimitedspace.gdrive_client_secret")
        
        if not auth_code or auth_code == "" then
            m.message = translate("错误：请输入授权码")
            return
        end
        
        cmd = "/usr/bin/unlimitedspace add-gdrive \"" .. account_name .. "\" \"" .. auth_code .. "\""
        if client_id and client_id ~= "" then
            cmd = cmd .. " \"" .. client_id .. "\""
            if client_secret and client_secret ~= "" then
                cmd = cmd .. " \"" .. client_secret .. "\""
            end
        end
        
    elseif account_type == "onedrive" then
        local auth_code = luci.http.formvalue("cbid.unlimitedspace.onedrive_auth_code")
        local client_id = luci.http.formvalue("cbid.unlimitedspace.onedrive_client_id")
        local client_secret = luci.http.formvalue("cbid.unlimitedspace.onedrive_client_secret")
        local drive_type = luci.http.formvalue("cbid.unlimitedspace.onedrive_drive_type") or "personal"
        
        if not auth_code or auth_code == "" then
            m.message = translate("错误：请输入授权码")
            return
        end
        
        cmd = "/usr/bin/unlimitedspace add-onedrive \"" .. account_name .. "\" \"" .. auth_code .. "\""
        if client_id and client_id ~= "" then
            cmd = cmd .. " \"" .. client_id .. "\""
            if client_secret and client_secret ~= "" then
                cmd = cmd .. " \"" .. client_secret .. "\""
            end
        end
        cmd = cmd .. " \"" .. drive_type .. "\""
    end
    
    if cmd ~= "" then
        local result = sys.exec(cmd)
        if result and result:match("添加成功") then
            m.message = translate("账户添加成功")
            luci.http.redirect(luci.dispatcher.build_url("admin/services/unlimitedspace/accounts"))
        else
            m.message = translate("账户添加失败: ") .. (result or "未知错误")
        end
    end
end

-- OAuth 授权部分
local oauth_section = m:section(SimpleSection, translate("OAuth2 授权"))
oauth_section.anonymous = true

local oauth_type = oauth_section:option(ListValue, "oauth_type", translate("授权类型"))
oauth_type:value("", translate("请选择授权类型"))
oauth_type:value("alidrive", translate("阿里云盘"))
oauth_type:value("gdrive", translate("谷歌网盘"))
oauth_type:value("onedrive", translate("OneDrive"))
oauth_type.default = ""

local oauth_client_id = oauth_section:option(Value, "oauth_client_id", translate("客户端 ID (可选)"))
oauth_client_id.optional = true
oauth_client_id:depends("oauth_type", "alidrive")
oauth_client_id:depends("oauth_type", "gdrive")
oauth_client_id:depends("oauth_type", "onedrive")

local onedrive_oauth_drive_type = oauth_section:option(ListValue, "onedrive_oauth_drive_type", translate("账户类型"))
onedrive_oauth_drive_type:value("personal", translate("个人版"))
onedrive_oauth_drive_type:value("business", translate("企业版"))
onedrive_oauth_drive_type:value("sharepoint", translate("SharePoint"))
onedrive_oauth_drive_type.default = "personal"
onedrive_oauth_drive_type:depends("oauth_type", "onedrive")

local oauth_button = oauth_section:option(Button, "_oauth", translate("生成授权链接"))
oauth_button.inputstyle = "apply"
oauth_button:depends("oauth_type", "alidrive")
oauth_button:depends("oauth_type", "gdrive")
oauth_button:depends("oauth_type", "onedrive")

function oauth_button.write(self, section, value)
    local oauth_type = luci.http.formvalue("cbid.unlimitedspace.oauth_type")
    local client_id = luci.http.formvalue("cbid.unlimitedspace.oauth_client_id")
    local drive_type = luci.http.formvalue("cbid.unlimitedspace.onedrive_oauth_drive_type") or "personal"
    
    local cmd = "/usr/bin/unlimitedspace auth-" .. oauth_type
    if client_id and client_id ~= "" then
        cmd = cmd .. " \"" .. client_id .. "\""
        if oauth_type == "onedrive" then
            cmd = cmd .. " \"" .. drive_type .. "\""
        end
    end
    
    local url = sys.exec(cmd):gsub("%s+", "")
    
    if url and url ~= "" then
        m.message = translate("授权链接已生成，请在浏览器中打开: ") .. "<br><a href=\"" .. url .. "\" target=\"_blank\">" .. url .. "</a>"
    else
        m.message = translate("生成授权链接失败")
    end
end

return m
