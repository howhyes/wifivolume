import Cocoa
import CoreWLAN
import UserNotifications

@main
class AppDelegate: NSObject, NSApplicationDelegate {
    
    // MARK: - Properties
    private var wifiMonitorService: WiFiMonitorService?
    private var volumeControlService: VolumeControlService?
    private var configurationManager: ConfigurationManager?
    private var notificationService: NotificationService?
    private var volumeAdjustmentController: VolumeAdjustmentController?
    private var menuBarManager: MenuBarManager?
    
    // MARK: - Application Lifecycle
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        Logger.logInfo("WiFi Volume Controller 启动")
        
        // 初始化服务组件
        initializeServices()
        
        // 设置菜单栏
        setupMenuBar()
        
        // 请求必要权限
        requestPermissions()
        
        // 开始监控
        startMonitoring()
        
        Logger.logInfo("应用初始化完成")
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        Logger.logInfo("WiFi Volume Controller 即将退出")
        
        // 停止监控
        volumeAdjustmentController?.stopMonitoring()
        
        Logger.logInfo("应用已退出")
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // 当用户点击Dock图标时显示配置窗口
        menuBarManager?.showConfigurationWindow()
        return true
    }
    
    // MARK: - Private Methods
    
    private func initializeServices() {
        // 初始化配置管理器
        configurationManager = ConfigurationManager()
        
        // 初始化音量控制服务
        volumeControlService = VolumeControlService()
        
        // 初始化通知服务
        notificationService = NotificationService()
        
        // 初始化WiFi监控服务
        wifiMonitorService = WiFiMonitorService()
        
        // 初始化业务逻辑控制器
        if let wifiService = wifiMonitorService,
           let volumeService = volumeControlService,
           let configManager = configurationManager,
           let notificationService = notificationService {
            
            volumeAdjustmentController = VolumeAdjustmentController(
                wifiMonitorService: wifiService,
                volumeControlService: volumeService,
                configurationManager: configManager,
                notificationService: notificationService
            )
        }
    }
    
    private func setupMenuBar() {
        if let configManager = configurationManager,
           let volumeController = volumeAdjustmentController {
            
            menuBarManager = MenuBarManager(
                configurationManager: configManager,
                volumeAdjustmentController: volumeController
            )
            menuBarManager?.setupMenuBar()
        }
    }
    
    private func requestPermissions() {
        // 请求通知权限
        notificationService?.requestPermission { granted in
            DispatchQueue.main.async {
                if granted {
                    Logger.logInfo("通知权限已获得")
                } else {
                    Logger.logWarning("通知权限被拒绝")
                }
            }
        }
        
        // 请求位置权限（用于WiFi访问）
        requestLocationPermission()
    }
    
    private func requestLocationPermission() {
        // 在macOS中，访问WiFi信息需要位置权限
        // 这里我们会在WiFiMonitorService中处理具体的权限请求
        Logger.logInfo("准备请求位置权限以访问WiFi信息")
    }
    
    private func startMonitoring() {
        guard let controller = volumeAdjustmentController else {
            Logger.logError(WiFiVolumeError.serviceUnavailable)
            return
        }
        
        let settings = configurationManager?.getAppSettings() ?? AppSettings.default
        if settings.isMonitoringEnabled {
            controller.startMonitoring()
            Logger.logInfo("WiFi监控已启动")
        } else {
            Logger.logInfo("WiFi监控已禁用")
        }
    }
}