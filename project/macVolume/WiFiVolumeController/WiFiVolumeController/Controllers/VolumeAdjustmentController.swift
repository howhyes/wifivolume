import Foundation

// MARK: - 音量调整控制器
class VolumeAdjustmentController: WiFiMonitorDelegate {
    
    // MARK: - Properties
    private let wifiMonitorService: WiFiMonitorService
    private let volumeControlService: VolumeControlServiceProtocol
    private let configurationManager: ConfigurationManagerProtocol
    private let notificationService: NotificationServiceProtocol
    
    private var isMonitoring = false
    
    // MARK: - Initialization
    init(wifiMonitorService: WiFiMonitorService,
         volumeControlService: VolumeControlServiceProtocol,
         configurationManager: ConfigurationManagerProtocol,
         notificationService: NotificationServiceProtocol) {
        
        self.wifiMonitorService = wifiMonitorService
        self.volumeControlService = volumeControlService
        self.configurationManager = configurationManager
        self.notificationService = notificationService
        
        // 设置WiFi监控代理
        self.wifiMonitorService.delegate = self
    }
    
    // MARK: - Public Methods
    
    func startMonitoring() {
        guard !isMonitoring else { return }
        
        Logger.logInfo("开始音量调整监控")
        isMonitoring = true
        wifiMonitorService.startMonitoring()
    }
    
    func stopMonitoring() {
        guard isMonitoring else { return }
        
        Logger.logInfo("停止音量调整监控")
        isMonitoring = false
        wifiMonitorService.stopMonitoring()
    }
    
    func toggleMonitoring() {
        if isMonitoring {
            stopMonitoring()
        } else {
            startMonitoring()
        }
    }
    
    func isMonitoringEnabled() -> Bool {
        return isMonitoring
    }
    
    // MARK: - WiFiMonitorDelegate
    
    func wifiDidConnect(to networkName: String) {
        Logger.logInfo("检测到WiFi连接: \(networkName)")
        
        // 查找该网络的配置
        guard let config = configurationManager.getConfiguration(for: networkName) else {
            Logger.logInfo("未找到网络 \(networkName) 的音量配置")
            return
        }
        
        Logger.logInfo("找到网络 \(networkName) 的配置，目标音量: \(Int(config.volumeLevel * 100))%")
        
        // 获取当前音量用于比较
        let currentVolume = volumeControlService.getCurrentVolume() ?? 0.0
        Logger.logDebug("当前音量: \(Int(currentVolume * 100))%")
        
        // 设置音量
        switch volumeControlService.setVolume(config.volumeLevel) {
        case .success:
            Logger.logInfo("音量调整成功: \(networkName) -> \(Int(config.volumeLevel * 100))%")
            
            // 发送成功通知
            let settings = configurationManager.getAppSettings()
            if settings.showNotifications {
                notificationService.sendVolumeChangeNotification(
                    networkName: networkName,
                    volume: config.volumeLevel
                )
            }
            
            // 通知UI更新音量显示
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .volumeDidChange, object: config.volumeLevel)
            }
            
        case .failure(let error):
            Logger.logError(error)
            
