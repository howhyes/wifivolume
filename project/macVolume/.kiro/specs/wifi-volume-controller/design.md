# 设计文档

## 概述

WiFi音量控制器是一个macOS菜单栏应用程序，使用Swift和AppKit框架开发。应用程序将持续监控Wi-Fi连接状态，当检测到连接到预配置的网络时自动调整系统音量。应用采用轻量级设计，主要在后台运行，通过菜单栏图标提供用户界面。

## 架构

### 系统架构图

```mermaid
graph TB
    A[MenuBar App] --> B[WiFi Monitor Service]
    A --> C[Volume Control Service]
    A --> D[Configuration Manager]
    A --> E[Notification Service]
    
    B --> F[Core WLAN Framework]
    C --> G[Core Audio Framework]
    D --> H[UserDefaults]
    E --> I[UserNotifications Framework]
    
    B -.-> J[WiFi Status Change Event]
    J --> K[Volume Adjustment Logic]
    K --> C
    K --> E
```

### 应用程序流程

1. 应用启动时初始化所有服务
2. WiFi监控服务开始监听网络状态变化
3. 当检测到Wi-Fi变化时，触发音量调整逻辑
4. 根据配置调整音量并发送通知
5. 用户可通过菜单栏界面管理配置

## 组件和接口

### 1. 主应用程序 (AppDelegate)

**职责:**
- 应用程序生命周期管理
- 初始化所有服务组件
- 管理菜单栏图标和菜单

**接口:**
```swift
class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification)
    func applicationWillTerminate(_ notification: Notification)
}
```

### 2. WiFi监控服务 (WiFiMonitorService)

**职责:**
- 监控Wi-Fi连接状态变化
- 获取当前连接的网络信息
- 通知其他组件网络状态变化

**接口:**
```swift
protocol WiFiMonitorDelegate: AnyObject {
    func wifiDidConnect(to networkName: String)
    func wifiDidDisconnect()
}

class WiFiMonitorService {
    weak var delegate: WiFiMonitorDelegate?
    func startMonitoring()
    func stopMonitoring()
    func getCurrentNetworkName() -> String?
}
```

### 3. 音量控制服务 (VolumeControlService)

**职责:**
- 获取和设置系统音量
- 处理音量调整操作

**接口:**
```swift
class VolumeControlService {
    func getCurrentVolume() -> Float
    func setVolume(_ volume: Float) -> Bool
}
```

### 4. 配置管理器 (ConfigurationManager)

**职责:**
- 管理Wi-Fi网络和音量配置
- 数据持久化
- 提供配置的CRUD操作

**接口:**
```swift
struct WiFiVolumeConfig {
    let networkName: String
    let volumeLevel: Float
}

class ConfigurationManager {
    func saveConfiguration(_ config: WiFiVolumeConfig)
    func getConfiguration(for networkName: String) -> WiFiVolumeConfig?
    func getAllConfigurations() -> [WiFiVolumeConfig]
    func deleteConfiguration(for networkName: String)
}
```

### 5. 通知服务 (NotificationService)

**职责:**
- 发送系统通知
- 管理通知权限

**接口:**
```swift
class NotificationService {
    func requestPermission()
    func sendVolumeChangeNotification(networkName: String, volume: Float)
    func sendErrorNotification(message: String)
}
```

### 6. 音量调整逻辑控制器 (VolumeAdjustmentController)

**职责:**
- 协调Wi-Fi监控和音量控制
- 实现业务逻辑

**接口:**
```swift
class VolumeAdjustmentController: WiFiMonitorDelegate {
    func wifiDidConnect(to networkName: String)
    func wifiDidDisconnect()
    func toggleMonitoring()
    func isMonitoringEnabled() -> Bool
}
```

### 7. 用户界面组件

#### 菜单栏管理器 (MenuBarManager)
```swift
class MenuBarManager {
    func setupMenuBar()
    func updateMenuItems()
    func showConfigurationWindow()
}
```

#### 配置窗口 (ConfigurationWindowController)
```swift
class ConfigurationWindowController: NSWindowController {
    func showWindow()
    func addConfiguration()
    func editConfiguration(_ config: WiFiVolumeConfig)
    func deleteConfiguration(_ config: WiFiVolumeConfig)
}
```

## 数据模型

### WiFi配置模型
```swift
struct WiFiVolumeConfig: Codable {
    let id: UUID
    let networkName: String
    let volumeLevel: Float // 0.0 - 1.0
    let createdAt: Date
    let updatedAt: Date
}
```

### 应用设置模型
```swift
struct AppSettings: Codable {
    var isMonitoringEnabled: Bool
    var showNotifications: Bool
    var launchAtStartup: Bool
}
```

## 错误处理

### 错误类型定义
```swift
enum WiFiVolumeError: Error {
    case wifiAccessDenied
    case volumeControlFailed
    case configurationCorrupted
    case networkNotFound
}
```

### 错误处理策略

1. **Wi-Fi访问权限错误**: 显示权限请求对话框，引导用户到系统设置
2. **音量控制失败**: 记录错误日志，显示用户通知，继续监控
3. **配置文件损坏**: 备份损坏文件，创建新的默认配置
4. **网络连接问题**: 继续重试监控，不中断应用运行

### 日志记录
```swift
class Logger {
    static func logInfo(_ message: String)
    static func logWarning(_ message: String)
    static func logError(_ error: Error)
}
```

## 测试策略

### 单元测试
- **ConfigurationManager**: 测试配置的保存、读取、删除操作
- **VolumeControlService**: 测试音量获取和设置功能
- **VolumeAdjustmentController**: 测试业务逻辑和Wi-Fi事件处理

### 集成测试
- **Wi-Fi监控集成**: 测试Wi-Fi状态变化检测
- **音量调整集成**: 测试完整的Wi-Fi变化到音量调整流程
- **通知集成**: 测试通知发送和显示

### 用户界面测试
- **菜单栏交互**: 测试菜单项点击和状态更新
- **配置窗口**: 测试配置的添加、编辑、删除操作
- **错误处理界面**: 测试错误对话框和用户引导

### 性能测试
- **内存使用**: 确保后台运行时内存占用合理
- **CPU使用**: 确保Wi-Fi监控不会过度消耗CPU
- **响应时间**: 测试Wi-Fi变化到音量调整的延迟

### 兼容性测试
- 测试不同macOS版本的兼容性（macOS 11.0+）
- 测试不同Wi-Fi硬件的兼容性
- 测试各种网络环境下的稳定性

## 安全考虑

1. **权限管理**: 请求必要的系统权限（Wi-Fi访问、音频控制）
2. **数据保护**: 配置数据存储在用户的私有目录
3. **网络隐私**: 只读取Wi-Fi网络名称，不访问网络流量
4. **代码签名**: 使用Apple开发者证书签名应用

## 部署和分发

1. **构建配置**: 使用Xcode Release配置
2. **代码签名**: 配置开发者证书和Provisioning Profile
3. **公证**: 通过Apple公证服务验证应用安全性
4. **分发方式**: 
   - 直接分发DMG文件
   - 可选择提交到Mac App Store

## 性能优化

1. **后台运行优化**: 使用高效的Wi-Fi监控机制，避免轮询
2. **内存管理**: 及时释放不需要的资源
3. **启动优化**: 延迟加载非关键组件
4. **电池优化**: 最小化后台活动对电池的影响