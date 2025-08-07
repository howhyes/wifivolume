import Cocoa
import Foundation

// MARK: - 菜单栏管理器
class MenuBarManager: NSObject {
    
    // MARK: - Properties
    private let configurationManager: ConfigurationManagerProtocol
    private let volumeAdjustmentController: VolumeAdjustmentController
    
    private var statusItem: NSStatusItem?
    private var configurationWindowController: ConfigurationWindowController?
    
    // 菜单项引用
    private var monitoringToggleItem: NSMenuItem?
    private var currentNetworkItem: NSMenuItem?
    private var volumeInfoItem: NSMenuItem?
    private var configurationsSubmenu: NSMenu?
    
    // 性能优化：缓存上次的状态，避免不必要的UI更新
    private var lastNetworkName: String?
    private var lastHasConfig: Bool = false
    private var lastVolume: Float?
    private var lastMonitoringState: Bool = false
    private var lastConfigCount: Int = 0
    private var lastConfigurations: [(networkName: String, volumeLevel: Float)] = []
    
    // MARK: - Initialization
    init(configurationManager: ConfigurationManagerProtocol,
         volumeAdjustmentController: VolumeAdjustmentController) {
        
        self.configurationManager = configurationManager
        self.volumeAdjustmentController = volumeAdjustmentController
        
        super.init()
        
        setupNotifications()
    }
    
    // MARK: - Public Methods
    
    func setupMenuBar() {
        Logger.logInfo("设置菜单栏")
        
        // 创建状态栏项目
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        guard let statusItem = statusItem else {
            Logger.logError(WiFiVolumeError.serviceUnavailable)
            return
        }
        
        // 设置初始图标
        updateStatusBarIcon()
        
        // 创建菜单
        let menu = NSMenu()
        statusItem.menu = menu
        
        // 构建菜单项
        buildMenuItems(menu: menu)
        
        Logger.logInfo("菜单栏设置完成")
    }
    
    func updateMenuItems() {
        Logger.logDebug("更新菜单项")
        
        guard let menu = statusItem?.menu else { return }
        
        // 更新当前网络信息
        updateCurrentNetworkInfo()
        
        // 更新监控状态
        updateMonitoringStatus()
        
        // 更新音量信息
        updateVolumeInfo()
        
        // 更新配置列表
        updateConfigurationsList()
        
        // 更新状态栏图标
        updateStatusBarIcon()
    }
    
