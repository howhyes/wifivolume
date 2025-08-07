import XCTest
@testable import WiFiVolumeController

// MARK: - 兼容性和稳定性测试
class CompatibilityAndStabilityTests: XCTestCase {
    
    // MARK: - Properties
    var configurationManager: ConfigurationManager!
    var volumeControlService: VolumeControlService!
    var wifiMonitorService: WiFiMonitorService!
    var notificationService: NotificationService!
    var volumeAdjustmentController: VolumeAdjustmentController!
    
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
        
        Logger.logInfo("兼容性和稳定性测试开始")
    }
    
    override func tearDownWithError() throws {
        // 清理
        volumeAdjustmentController?.stopMonitoring()
        let _ = configurationManager?.clearAllConfigurations()
        
        volumeAdjustmentController = nil
        configurationManager = nil
        volumeControlService = nil
        wifiMonitorService = nil
        notificationService = nil
        
        Logger.logInfo("兼容性和稳定性测试结束")
        try super.tearDownWithError()
    }
    
    // MARK: - macOS版本兼容性测试
    
    func testMacOSVersionCompatibility() throws {
        let osVersion = ProcessInfo.processInfo.operatingSystemVersion
        Logger.logInfo("当前macOS版本: \(osVersion.majorVersion).\(osVersion.minorVersion).\(osVersion.patchVersion)")
        
        // 测试基本功能在不同macOS版本下的兼容性
        XCTAssertTrue(osVersion.majorVersion >= 10, "应用需要macOS 10.0或更高版本")
        
        // 测试Core WLAN框架兼容性
        let wifiAvailable = wifiMonitorService.isWiFiEnabled()
        Logger.logInfo("WiFi功能可用性: \(wifiAvailable)")
        
        // 测试Core Audio框架兼容性
        let currentVolume = volumeControlService.getCurrentVolume()
        Logger.logInfo("音量控制可用性: \(currentVolume != nil)")
        
        // 测试UserNotifications框架兼容性
        let expectation = expectation(description: "通知权限测试")
        notificationService.getPermissionStatus { status in
            Logger.logInfo("通知框架状态: \(status.rawValue)")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 5.0)
        
        Logger.logInfo("macOS版本兼容性测试完成")
    }
    
    func testSystemFrameworksAvailability() throws {
        // 测试Core WLAN框架
        XCTAssertNoThrow(wifiMonitorService.getCurrentNetworkName(), "Core WLAN框架应该可用")
        
        // 测试Core Audio框架
        XCTAssertNoThrow(volumeControlService.getCurrentVolume(), "Core Audio框架应该可用")
        
        // 测试UserDefaults
        XCTAssertNoThrow(configurationManager.getAppSettings(), "UserDefaults应该可用")
        
        Logger.logInfo("系统框架可用性测试完成")
    }
    
    // MARK: - 长时间运行稳定性测试
    
    func testLongRunningStability() throws {
        Logger.logInfo("开始长时间运行稳定性测试")
        
        let testDuration: TimeInterval = 30.0 // 30秒测试
        let checkInterval: TimeInterval = 1.0
        
        let expectation = expectation(description: "长时间运行测试")
        
        // 启动监控
        volumeAdjustmentController.startMonitoring()
        
        var checkCount = 0
        let maxChecks = Int(testDuration / checkInterval)
        
        let timer = Timer.scheduledTimer(withTimeInterval: checkInterval, repeats: true) { timer in
            checkCount += 1
            
            // 执行各种操作
            let _ = wifiMonitorService.getCurrentNetworkName()
            let _ = volumeControlService.getCurrentVolume()
            let _ = configurationManager.getAllConfigurations()
            
            // 记录内存使用情况
            if checkCount % 10 == 0 {
                PerformanceMonitor.shared.recordMemoryUsage()
            }
            
            if checkCount >= maxChecks {
                timer.invalidate()
                expectation.fulfill()
            }
        }
        
        wait(for: [expectation], timeout: testDuration + 5.0)
        
        // 停止监控
        volumeAdjustmentController.stopMonitoring()
        
        Logger.logInfo("长时间运行稳定性测试完成")
    }
    
    func testMemoryLeakDetection() throws {
        Logger.logInfo("开始内存泄漏检测测试")
        
        let initialMemory = PerformanceMonitor.shared.getMemoryUsage()
        Logger.logInfo("初始内存使用: \(initialMemory.used)MB")
        
        // 重复执行操作
        for i in 0..<100 {
            // 创建和销毁配置
            let config = WiFiVolumeConfig(networkName: "TestNetwork\(i)", volumeLevel: 0.5)
            let _ = configurationManager.saveConfiguration(config)
            let _ = configurationManager.deleteConfiguration(for: config.networkName)
            
            // 启动和停止监控
            volumeAdjustmentController.startMonitoring()
            volumeAdjustmentController.stopMonitoring()
            
            // 获取网络状态
            let _ = wifiMonitorService.getCurrentNetworkName()
            let _ = volumeControlService.getCurrentVolume()
            
            if i % 20 == 0 {
                let currentMemory = PerformanceMonitor.shared.getMemoryUsage()
                Logger.logDebug("第\(i)次循环，内存使用: \(currentMemory.used)MB")
            }
        }
        
        // 强制垃圾回收
        autoreleasepool {
            // 空的自动释放池，帮助释放临时对象
        }
        
        // 等待一段时间让系统清理内存
        Thread.sleep(forTimeInterval: 2.0)
        
        let finalMemory = PerformanceMonitor.shared.getMemoryUsage()
        Logger.logInfo("最终内存使用: \(finalMemory.used)MB")
        
        let memoryIncrease = finalMemory.used - initialMemory.used
        Logger.logInfo("内存增长: \(memoryIncrease)MB")
        
        // 允许一定的内存增长，但不应该过多
        XCTAssertLessThan(memoryIncrease, 50, "内存增长不应超过50MB")
        
        Logger.logInfo("内存泄漏检测测试完成")
    }
    
    // MARK: - 网络环境兼容性测试
    
    func testDifferentNetworkEnvironments() throws {
        Logger.logInfo("开始网络环境兼容性测试")
        
        // 测试无WiFi环境
        let networkName = wifiMonitorService.getCurrentNetworkName()
        if networkName == nil {
            Logger.logInfo("测试无WiFi环境")
            
            // 应该能正常处理无网络状态
            let status = volumeAdjustmentController.getCurrentNetworkStatus()
            XCTAssertNil(status.networkName, "无网络时网络名称应该为nil")
            XCTAssertFalse(status.hasConfig, "无网络时不应该有配置")
            
            // 创建配置应该失败
            let result = volumeAdjustmentController.createConfigurationForCurrentNetwork(volumeLevel: 0.5)
            XCTAssertEqual(result, .failure(.networkNotFound), "无网络时创建配置应该失败")
        } else {
            Logger.logInfo("测试有WiFi环境: \(networkName!)")
            
            // 测试网络状态获取
            let status = volumeAdjustmentController.getCurrentNetworkStatus()
            XCTAssertNotNil(status.networkName, "有网络时应该能获取网络名称")
            
            // 测试配置创建
            let result = volumeAdjustmentController.createConfigurationForCurrentNetwork(volumeLevel: 0.5)
            switch result {
            case .success:
                Logger.logInfo("配置创建成功")
                
                // 清理测试配置
                let _ = volumeAdjustmentController.deleteConfigurationForCurrentNetwork()
                
            case .failure(let error):
                Logger.logWarning("配置创建失败: \(error)")
            }
        }
        
        Logger.logInfo("网络环境兼容性测试完成")
    }
    
    func testNetworkScanningStability() throws {
        Logger.logInfo("开始网络扫描稳定性测试")
        
        // 重复扫描网络
        for i in 0..<10 {
            let networks = wifiMonitorService.scanAvailableNetworks()
            Logger.logDebug("第\(i+1)次扫描，发现\(networks.count)个网络")
            
            // 短暂延迟
            Thread.sleep(forTimeInterval: 0.5)
        }
        
        Logger.logInfo("网络扫描稳定性测试完成")
    }
    
    // MARK: - 音频系统兼容性测试
    
    func testAudioSystemCompatibility() throws {
        Logger.logInfo("开始音频系统兼容性测试")
        
        // 测试音频设备信息获取
        let deviceInfo = volumeControlService.getDeviceInfo()
        Logger.logInfo("音频设备: \(deviceInfo.name ?? "未知"), 支持音量控制: \(deviceInfo.supportsVolumeControl)")
        
        // 测试音量获取
        let currentVolume = volumeControlService.getCurrentVolume()
        if let volume = currentVolume {
            Logger.logInfo("当前音量: \(Int(volume * 100))%")
            
            // 测试音量设置（保存原始音量）
            let originalVolume = volume
            
            // 测试设置不同音量值
            let testVolumes: [Float] = [0.1, 0.5, 0.9]
            for testVolume in testVolumes {
                let result = volumeControlService.setVolume(testVolume)
                
                switch result {
                case .success:
                    Logger.logDebug("音量设置成功: \(Int(testVolume * 100))%")
                    
                    // 验证音量是否设置成功
                    Thread.sleep(forTimeInterval: 0.1)
                    if let actualVolume = volumeControlService.getCurrentVolume() {
                        let difference = abs(actualVolume - testVolume)
                        XCTAssertLessThan(difference, 0.05, "设置的音量应该接近目标值")
                    }
                    
                case .failure(let error):
                    Logger.logWarning("音量设置失败: \(error)")
                }
            }
            
            // 恢复原始音量
            let _ = volumeControlService.setVolume(originalVolume)
            
        } else {
            Logger.logInfo("无法获取当前音量，可能音频设备不支持")
        }
        
        Logger.logInfo("音频系统兼容性测试完成")
    }
    
    func testAudioDeviceChanges() throws {
        Logger.logInfo("开始音频设备变化测试")
        
        // 获取初始设备信息
        let initialDeviceInfo = volumeControlService.getDeviceInfo()
        Logger.logInfo("初始音频设备: \(initialDeviceInfo.name ?? "未知")")
        
        // 测试设备重新初始化
        volumeControlService.reinitializeDevice()
        
        // 验证重新初始化后仍能正常工作
        let newDeviceInfo = volumeControlService.getDeviceInfo()
        Logger.logInfo("重新初始化后的音频设备: \(newDeviceInfo.name ?? "未知")")
        
        // 测试音量控制仍然有效
        let currentVolume = volumeControlService.getCurrentVolume()
        XCTAssertNotNil(currentVolume, "重新初始化后应该仍能获取音量")
        
        Logger.logInfo("音频设备变化测试完成")
    }
    
    // MARK: - 并发和线程安全测试
    
    func testConcurrentAccess() throws {
        Logger.logInfo("开始并发访问测试")
        
        let expectation = expectation(description: "并发访问测试")
        expectation.expectedFulfillmentCount = 10
        
        // 并发执行多个操作
        for i in 0..<10 {
            DispatchQueue.global().async {
                // 配置操作
                let config = WiFiVolumeConfig(networkName: "ConcurrentTest\(i)", volumeLevel: 0.5)
                let _ = self.configurationManager.saveConfiguration(config)
                let _ = self.configurationManager.getConfiguration(for: config.networkName)
                let _ = self.configurationManager.deleteConfiguration(for: config.networkName)
                
                // 网络状态查询
                let _ = self.wifiMonitorService.getCurrentNetworkName()
                
                // 音量控制
                let _ = self.volumeControlService.getCurrentVolume()
                
                expectation.fulfill()
            }
        }
        
        wait(for: [expectation], timeout: 10.0)
        
        Logger.logInfo("并发访问测试完成")
    }
    
    func testThreadSafety() throws {
        Logger.logInfo("开始线程安全测试")
        
        let expectation = expectation(description: "线程安全测试")
        expectation.expectedFulfillmentCount = 5
        
        // 在不同线程中执行相同操作
        for i in 0..<5 {
            let queue = DispatchQueue(label: "test.queue.\(i)", qos: .userInitiated)
            
            queue.async {
                // 重复执行操作
                for j in 0..<20 {
                    let config = WiFiVolumeConfig(networkName: "ThreadTest\(i)_\(j)", volumeLevel: 0.5)
                    let _ = self.configurationManager.saveConfiguration(config)
                    
                    let _ = self.volumeAdjustmentController.getCurrentNetworkStatus()
                    
                    let _ = self.configurationManager.deleteConfiguration(for: config.networkName)
                }
                
                expectation.fulfill()
            }
        }
        
        wait(for: [expectation], timeout: 15.0)
        
        Logger.logInfo("线程安全测试完成")
    }
    
    // MARK: - 错误恢复测试
    
    func testErrorRecovery() throws {
        Logger.logInfo("开始错误恢复测试")
        
        // 测试WiFi监控错误恢复
        volumeAdjustmentController.wifiMonitoringDidFail(with: .wifiAccessDenied)
        
        // 系统应该仍能正常工作
        let status = volumeAdjustmentController.getCurrentNetworkStatus()
        Logger.logInfo("错误后的系统状态: 网络=\(status.networkName ?? "无"), 配置=\(status.hasConfig)")
        
        // 测试配置损坏恢复
        // 保存一个正常配置
        let validConfig = WiFiVolumeConfig(networkName: "ValidConfig", volumeLevel: 0.5)
        let saveResult = configurationManager.saveConfiguration(validConfig)
        XCTAssertEqual(saveResult, .success(()), "正常配置应该能保存")
        
        // 验证系统仍能正常工作
        let configurations = configurationManager.getAllConfigurations()
        XCTAssertGreaterThan(configurations.count, 0, "应该能获取配置")
        
        Logger.logInfo("错误恢复测试完成")
    }
    
    // MARK: - 性能压力测试
    
    func testPerformanceUnderLoad() throws {
        Logger.logInfo("开始性能压力测试")
        
        let startTime = Date()
        
        // 高频率操作
        for i in 0..<1000 {
            let config = WiFiVolumeConfig(networkName: "LoadTest\(i % 10)", volumeLevel: Float(i % 100) / 100.0)
            let _ = configurationManager.saveConfiguration(config)
            
            if i % 100 == 0 {
                let _ = wifiMonitorService.getCurrentNetworkName()
                let _ = volumeControlService.getCurrentVolume()
            }
        }
        
        let endTime = Date()
        let duration = endTime.timeIntervalSince(startTime)
        
        Logger.logInfo("压力测试完成，耗时: \(String(format: "%.3f", duration))秒")
        
        // 验证系统仍然响应
        let finalStatus = volumeAdjustmentController.getCurrentNetworkStatus()
        Logger.logInfo("压力测试后的系统状态: 网络=\(finalStatus.networkName ?? "无")")
        
        // 清理测试数据
        let _ = configurationManager.clearAllConfigurations()
        
        Logger.logInfo("性能压力测试完成")
    }
    
    // MARK: - 系统资源测试
    
    func testSystemResourceUsage() throws {
        Logger.logInfo("开始系统资源使用测试")
        
        // 记录初始资源使用
        let initialMemory = PerformanceMonitor.shared.getMemoryUsage()
        let initialCPU = PerformanceMonitor.shared.getCPUUsage()
        
        Logger.logInfo("初始资源使用 - 内存: \(initialMemory.used)MB, CPU: \(String(format: "%.2f", initialCPU))%")
        
        // 启动监控并执行一段时间
        volumeAdjustmentController.startMonitoring()
        
        // 模拟正常使用
        for i in 0..<50 {
            let _ = wifiMonitorService.getCurrentNetworkName()
            let _ = volumeControlService.getCurrentVolume()
            
            if i % 10 == 0 {
                let config = WiFiVolumeConfig(networkName: "ResourceTest", volumeLevel: 0.5)
                let _ = configurationManager.saveConfiguration(config)
            }
            
            Thread.sleep(forTimeInterval: 0.1)
        }
        
        volumeAdjustmentController.stopMonitoring()
        
        // 记录最终资源使用
        let finalMemory = PerformanceMonitor.shared.getMemoryUsage()
        let finalCPU = PerformanceMonitor.shared.getCPUUsage()
        
        Logger.logInfo("最终资源使用 - 内存: \(finalMemory.used)MB, CPU: \(String(format: "%.2f", finalCPU))%")
        
        // 验证资源使用在合理范围内
        XCTAssertLessThan(finalMemory.used, 200, "内存使用应该在200MB以下")
        
        Logger.logInfo("系统资源使用测试完成")
    }
}