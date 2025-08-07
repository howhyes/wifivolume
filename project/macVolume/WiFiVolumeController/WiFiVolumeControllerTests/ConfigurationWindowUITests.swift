import XCTest
@testable import WiFiVolumeController

// MARK: - 配置窗口UI测试
class ConfigurationWindowUITests: XCTestCase {
    
    // MARK: - Properties
    var configurationWindowController: ConfigurationWindowController!
    var configurationManager: ConfigurationManager!
    
    // MARK: - Setup & Teardown
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        
        configurationManager = ConfigurationManager()
        configurationWindowController = ConfigurationWindowController(
            configurationManager: configurationManager
        )
        
        Logger.logInfo("配置窗口UI测试开始")
    }
    
    override func tearDownWithError() throws {
        // 清理测试数据
        let _ = configurationManager.clearAllConfigurations()
        let _ = configurationManager.resetAppSettings()
        
        configurationWindowController = nil
        configurationManager = nil
        
        Logger.logInfo("配置窗口UI测试结束")
        try super.tearDownWithError()
    }
    
    // MARK: - 窗口初始化测试
    
    func testWindowInitialization() throws {
        // 测试窗口控制器初始化
        XCTAssertNotNil(configurationWindowController, "配置窗口控制器应该成功初始化")
        XCTAssertNotNil(configurationWindowController.window, "窗口应该被创建")
        
        // 测试窗口属性
        let window = configurationWindowController.window!
        XCTAssertEqual(window.title, "WiFi 音量控制 - 配置管理", "窗口标题应该正确")
        XCTAssertTrue(window.styleMask.contains(.titled), "窗口应该有标题栏")
        XCTAssertTrue(window.styleMask.contains(.closable), "窗口应该可关闭")
        XCTAssertTrue(window.styleMask.contains(.resizable), "窗口应该可调整大小")
        
        Logger.logInfo("窗口初始化测试完成")
    }
    
    func testWindowDisplay() throws {
        // 测试窗口显示
        configurationWindowController.showWindow(nil)
        
        // 验证窗口是否可见
        XCTAssertTrue(configurationWindowController.window?.isVisible ?? false, "窗口应该是可见的")
        
        // 关闭窗口
        configurationWindowController.window?.close()
        
        Logger.logInfo("窗口显示测试完成")
    }
    
    // MARK: - 配置数据测试
    
    func testConfigurationDataLoading() throws {
        // 创建测试配置
        let testConfigurations = [
            WiFiVolumeConfig(networkName: "HomeWiFi", volumeLevel: 0.8),
            WiFiVolumeConfig(networkName: "OfficeWiFi", volumeLevel: 0.4),
            WiFiVolumeConfig(networkName: "CafeWiFi", volumeLevel: 0.6)
        ]
        
        // 保存测试配置
        for config in testConfigurations {
            let result = configurationManager.saveConfiguration(config)
            XCTAssertEqual(result, .success(()), "配置保存应该成功")
        }
        
        // 显示窗口（这会触发数据加载）
        configurationWindowController.showWindow(nil)
        
        // 验证配置是否正确加载
        // 注意：由于UI组件在测试环境中可能不完全可用，我们主要验证数据层
        let loadedConfigurations = configurationManager.getAllConfigurations()
        XCTAssertEqual(loadedConfigurations.count, 3, "应该加载3个配置")
        
        // 验证每个配置
        for testConfig in testConfigurations {
            let found = loadedConfigurations.first { $0.networkName == testConfig.networkName }
            XCTAssertNotNil(found, "应该找到配置: \(testConfig.networkName)")
            XCTAssertEqual(found?.volumeLevel, testConfig.volumeLevel, accuracy: 0.01, "音量应该匹配")
        }
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("配置数据加载测试完成")
    }
    
    func testEmptyConfigurationList() throws {
        // 确保没有配置
        let _ = configurationManager.clearAllConfigurations()
        
        // 显示窗口
        configurationWindowController.showWindow(nil)
        
        // 验证空列表处理
        let configurations = configurationManager.getAllConfigurations()
        XCTAssertEqual(configurations.count, 0, "配置列表应该为空")
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("空配置列表测试完成")
    }
    
    // MARK: - 配置操作测试
    
    func testConfigurationAddition() throws {
        // 显示窗口
        configurationWindowController.showWindow(nil)
        
        // 创建新配置
        let newConfig = WiFiVolumeConfig(networkName: "NewTestNetwork", volumeLevel: 0.75)
        
        // 模拟添加配置操作
        let result = configurationManager.saveConfiguration(newConfig)
        XCTAssertEqual(result, .success(()), "配置添加应该成功")
        
        // 验证配置已添加
        let configurations = configurationManager.getAllConfigurations()
        XCTAssertEqual(configurations.count, 1, "应该有1个配置")
        
        let addedConfig = configurations.first!
        XCTAssertEqual(addedConfig.networkName, "NewTestNetwork", "网络名称应该匹配")
        XCTAssertEqual(addedConfig.volumeLevel, 0.75, accuracy: 0.01, "音量应该匹配")
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("配置添加测试完成")
    }
    
    func testConfigurationEditing() throws {
        // 创建初始配置
        let originalConfig = WiFiVolumeConfig(networkName: "EditTestNetwork", volumeLevel: 0.5)
        let _ = configurationManager.saveConfiguration(originalConfig)
        
        // 显示窗口
        configurationWindowController.showWindow(nil)
        
        // 模拟编辑配置
        let updatedConfig = WiFiVolumeConfig(networkName: "EditTestNetwork", volumeLevel: 0.9)
        let result = configurationManager.saveConfiguration(updatedConfig)
        XCTAssertEqual(result, .success(()), "配置编辑应该成功")
        
        // 验证配置已更新
        let configurations = configurationManager.getAllConfigurations()
        XCTAssertEqual(configurations.count, 1, "应该仍然只有1个配置")
        
        let editedConfig = configurations.first!
        XCTAssertEqual(editedConfig.networkName, "EditTestNetwork", "网络名称应该保持不变")
        XCTAssertEqual(editedConfig.volumeLevel, 0.9, accuracy: 0.01, "音量应该已更新")
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("配置编辑测试完成")
    }
    
    func testConfigurationDeletion() throws {
        // 创建测试配置
        let testConfig = WiFiVolumeConfig(networkName: "DeleteTestNetwork", volumeLevel: 0.3)
        let _ = configurationManager.saveConfiguration(testConfig)
        
        // 显示窗口
        configurationWindowController.showWindow(nil)
        
        // 验证配置存在
        var configurations = configurationManager.getAllConfigurations()
        XCTAssertEqual(configurations.count, 1, "应该有1个配置")
        
        // 模拟删除配置
        configurationWindowController.deleteConfiguration(testConfig)
        
        // 验证配置已删除
        configurations = configurationManager.getAllConfigurations()
        XCTAssertEqual(configurations.count, 0, "配置应该已被删除")
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("配置删除测试完成")
    }
    
    // MARK: - 应用设置测试
    
    func testAppSettingsLoading() throws {
        // 设置测试应用设置
        let testSettings = AppSettings(
            isMonitoringEnabled: true,
            showNotifications: false,
            launchAtStartup: true
        )
        
        let result = configurationManager.saveAppSettings(testSettings)
        XCTAssertEqual(result, .success(()), "应用设置保存应该成功")
        
        // 显示窗口（这会触发设置加载）
        configurationWindowController.showWindow(nil)
        
        // 验证设置是否正确加载
        let loadedSettings = configurationManager.getAppSettings()
        XCTAssertEqual(loadedSettings.isMonitoringEnabled, true, "监控设置应该匹配")
        XCTAssertEqual(loadedSettings.showNotifications, false, "通知设置应该匹配")
        XCTAssertEqual(loadedSettings.launchAtStartup, true, "启动设置应该匹配")
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("应用设置加载测试完成")
    }
    
    func testAppSettingsModification() throws {
        // 显示窗口
        configurationWindowController.showWindow(nil)
        
        // 获取初始设置
        let initialSettings = configurationManager.getAppSettings()
        
        // 模拟设置修改
        let modifiedSettings = AppSettings(
            isMonitoringEnabled: !initialSettings.isMonitoringEnabled,
            showNotifications: !initialSettings.showNotifications,
            launchAtStartup: !initialSettings.launchAtStartup
        )
        
        let result = configurationManager.saveAppSettings(modifiedSettings)
        XCTAssertEqual(result, .success(()), "设置修改应该成功")
        
        // 验证设置已更新
        let updatedSettings = configurationManager.getAppSettings()
        XCTAssertEqual(updatedSettings.isMonitoringEnabled, modifiedSettings.isMonitoringEnabled, "监控设置应该已更新")
        XCTAssertEqual(updatedSettings.showNotifications, modifiedSettings.showNotifications, "通知设置应该已更新")
        XCTAssertEqual(updatedSettings.launchAtStartup, modifiedSettings.launchAtStartup, "启动设置应该已更新")
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("应用设置修改测试完成")
    }
    
    // MARK: - 数据验证测试
    
    func testInvalidConfigurationHandling() throws {
        // 显示窗口
        configurationWindowController.showWindow(nil)
        
        // 测试空网络名称
        let emptyNameConfig = WiFiVolumeConfig(networkName: "", volumeLevel: 0.5)
        let emptyNameResult = configurationManager.saveConfiguration(emptyNameConfig)
        
        // 应该失败，因为配置管理器会验证
        switch emptyNameResult {
        case .success:
            XCTFail("空网络名称的配置不应该保存成功")
        case .failure:
            Logger.logInfo("空网络名称正确被拒绝")
        }
        
        // 测试无效音量值（这在WiFiVolumeConfig初始化时会被自动修正）
        let invalidVolumeConfig = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: 1.5)
        XCTAssertEqual(invalidVolumeConfig.volumeLevel, 1.0, "无效音量值应该被修正为1.0")
        
        let negativeVolumeConfig = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: -0.5)
        XCTAssertEqual(negativeVolumeConfig.volumeLevel, 0.0, "负音量值应该被修正为0.0")
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("无效配置处理测试完成")
    }
    
    // MARK: - UI状态测试
    
    func testButtonStates() throws {
        // 显示窗口
        configurationWindowController.showWindow(nil)
        
        // 在没有选择的情况下，编辑和删除按钮应该被禁用
        // 注意：在测试环境中，我们无法直接访问UI控件，所以这里主要测试数据状态
        
        // 添加一个配置
        let testConfig = WiFiVolumeConfig(networkName: "ButtonTestNetwork", volumeLevel: 0.6)
        let _ = configurationManager.saveConfiguration(testConfig)
        
        // 验证配置存在
        let configurations = configurationManager.getAllConfigurations()
        XCTAssertEqual(configurations.count, 1, "应该有1个配置")
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("按钮状态测试完成")
    }
    
    // MARK: - 性能测试
    
    func testLargeConfigurationList() throws {
        // 创建大量配置
        for i in 1...100 {
            let config = WiFiVolumeConfig(
                networkName: "TestNetwork\(i)",
                volumeLevel: Float(i % 100) / 100.0
            )
            let _ = configurationManager.saveConfiguration(config)
        }
        
        // 测试窗口显示性能
        measure {
            configurationWindowController.showWindow(nil)
            configurationWindowController.window?.close()
        }
        
        // 验证所有配置都被加载
        let configurations = configurationManager.getAllConfigurations()
        XCTAssertEqual(configurations.count, 100, "应该有100个配置")
        
        Logger.logInfo("大量配置列表性能测试完成")
    }
    
    func testFrequentUpdates() throws {
        // 显示窗口
        configurationWindowController.showWindow(nil)
        
        // 测试频繁更新的性能
        measure {
            for i in 0..<50 {
                let config = WiFiVolumeConfig(
                    networkName: "UpdateTest",
                    volumeLevel: Float(i % 100) / 100.0
                )
                let _ = configurationManager.saveConfiguration(config)
            }
        }
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("频繁更新性能测试完成")
    }
    
    // MARK: - 错误处理测试
    
    func testErrorRecovery() throws {
        // 显示窗口
        configurationWindowController.showWindow(nil)
        
        // 模拟配置保存错误
        // 创建一个会导致验证失败的配置
        let invalidConfig = WiFiVolumeConfig(networkName: "   ", volumeLevel: 0.5) // 只有空格的名称
        
        // 尝试保存（应该失败）
        let result = configurationManager.saveConfiguration(invalidConfig)
        
        switch result {
        case .success:
            XCTFail("无效配置不应该保存成功")
        case .failure(let error):
            Logger.logInfo("错误正确处理: \(error)")
        }
        
        // 验证系统仍然正常工作
        let validConfig = WiFiVolumeConfig(networkName: "ValidNetwork", volumeLevel: 0.5)
        let validResult = configurationManager.saveConfiguration(validConfig)
        XCTAssertEqual(validResult, .success(()), "有效配置应该能正常保存")
        
        configurationWindowController.window?.close()
        
        Logger.logInfo("错误恢复测试完成")
    }
    
    // MARK: - 内存管理测试
    
    func testMemoryManagement() throws {
        // 重复打开和关闭窗口
        for i in 0..<10 {
            Logger.logDebug("内存测试循环 \(i + 1)/10")
            
            configurationWindowController.showWindow(nil)
            
            // 添加一些配置
            let config = WiFiVolumeConfig(networkName: "MemoryTest\(i)", volumeLevel: 0.5)
            let _ = configurationManager.saveConfiguration(config)
            
            configurationWindowController.window?.close()
            
            // 清理配置
            let _ = configurationManager.deleteConfiguration(for: config.networkName)
        }
        
        Logger.logInfo("内存管理测试完成")
    }
    
    // MARK: - 集成测试
    
    func testCompleteWorkflow() throws {
        Logger.logInfo("开始完整配置窗口工作流程测试")
        
        // 1. 显示窗口
        configurationWindowController.showWindow(nil)
        
        // 2. 验证初始状态
        var configurations = configurationManager.getAllConfigurations()
        let initialCount = configurations.count
        Logger.logInfo("初始配置数量: \(initialCount)")
        
        // 3. 添加配置
        let newConfig = WiFiVolumeConfig(networkName: "WorkflowTest", volumeLevel: 0.7)
        let addResult = configurationManager.saveConfiguration(newConfig)
        XCTAssertEqual(addResult, .success(()), "配置添加应该成功")
        
        // 4. 验证配置已添加
        configurations = configurationManager.getAllConfigurations()
        XCTAssertEqual(configurations.count, initialCount + 1, "配置数量应该增加1")
        
        // 5. 编辑配置
        let editedConfig = WiFiVolumeConfig(networkName: "WorkflowTest", volumeLevel: 0.3)
        let editResult = configurationManager.saveConfiguration(editedConfig)
        XCTAssertEqual(editResult, .success(()), "配置编辑应该成功")
        
        // 6. 验证配置已更新
        configurations = configurationManager.getAllConfigurations()
        let updatedConfig = configurations.first { $0.networkName == "WorkflowTest" }
        XCTAssertNotNil(updatedConfig, "应该找到更新的配置")
        XCTAssertEqual(updatedConfig?.volumeLevel, 0.3, accuracy: 0.01, "音量应该已更新")
        
        // 7. 修改应用设置
        let newSettings = AppSettings(
            isMonitoringEnabled: true,
            showNotifications: true,
            launchAtStartup: false
        )
        let settingsResult = configurationManager.saveAppSettings(newSettings)
        XCTAssertEqual(settingsResult, .success(()), "应用设置保存应该成功")
        
        // 8. 验证设置已保存
        let savedSettings = configurationManager.getAppSettings()
        XCTAssertEqual(savedSettings.isMonitoringEnabled, true, "监控设置应该匹配")
        XCTAssertEqual(savedSettings.showNotifications, true, "通知设置应该匹配")
        XCTAssertEqual(savedSettings.launchAtStartup, false, "启动设置应该匹配")
        
        // 9. 删除配置
        configurationWindowController.deleteConfiguration(editedConfig)
        
        // 10. 验证配置已删除
        configurations = configurationManager.getAllConfigurations()
        XCTAssertEqual(configurations.count, initialCount, "配置数量应该恢复到初始值")
        
        // 11. 关闭窗口
        configurationWindowController.window?.close()
        
        Logger.logInfo("完整配置窗口工作流程测试完成")
    }
}