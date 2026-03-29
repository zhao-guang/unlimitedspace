/**
 * UnlimitedSpace 文件浏览器 JavaScript
 * 提供文件浏览的增强功能
 */

(function() {
    'use strict';
    
    // 全局变量
    var FileBrowser = {
        currentRemote: null,
        currentPath: '/',
        pathHistory: ['/'],
        selectedFile: null,
        
        // 初始化
        init: function() {
            this.bindEvents();
            this.loadRemotes();
        },
        
        // 绑定事件
        bindEvents: function() {
            // 远程选择变化
            document.getElementById('remote-select').addEventListener('change', function() {
                FileBrowser.changeRemote(this.value);
            });
            
            // 刷新按钮
            document.getElementById('refresh-remotes').addEventListener('click', function() {
                FileBrowser.loadRemotes();
            });
            
            // 导航按钮
            document.getElementById('up-btn').addEventListener('click', function() {
                FileBrowser.goUp();
            });
            
            document.getElementById('home-btn').addEventListener('click', function() {
                FileBrowser.goHome();
            });
            
            document.getElementById('refresh-btn').addEventListener('click', function() {
                FileBrowser.refreshDir();
            });
            
            // 分享按钮
            document.getElementById('share-btn').addEventListener('click', function() {
                FileBrowser.getShareLink();
            });
            
            // 复制分享链接
            document.getElementById('copy-share-link').addEventListener('click', function() {
                FileBrowser.copyShareLink();
            });
        },
        
        // 加载远程列表
        loadRemotes: function() {
            var select = document.getElementById('remote-select');
            select.innerHTML = '<option value="">请选择网盘账户...</option>';
            select.disabled = true;
            
            XHR.get('<%=url("admin/services/unlimitedspace/api/remotes")%>', null,
                function(xhr, info) {
                    select.disabled = false;
                    if (xhr.status === 200) {
                        var remotes = JSON.parse(xhr.responseText);
                        remotes.forEach(function(remote) {
                            var option = document.createElement('option');
                            option.value = remote.name;
                            option.textContent = remote.display_name + ' (' + remote.name + ')';
                            select.appendChild(option);
                        });
                    }
                }
            );
        },
        
        // 切换远程
        changeRemote: function(remoteName) {
            if (!remoteName) {
                this.resetUI();
                return;
            }
            
            this.currentRemote = remoteName;
            this.currentPath = '/';
            this.pathHistory = ['/'];
            
            // 加载远程信息
            this.loadRemoteInfo(remoteName);
            // 加载目录
            this.loadDirectory();
        },
        
        // 加载远程信息
        loadRemoteInfo: function(remoteName) {
            XHR.get('<%=url("admin/services/unlimitedspace/api/remote_info")%>', { name: remoteName },
                function(xhr, info) {
                    if (xhr.status === 200) {
                        var data = JSON.parse(xhr.responseText);
                        FileBrowser.updateRemoteInfo(data);
                    }
                }
            );
        },
        
        // 更新远程信息显示
        updateRemoteInfo: function(data) {
            var infoDiv = document.getElementById('remote-info');
            var content = document.getElementById('info-content');
            
            var html = '<strong>' + data.display_name + '</strong><br>';
            html += '<small>';
            html += '总空间: ' + (data.total || '未知') + ' | ';
            html += '已用: ' + (data.used || '未知') + ' | ';
            html += '可用: ' + (data.free || '未知') + '<br>';
            html += '状态: ' + (data.connected ? 
                '<span class="status-indicator status-running"></span>已连接' : 
                '<span class="status-indicator status-stopped"></span>连接失败');
            html += '</small>';
            
            content.innerHTML = html;
            infoDiv.style.display = 'block';
            
            // 启用按钮
            FileBrowser.enableButtons();
        },
        
        // 加载目录
        loadDirectory: function() {
            if (!this.currentRemote) return;
            
            var loading = document.getElementById('loading');
            var fileTable = document.getElementById('file-table');
            var emptyDir = document.getElementById('empty-dir');
            
            loading.style.display = 'block';
            loading.innerHTML = '<div class="loading"></div> 正在加载...';
            fileTable.style.display = 'none';
            emptyDir.style.display = 'none';
            
            // 更新路径显示
            document.getElementById('current-path').textContent = this.currentPath;
            
            XHR.get('<%=url("admin/services/unlimitedspace/api/list_dir")%>', 
                { name: this.currentRemote, path: this.currentPath },
                function(xhr, info) {
                    loading.style.display = 'none';
                    
                    if (xhr.status === 200) {
                        var files = JSON.parse(xhr.responseText);
                        FileBrowser.renderFileList(files);
                    } else {
                        alert('加载目录失败');
                    }
                }
            );
        },
        
        // 渲染文件列表
        renderFileList: function(files) {
            var fileList = document.getElementById('file-list');
            var fileTable = document.getElementById('file-table');
            var emptyDir = document.getElementById('empty-dir');
            
            fileList.innerHTML = '';
            
            if (files.length === 0) {
                emptyDir.style.display = 'block';
                return;
            }
            
            // 排序：目录在前，文件在后
            files.sort(function(a, b) {
                if (a.IsDir && !b.IsDir) return -1;
                if (!a.IsDir && b.IsDir) return 1;
                return a.Name.localeCompare(b.Name);
            });
            
            // 添加父目录项（如果不是根目录）
            if (this.currentPath !== '/') {
                var parentRow = this.createFileRow({
                    Name: '..',
                    IsDir: true,
                    Size: 0,
                    ModTime: ''
                }, true);
                fileList.appendChild(parentRow);
            }
            
            // 添加文件项
            for (var i = 0; i < files.length; i++) {
                var row = this.createFileRow(files[i], false);
                fileList.appendChild(row);
            }
            
            fileTable.style.display = 'table';
        },
        
        // 创建文件行
        createFileRow: function(file, isParent) {
            var row = document.createElement('div');
            row.className = 'tr file-list-item';
            
            // 名称列
            var nameCell = document.createElement('div');
            nameCell.className = 'td';
            
            var icon = file.IsDir ? '<span class="file-icon file-directory">📁</span>' : 
                '<span class="file-icon file-regular">📄</span>';
            var name = document.createElement('span');
            name.style.cursor = 'pointer';
            name.innerHTML = icon + ' ' + (isParent ? '..' : file.Name);
            
            if (file.IsDir) {
                name.onclick = (function(name, isParent) {
                    return function() {
                        FileBrowser.navigateTo(name, isParent);
                    };
                })(file.Name, isParent);
            } else {
                name.onclick = (function(file) {
                    return function() {
                        FileBrowser.selectFile(file);
                    };
                })(file);
            }
            
            nameCell.appendChild(name);
            
            // 类型列
            var typeCell = document.createElement('div');
            typeCell.className = 'td';
            typeCell.textContent = file.IsDir ? '目录' : '文件';
            
            // 大小列
            var sizeCell = document.createElement('div');
            sizeCell.className = 'td';
            if (file.IsDir) {
                sizeCell.textContent = '-';
            } else {
                sizeCell.textContent = this.formatFileSize(file.Size);
            }
            
            // 时间列
            var timeCell = document.createElement('div');
            timeCell.className = 'td';
            if (file.ModTime) {
                var date = new Date(file.ModTime);
                timeCell.textContent = date.toLocaleString();
            } else {
                timeCell.textContent = '-';
            }
            
            // 操作列
            var actionCell = document.createElement('div');
            actionCell.className = 'td';
            
            if (!file.IsDir && !isParent) {
                var downloadBtn = document.createElement('button');
                downloadBtn.className = 'cbi-button cbi-button-action';
                downloadBtn.textContent = '下载';
                downloadBtn.onclick = (function(file) {
                    return function() {
                        FileBrowser.downloadFile(file);
                    };
                })(file);
                actionCell.appendChild(downloadBtn);
            }
            
            row.appendChild(nameCell);
            row.appendChild(typeCell);
            row.appendChild(sizeCell);
            row.appendChild(timeCell);
            row.appendChild(actionCell);
            
            return row;
        },
        
        // 导航到目录
        navigateTo: function(name, isParent) {
            if (isParent) {
                // 返回上一级
                if (this.pathHistory.length > 1) {
                    this.pathHistory.pop();
                    this.currentPath = this.pathHistory[this.pathHistory.length - 1];
                }
            } else if (name === '..') {
                // 处理父目录
                var parts = this.currentPath.split('/').filter(function(p) { return p !== ''; });
                if (parts.length > 0) {
                    parts.pop();
                    this.currentPath = '/' + parts.join('/');
                    if (this.currentPath === '') this.currentPath = '/';
                }
                this.pathHistory.push(this.currentPath);
            } else {
                // 进入子目录
                var newPath = this.currentPath === '/' ? '/' + name : this.currentPath + '/' + name;
                this.currentPath = newPath;
                this.pathHistory.push(this.currentPath);
            }
            
            this.loadDirectory();
        },
        
        // 选择文件
        selectFile: function(file) {
            this.selectedFile = file;
            var path = file.Path || (this.currentPath === '/' ? '/' + file.Name : this.currentPath + '/' + file.Name);
            document.getElementById('share-path').value = path;
            document.getElementById('share-btn').disabled = false;
            
            // 高亮选中的行
            var items = document.querySelectorAll('.file-list-item');
            items.forEach(function(item) {
                item.classList.remove('selected');
            });
            
            // 找到并高亮当前行
            var rows = document.querySelectorAll('.file-list-item span');
            for (var i = 0; i < rows.length; i++) {
                if (rows[i].textContent.includes(file.Name)) {
                    rows[i].closest('.file-list-item').classList.add('selected');
                    break;
                }
            }
        },
        
        // 获取分享链接
        getShareLink: function() {
            var path = document.getElementById('share-path').value;
            if (!path) {
                alert('请先选择文件');
                return;
            }
            
            XHR.post('<%=url("admin/services/unlimitedspace/api/get_share_link")%>', 
                { name: this.currentRemote, path: path },
                function(xhr, info) {
                    if (xhr.status === 200) {
                        var data = JSON.parse(xhr.responseText);
                        if (data.url) {
                            document.getElementById('share-link').value = data.url;
                            document.getElementById('share-result').style.display = 'block';
                        } else {
                            alert('获取分享链接失败');
                        }
                    } else {
                        alert('获取分享链接失败');
                    }
                }
            );
        },
        
        // 复制分享链接
        copyShareLink: function() {
            var input = document.getElementById('share-link');
            input.select();
            document.execCommand('copy');
            alert('链接已复制到剪贴板');
        },
        
        // 下载文件
        downloadFile: function(file) {
            // 这里需要实现文件下载功能
            // 由于安全限制，可能需要通过其他方式实现
            alert('文件下载功能需要 WebDAV 客户端支持。您可以通过 WebDAV 访问地址直接访问文件。');
        },
        
        // 返回上一级
        goUp: function() {
            if (this.currentPath !== '/') {
                this.navigateTo('..', false);
            }
        },
        
        // 返回根目录
        goHome: function() {
            this.currentPath = '/';
            this.pathHistory = ['/'];
            this.loadDirectory();
        },
        
        // 刷新目录
        refreshDir: function() {
            this.loadDirectory();
        },
        
        // 启用按钮
        enableButtons: function() {
            document.getElementById('up-btn').disabled = false;
            document.getElementById('home-btn').disabled = false;
            document.getElementById('refresh-btn').disabled = false;
            document.getElementById('share-btn').disabled = true;
        },
        
        // 重置UI
        resetUI: function() {
            document.getElementById('remote-info').style.display = 'none';
            document.getElementById('file-table').style.display = 'none';
            document.getElementById('empty-dir').style.display = 'none';
            document.getElementById('loading').style.display = 'block';
            document.getElementById('loading').innerHTML = '请先选择网盘账户';
            
            document.getElementById('up-btn').disabled = true;
            document.getElementById('home-btn').disabled = true;
            document.getElementById('refresh-btn').disabled = true;
            document.getElementById('share-btn').disabled = true;
            document.getElementById('share-result').style.display = 'none';
            document.getElementById('share-path').value = '';
            
            this.currentRemote = null;
            this.selectedFile = null;
        },
        
        // 格式化文件大小
        formatFileSize: function(bytes) {
            if (bytes === 0) return '0 B';
            var k = 1024;
            var sizes = ['B', 'KB', 'MB', 'GB', 'TB'];
            var i = Math.floor(Math.log(bytes) / Math.log(k));
            return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i];
        }
    };
    
    // 页面加载完成后初始化
    window.addEventListener('load', function() {
        FileBrowser.init();
    });
    
    // 暴露到全局
    window.FileBrowser = FileBrowser;
    
})();