            // 发送错误通知
            let settings = configurationManager.getAppSettings()
            if settings.showNotifications {
                notificationService.sendErrorNotification(
                    message: "无法调整音量：\(error.localizedDescription)"
                )
            }
        }
    }
    
    func wifiDidDisconnect() {
        Logger.logInfo("检测到WiFi断开连接")
        
        // 可以在这里实现断开连接时的特殊处理
        // 比如恢复到默认音量或显示通知
        
        let settings = configurationManager.getAppSettings()
        if settings.showNotifications {
            notificationService.sendWiFiConnectionNotification(
                networkName: "WiFi",
                connected: false
            )
        }
    }
    
    func wifiMonitoringDidFail(with error: WiFiVolumeError) {
        Logger.logError(error)
        
        let settings = configurationManager.getAppSettings()
        if settings.showNotifications {
            notificationService.sendErrorNotification(message: error.localizedDescription)
        }
    }
    
    // MARK: - Additional Public Methods
    
    /// 手动调整当前网络的音量
    func adjustVolumeForCurrentNetwork() {
        Logger.logInfo("手动调整当前网络音量")
        
        guard let currentNetwork = wifiMonitorService.getCurrentNetworkName() else {
            Logger.logWarning("当前未连接WiFi网络")
            
            let settings = configurationManager.getAppSettings()
            if settings.showNotifications {
                notificationService.sendErrorNotification(message: "当前未连接WiFi网络")
            }
            return
        }
        
        // 触发音量调整
        wifiDidConnect(to: currentNetwork)
    }
    
    /// 获取当前网络信息和配置状态
    func getCurrentNetworkStatus() -> (networkName: String?, hasConfig: Bool, currentVolume: Float?) {
        let networkName = wifiMonitorService.getCurrentNetworkName()
        let hasConfig = networkName != nil ? configurationManager.hasConfiguration(for: networkName!) : false
        
        // 返回系统当前的真实音量
        let currentVolume = volumeControlService.getCurrentVolume()
        
        return (networkName, hasConfig, currentVolume)
    }
    
    /// 获取当前网络的配置音量
    func getCurrentNetworkConfiguredVolume() -> Float? {
        guard let networkName = wifiMonitorService.getCurrentNetworkName(),
              let config = configurationManager.getConfiguration(for: networkName) else {
            return nil
        }
        
        return config.volumeLevel
    }
    
    /// 获取系统当前实际音量
    func getSystemCurrentVolume() -> Float? {
        return volumeControlService.getCurrentVolume()
    }
    
    /// 为当前网络创建配置
    func createConfigurationForCurrentNetwork(volumeLevel: Float) -> Result<Void, WiFiVolumeError> {
        Logger.logInfo("为当前网络创建配置，音量: \(Int(volumeLevel * 100))%")
        
        guard let networkName = wifiMonitorService.getCurrentNetworkName() else {
            Logger.logWarning("当前未连接WiFi网络")
            return .failure(.networkNotFound)
        }
        
        let config = WiFiVolumeConfig(networkName: networkName, volumeLevel: volumeLevel)
        
        switch configurationManager.saveConfiguration(config) {
        case .success:
            Logger.logInfo("配置创建成功: \(networkName)")
            
            // 立即应用新配置
            let _ = volumeControlService.setVolume(volumeLevel)
            
            let settings = configurationManager.getAppSettings()
            if settings.showNotifications {
                notificationService.sendInfoNotification(
                    title: "配置已创建",
                    message: "已为 \(networkName) 创建音量配置"
                )
            }
            
            return .success(())
            
        case .failure(let error):
            Logger.logError(error)
            return .failure(error)
        }
    }
    
    /// 删除当前网络的配置
    func deleteConfigurationForCurrentNetwork() -> Result<Void, WiFiVolumeError> {
        Logger.logInfo("删除当前网络的配置")
        
        guard let networkName = wifiMonitorService.getCurrentNetworkName() else {
            Logger.logWarning("当前未连接WiFi网络")
            return .failure(.networkNotFound)
        }
        
        switch configurationManager.deleteConfiguration(for: networkName) {
        case .success:
            Logger.logInfo("配置删除成功: \(networkName)")
            
            let settings = configurationManager.getAppSettings()
            if settings.showNotifications {
                notificationService.sendInfoNotification(
                    title: "配置已删除",
                    message: "已删除 \(networkName) 的音量配置"
                )
            }
            
            return .success(())
            
        case .failure(let error):
            Logger.logError(error)
            return .failure(error)
        }
    }
    
    /// 获取所有配置的摘要信息
    func getConfigurationsSummary() -> [(networkName: String, volumeLevel: Float)] {
        let configurations = configurationManager.getAllConfigurations()
        return configurations.map { ($0.networkName, $0.volumeLevel) }
    }
    
    /// 测试音量控制功能
    func testVolumeControl(volume: Float) -> Result<Void, WiFiVolumeError> {
        Logger.logInfo("测试音量控制: \(Int(volume * 100))%")
        
        // 获取设备诊断信息
        let diagnostics = volumeControlService.getDeviceDiagnostics()
        Logger.logDebug("设备诊断: \(diagnostics)")
        
        let result = volumeControlService.setVolume(volume)
        
        switch result {
        case .success:
            Logger.logInfo("音量测试成功")
            
            // 验证音量是否实际改变并更新UI
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                let newVolume = self.volumeControlService.getCurrentVolume()
                Logger.logDebug("测试后实际音量: \(newVolume ?? -1)")
                NotificationCenter.default.post(name: .volumeDidChange, object: newVolume)
            }
            
            let settings = configurationManager.getAppSettings()
            if settings.showNotifications {
                notificationService.sendInfoNotification(
                    title: "音量测试",
                    message: "音量已设置为 \(Int(volume * 100))%"
                )
            }
            
        case .failure(let error):
            Logger.logError(error)
        }
        
        return result
    }
    
    /// 获取音量诊断信息（用于调试）
    func getVolumeDiagnostics() -> [String: Any] {
        let diagnostics = volumeControlService.getDeviceDiagnostics()
        let currentVolume = volumeControlService.getCurrentVolume()
        
        return [
            "volumeDiagnostics": diagnostics,
            "currentVolume": currentVolume ?? -1.0,
            "timestamp": Date().timeIntervalSince1970
        ]
    }
    
    /// 强制重新检查WiFi状态
    func forceWiFiCheck() {
        Logger.logInfo("强制重新检查WiFi状态")
        wifiMonitorService.forceNetworkCheck()
    }
    
    /// 获取系统状态信息（用于调试）
    func getSystemStatus() -> (wifiEnabled: Bool, monitoringActive: Bool, configCount: Int) {
        let wifiEnabled = wifiMonitorService.isWiFiEnabled()
        let configCount = configurationManager.getConfigurationCount()
        
        return (wifiEnabled, isMonitoring, configCount)
    }
}