# UnlimitedSpace - OpenWrt 网盘聚合 WebDAV 插件

UnlimitedSpace 是一个 OpenWrt 插件，用于将多种网盘服务（阿里云盘、谷歌网盘、微软 OneDrive 等）聚合为统一的 WebDAV 服务，并提供 LuCI Web 界面进行管理。

## 功能特性

### 核心功能
- **多网盘支持**：集成阿里云盘、谷歌网盘、微软 OneDrive
- **WebDAV 服务**：将网盘文件通过 WebDAV 协议共享
- **LuCI 界面**：完整的 Web 管理界面
- **文件浏览器**：内置文件浏览和管理功能

### 网盘特性
- **阿里云盘**：支持 refresh_token 授权
- **谷歌网盘**：支持 OAuth2 授权
- **OneDrive**：支持个人版、企业版、SharePoint
- **统一访问**：所有网盘通过单一 WebDAV 端点访问

### 管理功能
- **账户管理**：添加、删除、测试网盘账户
- **服务控制**：启动、停止、重启 WebDAV 服务
- **文件浏览**：Web 界面浏览网盘文件
- **OAuth 授权**：内置 OAuth2 授权流程
- **诊断工具**：系统状态检查和故障排除

## 系统要求

- OpenWrt 21.02 或更高版本
- 至少 64MB 可用存储空间
- 网络连接（用于访问网盘服务）
- rclone（自动安装依赖）

## 安装方法

### 方法一：通过 OpenWrt 软件包安装
```bash
# 添加软件源（如果需要）
# 上传 ipk 文件到路由器
opkg install unlimitedspace_1.0.0_all.ipk
opkg install luci-app-unlimitedspace_1.0.0_all.ipk
```

### 方法二：从源码编译
```bash
# 克隆仓库
git clone https://github.com/yourusername/unlimitedspace.git

# 进入目录
cd unlimitedspace

# 编译
make package/unlimitedspace/compile
make package/luci-app-unlimitedspace/compile

# 安装生成的 ipk 文件
```

## 快速开始

### 1. 访问管理界面
1. 登录 OpenWrt LuCI 界面
2. 导航到：服务 → UnlimitedSpace
3. 点击"概览"查看服务状态

### 2. 添加网盘账户
1. 点击"账户管理"
2. 选择网盘类型（阿里云盘、谷歌网盘、OneDrive）
3. 按照 OAuth 授权流程获取授权码
4. 输入账户名称和授权码
5. 点击"添加账户"

### 3. 配置 WebDAV 服务
1. 点击"服务设置"
2. 配置 WebDAV 端口（默认：8088）
3. 设置认证信息（用户名/密码）
4. 启用服务并保存

### 4. 访问 WebDAV 服务
- **WebDAV 地址**：`http://路由器IP:8088/webdav`
- **用户名/密码**：在服务设置中配置的认证信息

## 使用指南

### 文件浏览器
1. 点击"文件浏览"
2. 选择要浏览的网盘账户
3. 导航目录结构
4. 点击文件可获取分享链接

### OAuth 授权流程
1. 点击"OAuth 授权"
2. 选择网盘类型
3. 生成授权链接
4. 在浏览器中打开链接并登录
5. 复制返回的授权码
6. 在账户管理页面使用授权码

### 命令行工具
```bash
# 查看帮助
unlimitedspace help

# 服务管理
unlimitedspace start
unlimitedspace stop
unlimitedspace restart
unlimitedspace status

# 账户管理
unlimitedspace list
unlimitedspace add-alidrive mydrive "refresh_token"
unlimitedspace test mydrive
unlimitedspace delete mydrive

# 查看日志
unlimitedspace logs
unlimitedspace diagnose
```

## 配置说明

### 主要配置文件
- `/etc/config/unlimitedspace` - 主配置文件
- `/etc/unlimitedspace/rclone.conf` - rclone 配置文件
- `/etc/init.d/unlimitedspace` - 服务启动脚本

### WebDAV 配置选项
```uci
config settings 'settings'
    option enabled '1'
    option webdav_port '8088'
    option webdav_path '/webdav'
    option webdav_user 'admin'
    option webdav_password 'password'
    option webdav_read_only '0'
    option log_level 'ERROR'
    option cache_dir '/tmp/unlimitedspace/cache'
```

