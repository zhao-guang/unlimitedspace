# 将 UnlimitedSpace 推送到 GitHub 的步骤

## 1. 在 GitHub 上创建新仓库

1. 登录到 GitHub 账户
2. 点击右上角的 "+" 图标，选择 "New repository"
3. 填写仓库信息：
   - **Repository name**: `unlimitedspace`
   - **Description**: `OpenWrt plugin for cloud storage aggregation with WebDAV support`
   - **Visibility**: Public (推荐) 或 Private
   - **Initialize with README**: 不要勾选（我们已经有了 README.md）
   - **Add .gitignore**: 不要选择（我们已经有了 .gitignore）
   - **Choose a license**: 可以选择 MIT License
4. 点击 "Create repository"

## 2. 连接到远程仓库并推送代码

在本地仓库目录中执行以下命令：

```bash
# 添加远程仓库（将 YOUR_USERNAME 替换为你的 GitHub 用户名）
git remote add origin https://github.com/YOUR_USERNAME/unlimitedspace.git

# 或者使用 SSH（推荐）：
git remote add origin git@github.com:YOUR_USERNAME/unlimitedspace.git

# 推送代码到 GitHub
git push -u origin master

# 如果遇到错误，可能需要强制推送（第一次推送时）：
git push -u origin master --force
```

## 3. 验证推送结果

1. 刷新 GitHub 仓库页面
2. 确认所有文件都已上传
3. 检查文件结构是否正确

## 4. 设置仓库信息（可选）

### 添加标签和发布
```bash
# 创建版本标签
git tag v1.0.0

# 推送标签到 GitHub
git push origin v1.0.0

# 或者推送所有标签
git push origin --tags
```

### 在 GitHub 上创建 Release
1. 进入仓库页面
2. 点击 "Releases"
3. 点击 "Create a new release"
4. 填写版本信息：
   - **Tag version**: v1.0.0
   - **Release title**: UnlimitedSpace v1.0.0
   - **Description**: 可以从 README.md 复制内容
5. 点击 "Publish release"

## 5. 项目结构说明

GitHub 仓库将包含以下结构：

```
unlimitedspace/
├── unlimitedspace/                    # 核心服务包
│   ├── Makefile                      # 构建配置
│   └── files/                        # 安装文件
│       ├── etc/config/unlimitedspace # UCI 配置文件
│       ├── etc/init.d/unlimitedspace # 服务启动脚本
│       ├── usr/bin/unlimitedspace    # 命令行工具
│       └── usr/lib/unlimitedspace/   # 功能脚本
├── luci-app-unlimitedspace/          # LuCI 界面包
│   ├── Makefile                      # 构建配置
│   ├── luasrc/                       # Lua 源码
│   ├── htdocs/                       # 静态资源
│   └── root/                         # 安装文件
├── README.md                         # 项目文档
├── .gitignore                        # Git 忽略文件
└── GITHUB_SETUP.md                   # 本文件
```

## 6. 编译和安装说明

### 从源码编译
```bash
# 克隆仓库
git clone https://github.com/YOUR_USERNAME/unlimitedspace.git
cd unlimitedspace

# 编译核心包
make package/unlimitedspace/compile

# 编译 LuCI 界面
make package/luci-app-unlimitedspace/compile

# 生成的 ipk 文件在 bin/packages/ 目录下
```

### 安装到 OpenWrt
```bash
# 上传 ipk 文件到路由器
scp bin/packages/*/base/unlimitedspace*.ipk root@路由器IP:/tmp/
scp bin/packages/*/luci/luci-app-unlimitedspace*.ipk root@路由器IP:/tmp/

# 在路由器上安装
ssh root@路由器IP "opkg install /tmp/unlimitedspace*.ipk /tmp/luci-app-unlimitedspace*.ipk"
```

## 7. 贡献指南

### 开发流程
1. Fork 本仓库
2. 创建功能分支
3. 提交更改
4. 创建 Pull Request

### 代码规范
- Shell 脚本使用 Bash 语法
- Lua 代码遵循 OpenWrt LuCI 规范
- HTML/CSS/JavaScript 使用现代标准
- 配置文件使用 UCI 格式

## 8. 问题和支持

### 报告问题
1. 在 GitHub Issues 中创建新问题
2. 提供详细的错误描述和复现步骤
3. 包括 OpenWrt 版本和硬件信息

### 获取帮助
- 查看 README.md 中的故障排除部分
- 检查项目 Wiki（如果创建了）
- 在 Discussions 中提问

## 9. 许可证

本项目基于 MIT 许可证发布。详见 [LICENSE](LICENSE) 文件（如果需要可以添加）。

---

**注意**：首次推送后，建议：
1. 启用 GitHub Actions 进行自动构建（如果需要）
2. 设置合适的仓库主题标签
3. 添加项目徽章（构建状态、许可证等）
4. 更新 README.md 中的链接指向你的仓库