    @objc func showConfigurationWindow() {
        Logger.logInfo("显示配置窗口")
        
        if configurationWindowController == nil {
            configurationWindowController = ConfigurationWindowController(
                configurationManager: configurationManager
            )
        }
        
        configurationWindowController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    // MARK: - Private Methods
    
    private func setupNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleVolumeChange),
            name: .volumeDidChange,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWiFiNetworkChange),
            name: .wifiNetworkDidChange,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleConfigurationChange),
            name: .configurationDidChange,
            object: nil
        )
    }
    
    @objc private func handleVolumeChange(_ notification: Notification) {
        Logger.logDebug("接收到音量变化通知，更新菜单显示")
        
        // 清除音量缓存，强制更新显示
        lastVolume = nil
        updateVolumeInfo()
        
        // 更新状态栏图标
        updateStatusBarIcon()
    }
    
    @objc private func handleWiFiNetworkChange(_ notification: Notification) {
        Logger.logDebug("接收到WiFi网络变化通知，更新菜单显示")
        updateMenuItems()
    }
    
    @objc private func handleConfigurationChange(_ notification: Notification) {
        Logger.logDebug("接收到配置变化通知，更新菜单显示")
        updateMenuItems()
    }
    
    private func buildMenuItems(menu: NSMenu) {
        // 当前网络信息
        currentNetworkItem = NSMenuItem(title: "当前网络: 未连接", action: nil, keyEquivalent: "")
        currentNetworkItem?.isEnabled = false
        menu.addItem(currentNetworkItem!)
        
        // 音量信息
        volumeInfoItem = NSMenuItem(title: "当前音量: --", action: nil, keyEquivalent: "")
        volumeInfoItem?.isEnabled = false
        menu.addItem(volumeInfoItem!)
        
        menu.addItem(NSMenuItem.separator())
        
        // 监控开关
        monitoringToggleItem = NSMenuItem(
            title: "启用监控",
            action: #selector(toggleMonitoring),
            keyEquivalent: "m"
        )
        monitoringToggleItem?.target = self
        menu.addItem(monitoringToggleItem!)
        
        menu.addItem(NSMenuItem.separator())
        
        // 快速操作
        let adjustVolumeItem = NSMenuItem(
            title: "重置音量",
            action: #selector(adjustCurrentNetworkVolume),
            keyEquivalent: "a"
        )
        adjustVolumeItem.target = self
        menu.addItem(adjustVolumeItem)
        
        let createConfigItem = NSMenuItem(
            title: "为当前网络创建配置...",
            action: #selector(createConfigurationForCurrentNetwork),
            keyEquivalent: "c"
        )
        createConfigItem.target = self
        menu.addItem(createConfigItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // 配置管理
        let configurationsItem = NSMenuItem(title: "网络配置", action: nil, keyEquivalent: "")
        configurationsSubmenu = NSMenu()
        configurationsItem.submenu = configurationsSubmenu
        menu.addItem(configurationsItem)
        
        let manageConfigsItem = NSMenuItem(
            title: "管理配置...",
            action: #selector(showConfigurationWindow),
            keyEquivalent: ","
        )
        manageConfigsItem.target = self
        menu.addItem(manageConfigsItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // 推出菜单
        let quitItem = NSMenuItem(
            title: "退出",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        menu.addItem(quitItem)
        
        // 初始更新
        updateMenuItems()
    }
    
    private func updateCurrentNetworkInfo() {
        let (networkName, hasConfig, _) = volumeAdjustmentController.getCurrentNetworkStatus()
        
        // 性能优化：只在状态变化时更新UI
        if networkName != lastNetworkName || hasConfig != lastHasConfig {
            if let networkName = networkName {
                let configStatus = hasConfig ? " ✓" : ""
                currentNetworkItem?.title = "当前网络: \(networkName)\(configStatus)"
            } else {
                currentNetworkItem?.title = "当前网络: 未连接"
            }
            
            lastNetworkName = networkName
            lastHasConfig = hasConfig
        }
    }
    
    private func updateMonitoringStatus() {
        let isMonitoring = volumeAdjustmentController.isMonitoringEnabled()
        
        // 性能优化：只在状态变化时更新UI
        if isMonitoring != lastMonitoringState {
//            monitoringToggleItem?.title = isMonitoring ? "停用监控" : "启用监控"
            monitoringToggleItem?.state = isMonitoring ? .on : .off
            lastMonitoringState = isMonitoring
        }
    }
    
    private func updateVolumeInfo() {
        let (_, _, currentVolume) = volumeAdjustmentController.getCurrentNetworkStatus()
        
        // 调试日志：记录音量值
        if let volume = currentVolume {
            Logger.logDebug("MenuBar更新音量信息: 原始值=\(volume), 百分比=\(getVolumeDisplayPercentage(volume))%")
        }
        
        // 性能优化：只在音量变化时更新UI
        if currentVolume != lastVolume {
            if let volume = currentVolume {
                let volumePercentage = getVolumeDisplayPercentage(volume)
                volumeInfoItem?.title = "当前音量: \(volumePercentage)%"
                Logger.logInfo("MenuBar音量显示已更新: \(volumePercentage)%")
            } else {
                volumeInfoItem?.title = "当前音量: --"
                Logger.logDebug("MenuBar音量显示: 无音量信息")
            }
            lastVolume = currentVolume
        }
    }
    
    private func updateConfigurationsList() {
        guard let submenu = configurationsSubmenu else { return }
        
        let configurations = volumeAdjustmentController.getConfigurationsSummary()
        
        // 检查配置是否有变化（数量或内容）
        let configurationsChanged = configurations.count != lastConfigCount || 
                                   hasConfigurationContentChanged(configurations)
        
        if configurationsChanged {
            // 清空现有项目
            submenu.removeAllItems()
            
            if configurations.isEmpty {
                let emptyItem = NSMenuItem(title: "无配置", action: nil, keyEquivalent: "")
                emptyItem.isEnabled = false
                submenu.addItem(emptyItem)
            } else {
                for config in configurations {
                    // 使用修复后的音量显示逻辑
                    let volumeFloat = config.volumeLevel * 100
                    let volumePercentage: Int
                    
                    if volumeFloat > 0 && volumeFloat < 0.5 {
                        volumePercentage = 1
                    } else {
                        volumePercentage = Int(round(volumeFloat))
                    }
                    
                    let title = "\(config.networkName): \(volumePercentage)%"
                    let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                    item.isEnabled = false
                    submenu.addItem(item)
                }
            }
            
            lastConfigCount = configurations.count
            lastConfigurations = configurations
        }
    }
    
    /// 检查配置内容是否有变化
    private func hasConfigurationContentChanged(_ configurations: [(networkName: String, volumeLevel: Float)]) -> Bool {
        // 如果数量不同，肯定有变化
        if configurations.count != lastConfigurations.count {
            return true
        }
        
        // 检查每个配置是否相同
        for (index, config) in configurations.enumerated() {
            if index >= lastConfigurations.count {
                return true
            }
            
            let lastConfig = lastConfigurations[index]
            if config.networkName != lastConfig.networkName || 
               abs(config.volumeLevel - lastConfig.volumeLevel) > 0.001 {
                return true
            }
        }
        
        return false
    }
    
    // MARK: - Action Methods
    
    @objc private func toggleMonitoring() {
        Logger.logInfo("用户切换监控状态")
        volumeAdjustmentController.toggleMonitoring()
        updateMenuItems()
    }
    
    @objc private func adjustCurrentNetworkVolume() {
        Logger.logInfo("用户请求调整当前网络音量")
        volumeAdjustmentController.adjustVolumeForCurrentNetwork()
        
        // 延迟更新菜单以反映变化
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.updateMenuItems()
        }
    }
    
    @objc private func createConfigurationForCurrentNetwork() {
        Logger.logInfo("用户请求为当前网络创建配置")
        
        let (networkName, _, currentVolume) = volumeAdjustmentController.getCurrentNetworkStatus()
        
        guard let networkName = networkName else {
            showAlert(title: "错误", message: "当前未连接WiFi网络")
            return
        }
        
        // 使用系统当前音量作为默认值，而不是配置的音量
        let systemVolume = volumeAdjustmentController.getSystemCurrentVolume() ?? 0.5
        let volume = systemVolume
        
        // 显示输入对话框
        showVolumeInputDialog(networkName: networkName, currentVolume: volume) { [weak self] volume in
            let result = self?.volumeAdjustmentController.createConfigurationForCurrentNetwork(volumeLevel: volume)
            
            switch result {
            case .success:
                self?.updateMenuItems()
            case .failure(let error):
                guard let self = self else { return }
                self.showAlert(title: "创建配置失败", message: error.localizedDescription)
            case .none:
                break
            }
        }
    }
    
    // MARK: - Helper Methods
    
    /// 获取修复后的音量显示值
    /// - Parameter volumeLevel: 音量级别 (0.0 - 1.0)
    /// - Returns: 显示的音量百分比
    private func getVolumeDisplayPercentage(_ volumeLevel: Float) -> Int {
        let volumeFloat = volumeLevel * 100
        
        // 如果音量非常接近0但不是0，至少显示1%
        if volumeFloat > 0 && volumeFloat < 0.5 {
            return 1
        } else {
            return Int(round(volumeFloat))
        }
    }
    
    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "确定")
        alert.runModal()
    }
    
    private func showVolumeInputDialog(networkName: String, currentVolume: Float, completion: @escaping (Float) -> Void) {
        let alert = NSAlert()
        alert.messageText = "为 \(networkName) 设置音量"
        alert.informativeText = "请输入音量值 (0-100):"
        alert.alertStyle = .informational
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        
        let inputTextField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        
        // 使用修复后的音量显示逻辑
        let volumeFloat = currentVolume * 100
        let volumePercentage: Int
        
        if volumeFloat > 0 && volumeFloat < 0.5 {
            volumePercentage = 1
        } else {
            volumePercentage = Int(round(volumeFloat))
        }
        
        inputTextField.stringValue = "\(volumePercentage)"
        alert.accessoryView = inputTextField
        
        // 设置音量输入框为初始焦点，并选中所有文本
        DispatchQueue.main.async {
            inputTextField.becomeFirstResponder()
            inputTextField.selectText(nil)
        }
        
        let response = alert.runModal()
        
        if response == .alertFirstButtonReturn {
            if let volumeInt = Int(inputTextField.stringValue),
               volumeInt >= 0 && volumeInt <= 100 {
                completion(Float(volumeInt) / 100.0)
            } else {
                showAlert(title: "输入错误", message: "请输入0-100之间的数值")
            }
        }
    }
    
    /// 根据当前音量更新状态栏图标
    private func updateStatusBarIcon() {
        guard let button = statusItem?.button else { return }
        
        let (_, _, currentVolume) = volumeAdjustmentController.getCurrentNetworkStatus()
        let volumeLevel = currentVolume ?? 0.0
        
        // 根据音量级别选择合适的图标
        let iconName = getVolumeIconName(for: volumeLevel)
        
        if #available(macOS 11.0, *) {
            button.image = NSImage(systemSymbolName: iconName, accessibilityDescription: "WiFi Volume Controller")
        } else {
            // 回退到旧版图标
            button.image = NSImage(named: getFallbackIconName(for: volumeLevel))
        }
        
        button.image?.isTemplate = true
        
        // 更新工具提示，显示当前音量
        let volumePercentage = getVolumeDisplayPercentage(volumeLevel)
        button.toolTip = "WiFi Volume Controller - 当前音量: \(volumePercentage)%"
        
        Logger.logDebug("状态栏图标已更新: \(iconName), 音量: \(volumePercentage)%")
    }
    
    /// 根据音量级别获取对应的系统图标名称 (macOS 11.0+)
    private func getVolumeIconName(for volume: Float) -> String {
        // 使用更精确的音量判断，确保1%音量显示正确的图标
        let volumePercentage = volume * 100
        
        switch volumePercentage {
        case 0.0:
            return "speaker.slash"           // 静音 (0%)
        case 0.1..<33.0:
            return "speaker.wave.1"          // 低音量 (1%-32%)
        case 33.0..<66.0:
            return "speaker.wave.2"          // 中音量 (33%-65%)
        default:
            return "speaker.wave.3"          // 高音量 (66%-100%)
        }
    }
    
    /// 获取旧版macOS的回退图标名称
    private func getFallbackIconName(for volume: Float) -> String {
        // 使用更精确的音量判断，确保1%音量显示正确的图标
        let volumePercentage = volume * 100
        
        switch volumePercentage {
        case 0.0:
            return "NSVolumeOffTemplate"     // 静音 (0%)
        case 0.1..<33.0:
            return "NSVolumeLowTemplate"     // 低音量 (1%-32%)
        case 33.0..<66.0:
            return "NSVolumeMediumTemplate"  // 中音量 (33%-65%)
        default:
            return "NSVolumeUpTemplate"      // 高音量 (66%-100%)
        }
    }
}
