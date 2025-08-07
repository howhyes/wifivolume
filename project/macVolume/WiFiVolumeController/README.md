# WiFi Volume Controller

一个智能的 macOS 应用程序，可以根据连接的 WiFi 网络自动调整系统音量。

## 功能特性

- 🔊 **自动音量调整**: 根据连接的 WiFi 网络自动设置音量
- 📶 **WiFi 监控**: 实时监控 WiFi 连接状态变化
- ⚙️ **灵活配置**: 为不同网络设置不同的音量级别
- 🔔 **智能通知**: 音量调整时的可选通知提醒
- 🎛️ **菜单栏控制**: 便捷的菜单栏界面进行快速操作
- 📋 **配置管理**: 直观的配置窗口管理所有网络设置
- 🚀 **开机启动**: 可选的开机自动启动功能

## 系统要求

- macOS 10.15 (Catalina) 或更高版本
- 支持 WiFi 的 Mac 设备
- 管理员权限（首次运行时需要授权）

## 安装方法

### 方法一：下载 DMG 安装包

1. 从 [Releases](https://github.com/your-repo/wifi-volume-controller/releases) 页面下载最新的 `WiFiVolumeController.dmg`
2. 双击 DMG 文件打开
3. 将 `WiFi Volume Controller.app` 拖拽到 `Applications` 文件夹
4. 在 Launchpad 或 Applications 文件夹中找到并启动应用

### 方法二：从源码构建

```bash
# 克隆仓库
git clone https://github.com/your-repo/wifi-volume-controller.git
cd wifi-volume-controller/WiFiVolumeController

# 使用 Xcode 打开项目
open WiFiVolumeController.xcodeproj

# 或使用命令行构建
xcodebuild -project WiFiVolumeController.xcodeproj -scheme WiFiVolumeController -configuration Release build
```

## 首次使用

### 1. 启动应用

首次启动时，应用会请求以下权限：

- **位置权限**: 用于获取 WiFi 网络信息
- **通知权限**: 用于显示音量调整通知（可选）

请点击"允许"以确保应用正常工作。

### 2. 配置网络

1. 点击菜单栏中的音量图标
2. 选择"管理配置..."打开配置窗口
3. 点击"添加"按钮创建新的网络配置
4. 输入网络名称和期望的音量级别（0-100）
5. 点击"确定"保存配置

### 3. 启用监控

在菜单栏中点击"启用监控"开始自动音量调整功能。

## 使用指南

### 菜单栏功能

应用启动后会在菜单栏显示一个音量图标，点击可访问以下功能：

- **当前网络**: 显示当前连接的 WiFi 网络和配置状态
- **当前音量**: 显示当前系统音量
- **启用/停用监控**: 切换自动音量调整功能
- **调整当前网络音量**: 手动应用当前网络的音量设置
- **为当前网络创建配置**: 快速为当前网络创建音量配置
- **网络配置**: 查看所有已配置的网络
- **管理配置**: 打开配置管理窗口
- **测试**: 音量测试和系统检查功能

### 配置管理窗口

配置窗口提供完整的网络配置管理功能：

#### 配置列表
- 显示所有已配置的网络
- 包含网络名称、音量设置和最后更新时间
- 支持排序和搜索

#### 配置操作
- **添加**: 创建新的网络配置
- **编辑**: 修改现有配置
- **删除**: 删除不需要的配置
- **刷新**: 重新加载配置列表

#### 应用设置
- **启用WiFi监控**: 控制自动监控功能
- **显示通知**: 控制音量调整时的通知
- **开机启动**: 设置应用开机自动启动

### 高级功能

#### 音量测试
在菜单栏的"测试"子菜单中，可以：
- 测试不同音量级别（静音、25%、50%、75%、100%）
- 强制检查 WiFi 状态
- 验证系统功能

#### 快速操作
- **⌘+M**: 切换监控状态
- **⌘+A**: 调整当前网络音量
- **⌘+C**: 为当前网络创建配置
- **⌘+,**: 打开配置窗口

## 故障排除

### 常见问题

#### 1. 应用无法获取 WiFi 信息

**症状**: 菜单显示"当前网络: 未连接"，但实际已连接 WiFi

**解决方案**:
- 确保已授予位置权限
- 在"系统偏好设置" > "安全性与隐私" > "隐私" > "位置服务"中启用应用权限
- 重启应用

#### 2. 音量调整不生效

**症状**: 配置已创建但音量没有自动调整

**解决方案**:
- 检查监控是否已启用
- 确认当前网络有对应的配置
- 检查系统音量控制权限
- 尝试手动调整测试

#### 3. 通知不显示

**症状**: 音量调整时没有通知

**解决方案**:
- 检查应用设置中的"显示通知"选项
- 在"系统偏好设置" > "通知"中启用应用通知
- 确认通知权限已授予

#### 4. 应用无法启动

**症状**: 双击应用图标没有反应

**解决方案**:
- 检查 macOS 版本是否符合要求
- 在"系统偏好设置" > "安全性与隐私" > "通用"中允许应用运行
- 如果显示"无法验证开发者"，请联系开发者获取签名版本

### 重置应用

如果遇到严重问题，可以重置应用：

1. 退出应用
2. 删除配置文件：
   ```bash
   defaults delete com.example.wifivolume
   ```
3. 重新启动应用

### 日志查看

应用会记录详细的运行日志，位置：
```
~/Documents/WiFiVolumeController.log
```

如需技术支持，请提供此日志文件。

## 隐私和安全

### 数据收集

本应用：
- ✅ 仅在本地存储配置数据
- ✅ 不收集或传输个人信息
- ✅ 不连接外部服务器
- ✅ 开源代码，可审查

### 权限使用

- **位置权限**: 仅用于获取 WiFi 网络名称，不记录位置信息
- **音频权限**: 仅用于控制系统音量
- **通知权限**: 仅用于显示音量调整通知

## 技术支持

### 获取帮助

- 📖 查看本文档的故障排除部分
- 🐛 在 [GitHub Issues](https://github.com/your-repo/wifi-volume-controller/issues) 报告问题
- 💬 参与 [Discussions](https://github.com/your-repo/wifi-volume-controller/discussions) 讨论

### 报告问题

报告问题时，请提供：
- macOS 版本
- 应用版本
- 详细的问题描述
- 重现步骤
- 相关日志文件

## 开发和贡献

### 开发环境设置

```bash
# 克隆仓库
git clone https://github.com/your-repo/wifi-volume-controller.git
cd wifi-volume-controller

# 安装依赖（如果有）
# 本项目主要使用系统框架，无需额外依赖

# 打开项目
open WiFiVolumeController/WiFiVolumeController.xcodeproj
```

### 项目结构

```
WiFiVolumeController/
├── WiFiVolumeController/           # 主应用代码
│   ├── AppDelegate.swift          # 应用入口
│   ├── Models/                    # 数据模型
│   ├── Services/                  # 核心服务
│   ├── Controllers/               # 业务逻辑控制器
│   ├── UI/                        # 用户界面
│   └── Utils/                     # 工具类
├── WiFiVolumeControllerTests/     # 单元测试
├── Scripts/                       # 构建和部署脚本
└── README.md                      # 本文档
```

### 贡献指南

1. Fork 项目
2. 创建功能分支 (`git checkout -b feature/AmazingFeature`)
3. 提交更改 (`git commit -m 'Add some AmazingFeature'`)
4. 推送到分支 (`git push origin feature/AmazingFeature`)
5. 创建 Pull Request

## 许可证

本项目采用 MIT 许可证。详见 [LICENSE](LICENSE) 文件。

## 更新日志

### v1.0.0 (2024-XX-XX)
- 🎉 首次发布
- ✨ 基本的 WiFi 音量控制功能
- 🎛️ 菜单栏界面
- ⚙️ 配置管理窗口
- 🔔 通知支持
- 📱 完整的用户界面

## 致谢

感谢所有贡献者和测试用户的支持！

---

**WiFi Volume Controller** - 让您的 Mac 音量更智能 🎵