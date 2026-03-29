# UnlimitedSpace GitHub 推送脚本
# 使用方法: .\push_to_github.ps1 -GitHubUsername "your_username"

param(
    [Parameter(Mandatory=$true)]
    [string]$GitHubUsername
)

Write-Host "=== UnlimitedSpace GitHub 推送工具 ===" -ForegroundColor Cyan
Write-Host "GitHub 用户名: $GitHubUsername"
Write-Host "当前时间: $(Get-Date)"
Write-Host ""

# 检查 Git 状态
Write-Host "1. 检查 Git 状态..." -ForegroundColor Yellow
git status
Write-Host ""

# 显示当前提交历史
Write-Host "2. 显示提交历史..." -ForegroundColor Yellow
git log --oneline -5
Write-Host ""

# 设置远程仓库
Write-Host "3. 设置远程仓库..." -ForegroundColor Yellow
$remoteUrl = "https://github.com/$GitHubUsername/unlimitedspace.git"
Write-Host "远程仓库 URL: $remoteUrl" -ForegroundColor Gray

# 检查是否已有远程仓库
$existingRemote = git remote -v
if ($existingRemote -match "origin") {
    Write-Host "⚠  已存在远程仓库 'origin'" -ForegroundColor Yellow
    Write-Host "   当前配置:" -ForegroundColor Gray
    git remote -v
    Write-Host ""
    
    $choice = Read-Host "是否要更新远程仓库? (y/n)"
    if ($choice -eq 'y' -or $choice -eq 'Y') {
        git remote set-url origin $remoteUrl
        Write-Host "✓ 已更新远程仓库 URL" -ForegroundColor Green
    } else {
        Write-Host "✓ 保持现有远程仓库配置" -ForegroundColor Green
    }
} else {
    git remote add origin $remoteUrl
    Write-Host "✓ 已添加远程仓库 'origin'" -ForegroundColor Green
}

Write-Host ""

# 验证远程仓库
Write-Host "4. 验证远程仓库..." -ForegroundColor Yellow
git remote -v
Write-Host ""

# 推送代码
Write-Host "5. 推送代码到 GitHub..." -ForegroundColor Yellow
Write-Host "注意: 如果这是第一次推送，可能需要创建 GitHub 仓库。" -ForegroundColor Magenta
Write-Host "请确保已在 GitHub 上创建了名为 'unlimitedspace' 的仓库。" -ForegroundColor Magenta
Write-Host ""

$choice = Read-Host "是否要推送代码到 GitHub? (y/n)"
if ($choice -eq 'y' -or $choice -eq 'Y') {
    Write-Host "正在推送代码..." -ForegroundColor Gray
    
    # 尝试推送
    $pushResult = git push -u origin master 2>&1
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✓ 代码推送成功!" -ForegroundColor Green
        Write-Host ""
        
        # 创建标签
        Write-Host "6. 创建版本标签..." -ForegroundColor Yellow
        $tagChoice = Read-Host "是否要创建版本标签 v1.0.0? (y/n)"
        if ($tagChoice -eq 'y' -or $tagChoice -eq 'Y') {
            git tag v1.0.0
            git push origin v1.0.0
            Write-Host "✓ 已创建并推送标签 v1.0.0" -ForegroundColor Green
        }
        
        Write-Host ""
        Write-Host "=== 推送完成 ===" -ForegroundColor Cyan
        Write-Host "仓库地址: https://github.com/$GitHubUsername/unlimitedspace" -ForegroundColor Green
        Write-Host "可以在浏览器中打开上述链接查看仓库。" -ForegroundColor Green
        
    } else {
        Write-Host "✗ 推送失败!" -ForegroundColor Red
        Write-Host "错误信息:" -ForegroundColor Red
        Write-Host $pushResult -ForegroundColor Red
        Write-Host ""
        
        Write-Host "可能的原因:" -ForegroundColor Yellow
        Write-Host "1. GitHub 仓库尚未创建" -ForegroundColor Gray
        Write-Host "2. 网络连接问题" -ForegroundColor Gray
        Write-Host "3. 权限不足" -ForegroundColor Gray
        Write-Host ""
        
        Write-Host "建议:" -ForegroundColor Yellow
        Write-Host "1. 访问 https://github.com/new 创建名为 'unlimitedspace' 的仓库" -ForegroundColor Gray
        Write-Host "2. 确保仓库为空（不要初始化 README、.gitignore 或 LICENSE）" -ForegroundColor Gray
        Write-Host "3. 然后重新运行此脚本" -ForegroundColor Gray
    }
} else {
    Write-Host "✓ 跳过推送操作" -ForegroundColor Green
    Write-Host ""
    Write-Host "手动推送命令:" -ForegroundColor Yellow
    Write-Host "git push -u origin master" -ForegroundColor Gray
    Write-Host "git push -u origin master --force  # 如果需要强制推送" -ForegroundColor Gray
}

Write-Host ""
Write-Host "项目信息:" -ForegroundColor Cyan
Write-Host "总提交数: $(git rev-list --count HEAD)" -ForegroundColor Gray
Write-Host "总文件数: $(git ls-files | Measure-Object | Select-Object -ExpandProperty Count)" -ForegroundColor Gray
Write-Host "仓库大小: $(git count-objects -vH | Select-String 'size-pack' | ForEach-Object { $_.ToString().Split(':')[1].Trim() })" -ForegroundColor Gray

Write-Host ""
Write-Host "下一步操作:" -ForegroundColor Cyan
Write-Host "1. 访问 https://github.com/$GitHubUsername/unlimitedspace 查看仓库" -ForegroundColor Gray
Write-Host "2. 在 GitHub 上创建 Release (可选)" -ForegroundColor Gray
Write-Host "3. 更新 README.md 中的链接指向你的仓库" -ForegroundColor Gray
Write-Host "4. 考虑添加 LICENSE 文件" -ForegroundColor Gray