## 故障排除

### 常见问题

#### 1. 服务无法启动
```bash
# 检查日志
unlimitedspace logs

# 检查端口占用
netstat -tlnp | grep :8088

# 手动启动测试
/usr/bin/unlimitedspace start
```

#### 2. 网盘连接失败
```bash
# 测试账户连接
unlimitedspace test 账户名称

# 检查网络连接
ping api.aliyundrive.com
ping www.googleapis.com
```

#### 3. WebDAV 无法访问
- 检查防火墙规则是否允许 8088 端口
- 确认 WebDAV 客户端配置正确
- 检查用户名/密码是否正确

#### 4. OAuth 授权失败
- 确保重定向 URI 配置正确
- 检查客户端 ID 和密钥
- 确认网盘账户有足够权限

### 诊断工具
```bash
# 生成诊断报告
unlimitedspace diagnose

# 检查所有账户连接
unlimitedspace check

# 查看详细日志
tail -f /var/log/unlimitedspace/service.log
```

## 开发说明

### 项目结构
```
unlimitedspace/
├── files/                          # 安装文件
│   ├── etc/
│   │   ├── config/                 # UCI 配置文件
│   │   ├── init.d/                 # 服务脚本
│   │   └── unlimitedspace/         # 应用配置
│   ├── usr/
│   │   ├── bin/                    # 命令行工具
│   │   ├── lib/unlimitedspace/     # 功能脚本
│   │   └── share/unlimitedspace/   # 静态资源
│   └── ...
├── luci-app-unlimitedspace/        # LuCI 界面
│   ├── luasrc/                     # Lua 源码
│   ├── htdocs/                     # 静态资源
│   ├── root/                       # 安装文件
│   └── Makefile                    # 构建配置
└── Makefile                        # 主构建配置
```

### 添加新的网盘驱动
1. 在 `files/usr/lib/unlimitedspace/` 创建驱动脚本
2. 实现标准接口函数
3. 更新公共函数库
4. 更新 LuCI 界面

### 构建和测试
```bash
# 清理构建
make clean

# 编译包
make package/unlimitedspace/compile V=s

# 测试安装
scp bin/packages/*/base/unlimitedspace*.ipk root@路由器:/tmp/
ssh root@路由器 "opkg install /tmp/unlimitedspace*.ipk"
```

## 安全注意事项

### 认证安全
- 默认使用用户名/密码认证
- 建议修改默认密码
- 考虑使用 HTTPS（需额外配置）

### 访问控制
- WebDAV 服务默认监听所有接口
- 可通过防火墙限制访问
- 支持只读模式防止误操作

### 数据安全
- 授权令牌加密存储
- 配置文件权限限制
- 日志不记录敏感信息

## 许可证

本项目基于 MIT 许可证发布。详见 [LICENSE](LICENSE) 文件。

## 贡献指南

1. Fork 本仓库
2. 创建功能分支
3. 提交更改
4. 创建 Pull Request

## 支持与反馈

- 问题报告：GitHub Issues
- 功能建议：GitHub Discussions
- 文档更新：提交 Pull Request

## 更新日志

### v1.0.0 (2024-03-29)
- 初始版本发布
- 支持阿里云盘、谷歌网盘、OneDrive
- 完整的 LuCI Web 界面
- WebDAV 服务集成
- 文件浏览器功能
- OAuth2 授权支持

## 致谢

- [rclone](https://rclone.org/) - 强大的云存储同步工具
- [OpenWrt](https://openwrt.org/) - 嵌入式 Linux 发行版
- [LuCI](https://github.com/openwrt/luci) - OpenWrt Web 界面框架

---

## GitHub 仓库设置

项目已配置为 Git 仓库，可以轻松推送到 GitHub：

### 快速推送步骤
1. 在 GitHub 上创建名为 `unlimitedspace` 的空仓库
2. 运行推送脚本：
   ```powershell
   .\push_to_github.ps1 -GitHubUsername "你的GitHub用户名"
   ```
3. 按照脚本提示完成推送

### 详细指南
查看 [GITHUB_SETUP.md](GITHUB_SETUP.md) 获取完整说明。

---

**注意**：本项目为开源软件，使用网盘服务请遵守相应服务条款。开发者不对数据丢失或服务中断负责。
