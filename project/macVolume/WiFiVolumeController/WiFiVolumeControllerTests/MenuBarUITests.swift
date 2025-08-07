import XCTest
@testable import WiFiVolumeController

// MARK: - 菜单栏交互测试
class MenuBarUITests: XCTestCase {
    
    // MARK: - Properties
    var menuBarManager: MenuBarManager!
    var configurationManager: ConfigurationManager!
    var volumeAdjustmentController: VolumeAdjustmentController!
    var volumeControlService: VolumeControlService!
    var wifiMonitorService: WiFiMonitorService!
    var notificationService: NotificationService!
    
    // MARK: - Setup & Teardown
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        
        // 初始化所有服务
        configurationManager = ConfigurationManager()
        volumeControlService = VolumeControlService()
        wifiMonitorService = WiFiMonitorService()
        notificationService = NotificationService()
        
        volumeAdjustmentController = VolumeAdjustmentController(
            wifiMonitorService: wifiMonitorService,
            volumeControlService: volumeControlService,
            configurationManager: configurationManager,
            notificationService: notificationService
        )
        
        menuBarManager = MenuBarManager(
            configurationManager: configurationManager,
            volumeAdjustmentController: volumeAdjustmentController
        )
        
        Logger.logInfo("菜单栏UI测试开始")
    }
    
    override func tearDownWithError() throws {
        // 清理测试数据
        let _ = configurationManager.clearAllConfigurations()
        
        menuBarManager = nil
        volumeAdjustmentController = nil
        configurationManager = nil
        volumeControlService = nil
        wifiMonitorService = nil
        notificationService = nil
        
        Logger.logInfo("菜单栏UI测试结束")
        try super.tearDownWithError()
    }
    
    // MARK: - 菜单栏设置测试
    
    func testMenuBarSetup() throws {
        // 测试菜单栏设置
        menuBarManager.setupMenuBar()
        
        // 验证状态栏项目是否创建
        // 注意：在单元测试环境中，NSStatusBar可能不可用
        // 这里主要测试方法调用不会崩溃
        
        Logger.logInfo("菜单栏设置测试完成")
    }
    
    func testMenuItemsUpdate() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 测试菜单项更新
        menuBarManager.updateMenuItems()
        
        Logger.logInfo("菜单项更新测试完成")
    }
    
    // MARK: - 菜单操作测试
    
    func testMonitoringToggle() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 获取初始监控状态
        let initialState = volumeAdjustmentController.isMonitoringEnabled()
        Logger.logInfo("初始监控状态: \(initialState)")
        
        // 模拟菜单项点击 - 切换监控状态
        // 由于无法直接访问私有方法，我们通过控制器来验证功能
        volumeAdjustmentController.toggleMonitoring()
        
        let newState = volumeAdjustmentController.isMonitoringEnabled()
        XCTAssertNotEqual(initialState, newState, "监控状态应该已切换")
        
        // 更新菜单项以反映状态变化
        menuBarManager.updateMenuItems()
        
        Logger.logInfo("监控切换测试完成，新状态: \(newState)")
    }
    
    func testVolumeAdjustment() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 测试当前网络音量调整
        volumeAdjustmentController.adjustVolumeForCurrentNetwork()
        
        // 更新菜单项
        menuBarManager.updateMenuItems()
        
        Logger.logInfo("音量调整测试完成")
    }
    
    func testConfigurationCreation() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 测试为当前网络创建配置
        let result = volumeAdjustmentController.createConfigurationForCurrentNetwork(volumeLevel: 0.5)
        
        switch result {
        case .success:
            Logger.logInfo("配置创建成功")
            
            // 更新菜单项以反映配置变化
            menuBarManager.updateMenuItems()
            
            // 验证配置摘要
            let summary = volumeAdjustmentController.getConfigurationsSummary()
            XCTAssertGreaterThan(summary.count, 0, "应该有配置存在")
            
        case .failure(let error):
            if case .networkNotFound = error {
                Logger.logInfo("当前未连接WiFi，跳过配置创建测试")
            } else {
                XCTFail("配置创建失败: \(error)")
            }
        }
        
        Logger.logInfo("配置创建测试完成")
    }
    
    // MARK: - 音量测试功能
    
    func testVolumeTestFunctionality() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        let testVolumes: [Float] = [0.0, 0.25, 0.5, 0.75, 1.0]
        
        for volume in testVolumes {
            let result = volumeAdjustmentController.testVolumeControl(volume: volume)
            
            switch result {
            case .success:
                Logger.logInfo("音量测试成功: \(Int(volume * 100))%")
            case .failure(let error):
                Logger.logWarning("音量测试失败: \(error)")
                // 在测试环境中音量控制可能不可用
            }
            
            // 更新菜单项
            menuBarManager.updateMenuItems()
            
            // 短暂延迟
            Thread.sleep(forTimeInterval: 0.1)
        }
        
        Logger.logInfo("音量测试功能测试完成")
    }
    
    func testForceWiFiCheck() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 测试强制WiFi检查
        volumeAdjustmentController.forceWiFiCheck()
        
        // 等待检查完成
        Thread.sleep(forTimeInterval: 1.0)
        
        // 更新菜单项
        menuBarManager.updateMenuItems()
        
        Logger.logInfo("强制WiFi检查测试完成")
    }
    
    // MARK: - 配置窗口测试
    
    func testConfigurationWindowDisplay() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 测试显示配置窗口
        menuBarManager.showConfigurationWindow()
        
        // 在实际应用中，这会打开配置窗口
        // 在测试环境中，我们主要验证方法调用不会崩溃
        
        Logger.logInfo("配置窗口显示测试完成")
    }
    
    // MARK: - 菜单状态测试
    
    func testMenuStateConsistency() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 创建一些测试配置
        let testConfigs = [
            WiFiVolumeConfig(networkName: "TestNetwork1", volumeLevel: 0.3),
            WiFiVolumeConfig(networkName: "TestNetwork2", volumeLevel: 0.7)
        ]
        
        for config in testConfigs {
            let _ = configurationManager.saveConfiguration(config)
        }
        
        // 更新菜单项
        menuBarManager.updateMenuItems()
        
        // 验证配置摘要反映了新配置
        let summary = volumeAdjustmentController.getConfigurationsSummary()
        XCTAssertEqual(summary.count, 2, "应该有2个配置")
        
        // 测试监控状态变化
        volumeAdjustmentController.startMonitoring()
        menuBarManager.updateMenuItems()
        
        XCTAssertTrue(volumeAdjustmentController.isMonitoringEnabled(), "监控应该已启用")
        
        volumeAdjustmentController.stopMonitoring()
        menuBarManager.updateMenuItems()
        
        XCTAssertFalse(volumeAdjustmentController.isMonitoringEnabled(), "监控应该已停用")
        
        Logger.logInfo("菜单状态一致性测试完成")
    }
    
    // MARK: - 错误处理测试
    
    func testErrorHandlingInUI() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 测试在没有WiFi连接时的操作
        let result = volumeAdjustmentController.createConfigurationForCurrentNetwork(volumeLevel: 0.5)
        
        switch result {
        case .success:
            Logger.logInfo("配置创建成功（有WiFi连接）")
        case .failure(let error):
            Logger.logInfo("配置创建失败（预期行为）: \(error)")
            // 这是预期的行为，如果没有WiFi连接
        }
        
        // 更新菜单项应该能处理错误状态
        menuBarManager.updateMenuItems()
        
        Logger.logInfo("UI错误处理测试完成")
    }
    
    // MARK: - 性能测试
    
    func testMenuUpdatePerformance() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 创建多个配置来测试性能
        for i in 1...20 {
            let config = WiFiVolumeConfig(networkName: "TestNetwork\(i)", volumeLevel: Float(i) / 20.0)
            let _ = configurationManager.saveConfiguration(config)
        }
        
        // 测试菜单更新性能
        measure {
            for _ in 0..<10 {
                menuBarManager.updateMenuItems()
            }
        }
        
        Logger.logInfo("菜单更新性能测试完成")
    }
    
    // MARK: - 集成测试
    
    func testCompleteMenuWorkflow() throws {
        Logger.logInfo("开始完整菜单工作流程测试")
        
        // 1. 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 2. 初始状态检查
        let initialStatus = volumeAdjustmentController.getCurrentNetworkStatus()
        Logger.logInfo("初始状态: 网络=\(initialStatus.networkName ?? "无"), 配置=\(initialStatus.hasConfig)")
        
        // 3. 启动监控
        volumeAdjustmentController.startMonitoring()
        menuBarManager.updateMenuItems()
        
        // 4. 如果有网络，创建配置
        if initialStatus.networkName != nil {
            let createResult = volumeAdjustmentController.createConfigurationForCurrentNetwork(volumeLevel: 0.6)
            
            if case .success = createResult {
                Logger.logInfo("配置创建成功")
                menuBarManager.updateMenuItems()
                
                // 5. 测试音量调整
                volumeAdjustmentController.adjustVolumeForCurrentNetwork()
                menuBarManager.updateMenuItems()
                
                // 6. 删除配置
                let _ = volumeAdjustmentController.deleteConfigurationForCurrentNetwork()
                menuBarManager.updateMenuItems()
            }
        }
        
        // 7. 测试音量控制
        let _ = volumeAdjustmentController.testVolumeControl(volume: 0.5)
        menuBarManager.updateMenuItems()
        
        // 8. 强制WiFi检查
        volumeAdjustmentController.forceWiFiCheck()
        Thread.sleep(forTimeInterval: 0.5)
        menuBarManager.updateMenuItems()
        
        // 9. 停止监控
        volumeAdjustmentController.stopMonitoring()
        menuBarManager.updateMenuItems()
        
        Logger.logInfo("完整菜单工作流程测试完成")
    }
    
    // MARK: - 并发测试
    
    func testConcurrentMenuOperations() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        let expectation = expectation(description: "并发菜单操作")
        expectation.expectedFulfillmentCount = 3
        
        // 并发执行菜单更新
        DispatchQueue.global().async {
            self.menuBarManager.updateMenuItems()
            expectation.fulfill()
        }
        
        DispatchQueue.global().async {
            self.volumeAdjustmentController.toggleMonitoring()
            self.menuBarManager.updateMenuItems()
            expectation.fulfill()
        }
        
        DispatchQueue.global().async {
            let _ = self.volumeAdjustmentController.getCurrentNetworkStatus()
            self.menuBarManager.updateMenuItems()
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 5.0)
        
        Logger.logInfo("并发菜单操作测试完成")
    }
    
    // MARK: - 内存测试
    
    func testMemoryUsage() throws {
        // 设置菜单栏
        menuBarManager.setupMenuBar()
        
        // 重复操作以检测内存泄漏
        for i in 0..<100 {
            // 创建和删除配置
            let config = WiFiVolumeConfig(networkName: "TempNetwork\(i)", volumeLevel: 0.5)
            let _ = configurationManager.saveConfiguration(config)
            
            // 更新菜单
            menuBarManager.updateMenuItems()
            
            // 删除配置
            let _ = configurationManager.deleteConfiguration(for: config.networkName)
            
            // 再次更新菜单
            menuBarManager.updateMenuItems()
            
            if i % 20 == 0 {
                Logger.logDebug("内存测试进度: \(i)/100")
            }
        }
        
        Logger.logInfo("内存使用测试完成")
    }
}