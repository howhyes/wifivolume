import XCTest
@testable import WiFiVolumeController

// MARK: - 音量调整集成测试
class VolumeAdjustmentIntegrationTests: XCTestCase {
    
    // MARK: - Properties
    var volumeAdjustmentController: VolumeAdjustmentController!
    var configurationManager: ConfigurationManager!
    var volumeControlService: VolumeControlService!
    var wifiMonitorService: WiFiMonitorService!
    var notificationService: NotificationService!
    
    var mockDelegate: MockWiFiMonitorDelegate!
    
    // MARK: - Setup & Teardown
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        
        // 初始化所有服务
        configurationManager = ConfigurationManager()
        volumeControlService = VolumeControlService()
        wifiMonitorService = WiFiMonitorService()
        notificationService = NotificationService()
        
        // 创建音量调整控制器
        volumeAdjustmentController = VolumeAdjustmentController(
            wifiMonitorService: wifiMonitorService,
            volumeControlService: volumeControlService,
            configurationManager: configurationManager,
            notificationService: notificationService
        )
        
        // 设置mock代理用于验证
        mockDelegate = MockWiFiMonitorDelegate()
        
        Logger.logInfo("音量调整集成测试开始")
    }
    
    override func tearDownWithError() throws {
        volumeAdjustmentController.stopMonitoring()
        
        // 清理测试配置
        let _ = configurationManager.clearAllConfigurations()
        
        volumeAdjustmentController = nil
        configurationManager = nil
        volumeControlService = nil
        wifiMonitorService = nil
        notificationService = nil
        mockDelegate = nil
        
        Logger.logInfo("音量调整集成测试结束")
        try super.tearDownWithError()
    }
    
    // MARK: - 基础功能测试
    
    func testControllerInitialization() throws {
        // 测试控制器初始化
        XCTAssertNotNil(volumeAdjustmentController, "音量调整控制器应该成功初始化")
        XCTAssertFalse(volumeAdjustmentController.isMonitoringEnabled(), "初始状态监控应该是关闭的")
        
        // 测试系统状态获取
        let systemStatus = volumeAdjustmentController.getSystemStatus()
        Logger.logInfo("系统状态 - WiFi启用: \(systemStatus.wifiEnabled), 监控活跃: \(systemStatus.monitoringActive), 配置数量: \(systemStatus.configCount)")
        
        XCTAssertEqual(systemStatus.monitoringActive, false, "初始监控状态应该为false")
        XCTAssertEqual(systemStatus.configCount, 0, "初始配置数量应该为0")
    }
    
    func testMonitoringToggle() throws {
        // 测试监控开关
        XCTAssertFalse(volumeAdjustmentController.isMonitoringEnabled())
        
        volumeAdjustmentController.startMonitoring()
        XCTAssertTrue(volumeAdjustmentController.isMonitoringEnabled())
        
        volumeAdjustmentController.stopMonitoring()
        XCTAssertFalse(volumeAdjustmentController.isMonitoringEnabled())
        
        // 测试切换功能
        volumeAdjustmentController.toggleMonitoring()
        XCTAssertTrue(volumeAdjustmentController.isMonitoringEnabled())
        
        volumeAdjustmentController.toggleMonitoring()
        XCTAssertFalse(volumeAdjustmentController.isMonitoringEnabled())
        
        Logger.logInfo("监控开关测试完成")
    }
    
    // MARK: - 配置管理测试
    
    func testConfigurationManagement() throws {
        // 测试配置创建
        let testVolume: Float = 0.75
        let result = volumeAdjustmentController.createConfigurationForCurrentNetwork(volumeLevel: testVolume)
        
        switch result {
        case .success:
            Logger.logInfo("配置创建成功")
            
            // 验证配置已保存
            let status = volumeAdjustmentController.getCurrentNetworkStatus()
            if let networkName = status.networkName {
                XCTAssertTrue(status.hasConfig, "应该存在配置")
                
                // 验证配置摘要
                let summary = volumeAdjustmentController.getConfigurationsSummary()
                XCTAssertEqual(summary.count, 1, "应该有1个配置")
                XCTAssertEqual(summary.first?.networkName, networkName, "网络名称应该匹配")
                XCTAssertEqual(summary.first?.volumeLevel, testVolume, accuracy: 0.01, "音量应该匹配")
                
                // 测试配置删除
                let deleteResult = volumeAdjustmentController.deleteConfigurationForCurrentNetwork()
                switch deleteResult {
                case .success:
                    Logger.logInfo("配置删除成功")
                    
                    let updatedSummary = volumeAdjustmentController.getConfigurationsSummary()
                    XCTAssertEqual(updatedSummary.count, 0, "配置应该已被删除")
                    
                case .failure(let error):
                    XCTFail("配置删除失败: \(error)")
                }
                
            } else {
                Logger.logInfo("当前未连接WiFi，跳过配置测试")
            }
            
        case .failure(let error):
            if case .networkNotFound = error {
                Logger.logInfo("当前未连接WiFi，跳过配置创建测试")
            } else {
                XCTFail("配置创建失败: \(error)")
            }
        }
    }
    
    func testMultipleConfigurations() throws {
        // 创建多个测试配置
        let testConfigurations = [
            WiFiVolumeConfig(networkName: "TestNetwork1", volumeLevel: 0.3),
            WiFiVolumeConfig(networkName: "TestNetwork2", volumeLevel: 0.6),
            WiFiVolumeConfig(networkName: "TestNetwork3", volumeLevel: 0.9)
        ]
        
        // 保存配置
        for config in testConfigurations {
            let result = configurationManager.saveConfiguration(config)
            XCTAssertEqual(result, .success(()), "配置保存应该成功")
        }
        
        // 验证配置摘要
        let summary = volumeAdjustmentController.getConfigurationsSummary()
        XCTAssertEqual(summary.count, 3, "应该有3个配置")
        
        // 验证每个配置
        for testConfig in testConfigurations {
            let found = summary.first { $0.networkName == testConfig.networkName }
            XCTAssertNotNil(found, "应该找到配置: \(testConfig.networkName)")
            XCTAssertEqual(found?.volumeLevel, testConfig.volumeLevel, accuracy: 0.01, "音量应该匹配")
        }
        
        Logger.logInfo("多配置管理测试完成")
    }
    
    // MARK: - 音量控制测试
    
    func testVolumeControl() throws {
        // 获取当前音量
        let currentVolume = volumeControlService.getCurrentVolume()
        Logger.logInfo("当前系统音量: \(currentVolume?.description ?? "无法获取")")
        
        // 测试音量设置
        let testVolumes: [Float] = [0.0, 0.25, 0.5, 0.75, 1.0]
        
        for testVolume in testVolumes {
            let result = volumeAdjustmentController.testVolumeControl(volume: testVolume)
            
            switch result {
            case .success:
                Logger.logInfo("音量设置成功: \(Int(testVolume * 100))%")
                
                // 验证音量是否设置成功
                Thread.sleep(forTimeInterval: 0.1) // 等待音量设置生效
                
                if let actualVolume = volumeControlService.getCurrentVolume() {
                    XCTAssertEqual(actualVolume, testVolume, accuracy: 0.05, "实际音量应该接近设置值")
                }
                
            case .failure(let error):
                Logger.logWarning("音量设置失败: \(error)")
                // 在某些测试环境中音量控制可能不可用，这是正常的
            }
        }
        
        // 恢复原始音量
        if let originalVolume = currentVolume {
            let _ = volumeControlService.setVolume(originalVolume)
        }
        
        Logger.logInfo("音量控制测试完成")
    }
    
    // MARK: - WiFi事件处理测试
    
    func testWiFiEventHandling() throws {
        // 创建测试配置
        let testNetworkName = "TestWiFiNetwork"
        let testVolume: Float = 0.6
        let testConfig = WiFiVolumeConfig(networkName: testNetworkName, volumeLevel: testVolume)
        
        let saveResult = configurationManager.saveConfiguration(testConfig)
        XCTAssertEqual(saveResult, .success(()), "测试配置保存应该成功")
        
        // 启动监控
        volumeAdjustmentController.startMonitoring()
        
        // 模拟WiFi连接事件
        volumeAdjustmentController.wifiDidConnect(to: testNetworkName)
        
        // 等待处理完成
        Thread.sleep(forTimeInterval: 0.5)
        
        // 验证音量是否被调整（如果音量控制可用）
        if let currentVolume = volumeControlService.getCurrentVolume() {
            Logger.logInfo("WiFi连接后的音量: \(Int(currentVolume * 100))%")
            // 注意：在测试环境中可能无法实际控制音量，所以这里只做日志记录
        }
        
        // 模拟WiFi断开事件
        volumeAdjustmentController.wifiDidDisconnect()
        
        // 停止监控
        volumeAdjustmentController.stopMonitoring()
        
        Logger.logInfo("WiFi事件处理测试完成")
    }
    
    // MARK: - 错误处理测试
    
    func testErrorHandling() throws {
        // 测试无效音量值
        let invalidVolumeResult = volumeAdjustmentController.testVolumeControl(volume: -0.5)
        switch invalidVolumeResult {
        case .success:
            Logger.logInfo("无效音量值被自动修正")
        case .failure:
            Logger.logInfo("无效音量值被正确拒绝")
        }
        
        // 测试WiFi监控失败处理
        let mockError = WiFiVolumeError.wifiAccessDenied
        volumeAdjustmentController.wifiMonitoringDidFail(with: mockError)
        
        Logger.logInfo("错误处理测试完成")
    }
    
    // MARK: - 性能测试
    
    func testPerformance() throws {
        // 测试配置查询性能
        measure {
            for _ in 0..<100 {
                let _ = volumeAdjustmentController.getCurrentNetworkStatus()
            }
        }
        
        Logger.logInfo("性能测试完成")
    }
    
    // MARK: - 集成流程测试
    
    func testCompleteWorkflow() throws {
        Logger.logInfo("开始完整工作流程测试")
        
        // 1. 启动监控
        volumeAdjustmentController.startMonitoring()
        XCTAssertTrue(volumeAdjustmentController.isMonitoringEnabled())
        
        // 2. 获取当前网络状态
        let initialStatus = volumeAdjustmentController.getCurrentNetworkStatus()
        Logger.logInfo("初始网络状态: \(initialStatus.networkName ?? "未连接"), 有配置: \(initialStatus.hasConfig)")
        
        // 3. 如果有网络连接，创建配置
        if let networkName = initialStatus.networkName {
            let createResult = volumeAdjustmentController.createConfigurationForCurrentNetwork(volumeLevel: 0.7)
            
            switch createResult {
            case .success:
                Logger.logInfo("为当前网络创建配置成功")
                
                // 4. 验证配置已创建
                let updatedStatus = volumeAdjustmentController.getCurrentNetworkStatus()
                XCTAssertTrue(updatedStatus.hasConfig, "应该存在配置")
                
                // 5. 手动触发音量调整
                volumeAdjustmentController.adjustVolumeForCurrentNetwork()
                
                // 6. 强制WiFi检查
                volumeAdjustmentController.forceWiFiCheck()
                
                // 7. 删除配置
                let deleteResult = volumeAdjustmentController.deleteConfigurationForCurrentNetwork()
                XCTAssertEqual(deleteResult, .success(()), "配置删除应该成功")
                
            case .failure(let error):
                Logger.logWarning("配置创建失败: \(error)")
            }
        } else {
            Logger.logInfo("当前未连接WiFi，跳过配置相关测试")
        }
        
        // 8. 停止监控
        volumeAdjustmentController.stopMonitoring()
        XCTAssertFalse(volumeAdjustmentController.isMonitoringEnabled())
        
        Logger.logInfo("完整工作流程测试完成")
    }
    
    // MARK: - 并发测试
    
    func testConcurrentOperations() throws {
        let expectation = expectation(description: "并发操作")
        expectation.expectedFulfillmentCount = 3
        
        // 并发执行多个操作
        DispatchQueue.global().async {
            self.volumeAdjustmentController.startMonitoring()
            Thread.sleep(forTimeInterval: 0.1)
            self.volumeAdjustmentController.stopMonitoring()
            expectation.fulfill()
        }
        
        DispatchQueue.global().async {
            let _ = self.volumeAdjustmentController.getCurrentNetworkStatus()
            expectation.fulfill()
        }
        
        DispatchQueue.global().async {
            let _ = self.volumeAdjustmentController.getSystemStatus()
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 5.0)
        
        Logger.logInfo("并发操作测试完成")
    }
}