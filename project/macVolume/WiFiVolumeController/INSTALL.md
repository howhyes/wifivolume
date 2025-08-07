# WiFi Volume Controller 安装指南

本指南将帮助您在 macOS 上安装和配置 WiFi Volume Controller。

## 系统要求

### 最低要求
- **操作系统**: macOS 10.15 (Catalina) 或更高版本
- **硬件**: 支持 WiFi 的 Mac 设备
- **存储空间**: 至少 50MB 可用空间
- **权限**: 管理员权限（用于首次授权）

### 推荐配置
- **操作系统**: macOS 11.0 (Big Sur) 或更高版本
- **内存**: 4GB RAM 或更多
- **网络**: 稳定的 WiFi 连接

## 安装方法

### 方法一：使用 DMG 安装包（推荐）

#### 1. 下载安装包

从以下位置下载最新版本：
- [GitHub Releases](https://github.com/your-repo/wifi-volume-controller/releases)
- [官方网站](https://your-website.com/download)

下载文件：`WiFiVolumeController-v1.0.0.dmg`

#### 2. 安装应用

1. **打开 DMG 文件**
   - 双击下载的 DMG 文件
   - 如果出现安全警告，请参考下面的"安全设置"部分

2. **拖拽安装**
   - 将 `WiFi Volume Controller.app` 拖拽到 `Applications` 文件夹
   - 等待复制完成

3. **弹出 DMG**
   - 右键点击桌面上的 DMG 图标
   - 选择"推出"

#### 3. 首次启动

1. **启动应用**
   - 在 Launchpad 中找到 "WiFi Volume Controller"
   - 或在 Applications 文件夹中双击应用图标

2. **处理安全提示**
   - 如果出现"无法打开，因为无法验证开发者"的提示：
     - 打开"系统偏好设置" > "安全性与隐私" > "通用"
     - 点击"仍要打开"按钮
   - 或者右键点击应用，选择"打开"

### 方法二：从源码构建

#### 1. 准备开发环境

```bash
# 检查 Xcode 是否已安装
xcode-select --version

# 如果未安装，请从 App Store 安装 Xcode
```

#### 2. 获取源码

```bash
# 克隆仓库
git clone https://github.com/your-repo/wifi-volume-controller.git
cd wifi-volume-controller/WiFiVolumeController
```

#### 3. 构建应用

```bash
# 使用 Xcode 构建
xcodebuild -project WiFiVolumeController.xcodeproj \
           -scheme WiFiVolumeController \
           -configuration Release \
           -derivedDataPath ./build \
           build

# 或者使用构建脚本
./Scripts/build_and_sign.sh --build
```

#### 4. 安装构建的应用

```bash
# 复制到 Applications 文件夹
cp -R ./build/Build/Products/Release/WiFiVolumeController.app /Applications/
```

## 首次配置

### 1. 权限授予

应用首次启动时需要以下权限：

#### 位置权限
- **目的**: 获取 WiFi 网络信息
- **操作**: 点击"允许"按钮
- **说明**: 应用不会记录您的位置，仅用于识别 WiFi 网络

#### 通知权限
- **目的**: 显示音量调整通知
- **操作**: 点击"允许"按钮（可选）
- **说明**: 如果拒绝，可以在设置中禁用通知功能

### 2. 基本设置

1. **启动应用**
   - 应用启动后会在菜单栏显示音量图标
   - 如果没有看到图标，请检查菜单栏是否有足够空间

2. **创建第一个配置**
   - 点击菜单栏图标
   - 选择"为当前网络创建配置..."
   - 输入期望的音量级别（0-100）
   - 点击"确定"保存

3. **启用监控**
   - 在菜单中点击"启用监控"
   - 图标状态会显示监控已激活

### 3. 高级配置

#### 打开配置窗口
- 点击菜单栏图标
- 选择"管理配置..."
- 或使用快捷键 `⌘+,`

#### 应用设置
在配置窗口底部可以设置：
- **启用WiFi监控**: 控制自动监控功能
- **显示通知**: 控制音量调整通知
- **开机启动**: 设置开机自动启动

## 安全设置

### Gatekeeper 设置

如果遇到"无法打开应用"的问题：

#### 方法一：临时允许
1. 打开"系统偏好设置"
2. 进入"安全性与隐私" > "通用"
3. 在底部找到被阻止的应用信息
4. 点击"仍要打开"

#### 方法二：右键打开
1. 右键点击应用图标
2. 选择"打开"
3. 在弹出的对话框中点击"打开"

#### 方法三：命令行允许
```bash
# 允许特定应用
sudo spctl --add /Applications/WiFiVolumeController.app

# 或临时禁用 Gatekeeper（不推荐）
sudo spctl --master-disable
```

### 隐私权限设置

#### 位置服务
1. 打开"系统偏好设置"
2. 进入"安全性与隐私" > "隐私"
3. 选择"位置服务"
4. 确保 "WiFi Volume Controller" 已启用

#### 通知权限
1. 打开"系统偏好设置"
2. 进入"通知"
3. 找到 "WiFi Volume Controller"
4. 根据需要配置通知样式

## 卸载指南

### 完全卸载

1. **退出应用**
   - 点击菜单栏图标
   - 选择"退出"

2. **删除应用文件**
   ```bash
   # 删除应用
   rm -rf /Applications/WiFiVolumeController.app
   
   # 删除配置文件
   defaults delete com.example.wifivolume
   
   # 删除日志文件
   rm -f ~/Documents/WiFiVolumeController.log*
   ```

3. **清理启动项**（如果设置了开机启动）
   - 打开"系统偏好设置" > "用户与群组"
   - 选择"登录项"
   - 移除 "WiFi Volume Controller"

### 保留配置卸载

如果只想删除应用但保留配置：

```bash
# 仅删除应用文件
rm -rf /Applications/WiFiVolumeController.app
```

重新安装时配置会自动恢复。

## 故障排除

### 安装问题

#### 问题：DMG 文件无法打开
**解决方案**:
```bash
# 检查文件完整性
shasum -a 256 WiFiVolumeController.dmg

# 重新下载文件
# 检查网络连接
```

#### 问题：应用无法复制到 Applications
**解决方案**:
- 确保有管理员权限
- 检查磁盘空间是否充足
- 尝试手动复制：
  ```bash
  sudo cp -R "/Volumes/WiFi Volume Controller/WiFi Volume Controller.app" /Applications/
  ```

#### 问题：构建失败
**解决方案**:
- 确保 Xcode 版本兼容
- 清理构建缓存：
  ```bash
  xcodebuild clean -project WiFiVolumeController.xcodeproj
  ```
- 检查依赖项是否完整

### 运行问题

#### 问题：应用启动后立即退出
**解决方案**:
1. 检查系统日志：
   ```bash
   log show --predicate 'process == "WiFiVolumeController"' --last 1h
   ```
2. 检查应用日志：
   ```bash
   cat ~/Documents/WiFiVolumeController.log
   ```
3. 重置权限：
   ```bash
   tccutil reset All com.example.wifivolume
   ```

#### 问题：菜单栏图标不显示
**解决方案**:
- 检查菜单栏空间是否充足
- 重启应用
- 检查系统偏好设置中的菜单栏设置

### 权限问题

#### 问题：无法获取 WiFi 信息
**解决方案**:
1. 重新授予位置权限：
   - 系统偏好设置 > 安全性与隐私 > 隐私 > 位置服务
   - 移除应用，然后重新添加

2. 重启位置服务：
   ```bash
   sudo launchctl unload /System/Library/LaunchDaemons/com.apple.locationd.plist
   sudo launchctl load /System/Library/LaunchDaemons/com.apple.locationd.plist
   ```

#### 问题：音量控制不工作
**解决方案**:
- 检查音频设备是否正常
- 尝试手动调整系统音量
- 重启音频服务：
  ```bash
  sudo killall coreaudiod
  ```

## 更新指南

### 自动更新检查

应用会定期检查更新（如果启用）：
- 在菜单中选择"检查更新..."
- 或在配置窗口中查看更新状态

### 手动更新

1. **下载新版本**
   - 从官方渠道下载最新版本

2. **备份配置**（可选）
   ```bash
   defaults export com.example.wifivolume ~/wifi-volume-backup.plist
   ```

3. **安装新版本**
   - 按照正常安装流程操作
   - 配置会自动保留

4. **恢复配置**（如果需要）
   ```bash
   defaults import com.example.wifivolume ~/wifi-volume-backup.plist
   ```

## 技术支持

如果遇到安装或使用问题：

1. **查看文档**
   - 阅读 [README.md](README.md)
   - 查看 [FAQ](FAQ.md)

2. **收集信息**
   - macOS 版本：`sw_vers`
   - 应用版本：在"关于"菜单中查看
   - 错误日志：`~/Documents/WiFiVolumeController.log`

3. **获取帮助**
   - [GitHub Issues](https://github.com/your-repo/wifi-volume-controller/issues)
   - [社区讨论](https://github.com/your-repo/wifi-volume-controller/discussions)
   - 邮件支持：support@your-domain.com

---

安装完成后，请查看 [README.md](README.md) 了解详细的使用说明。