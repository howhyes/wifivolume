import XCTest
import CoreWLAN
@testable import WiFiVolumeController

// MARK: - Wi-Fi监控集成测试
class WiFiMonitorIntegrationTests: XCTestCase {
    
    // MARK: - Properties
    var wifiMonitorService: WiFiMonitorService!
    var mockDelegate: MockWiFiMonitorDelegate!
    
    // MARK: - Setup & Teardown
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        
        wifiMonitorService = WiFiMonitorService()
        mockDelegate = MockWiFiMonitorDelegate()
        wifiMonitorService.delegate = mockDelegate
        
        Logger.logInfo("WiFi监控集成测试开始")
    }
    
    override func tearDownWithError() throws {
        wifiMonitorService.stopMonitoring()
        wifiMonitorService = nil
        mockDelegate = nil
        
        Logger.logInfo("WiFi监控集成测试结束")
        try super.tearDownWithError()
    }
    
    // MARK: - 基础功能测试
    
    func testWiFiServiceInitialization() throws {
        // 测试WiFi服务初始化
        XCTAssertNotNil(wifiMonitorService, "WiFi监控服务应该成功初始化")
        
        // 测试WiFi状态检查
        let isEnabled = wifiMonitorService.isWiFiEnabled()
        Logger.logInfo("WiFi状态: \(isEnabled ? "启用" : "禁用")")
        
        // 注意：在CI环境中WiFi可能不可用，所以这里不强制要求为true
        // XCTAssertTrue(isEnabled, "WiFi应该是启用状态")
    }
    
    func testGetCurrentNetworkName() throws {
        // 测试获取当前网络名称
        let networkName = wifiMonitorService.getCurrentNetworkName()
        
        if let name = networkName {
            Logger.logInfo("当前连接的网络: \(name)")
            XCTAssertFalse(name.isEmpty, "网络名称不应该为空")
        } else {
            Logger.logInfo("当前未连接WiFi网络")
        }
        
        // 测试连接信息获取
        let connectionInfo = wifiMonitorService.getConnectionInfo()
        Logger.logInfo("连接信息 - SSID: \(connectionInfo.ssid ?? "无"), BSSID: \(connectionInfo.bssid ?? "无"), RSSI: \(connectionInfo.rssi?.description ?? "无")")
    }
    
    func testNetworkScanning() throws {
        // 测试网络扫描功能
        let availableNetworks = wifiMonitorService.scanAvailableNetworks()
        
        Logger.logInfo("扫描到 \(availableNetworks.count) 个网络")
        
        for network in availableNetworks.prefix(5) { // 只显示前5个
            Logger.logInfo("发现网络: \(network)")
        }
        
        // 在有WiFi的环境中，通常应该能扫描到一些网络
        // 但在CI环境中可能为空，所以这里只做信息记录
    }
    
    // MARK: - 监控功能测试
    
    func testMonitoringStartStop() throws {
        // 测试监控启动
        wifiMonitorService.startMonitoring()
        
        // 等待一小段时间让监控启动
        let startExpectation = expectation(description: "监控启动")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            startExpectation.fulfill()
        }
        wait(for: [startExpectation], timeout: 2.0)
        
        // 测试监控停止
        wifiMonitorService.stopMonitoring()
        
        Logger.logInfo("监控启动和停止测试完成")
    }
    
    func testForceNetworkCheck() throws {
        // 设置代理期望
        mockDelegate.expectation = expectation(description: "网络状态检查")
        mockDelegate.expectation?.isInverted = true // 如果没有网络变化，期望不会被触发
        
        // 启动监控
        wifiMonitorService.startMonitoring()
        
        // 等待初始状态稳定
        Thread.sleep(forTimeInterval: 1.0)
        
        // 强制检查网络状态
        wifiMonitorService.forceNetworkCheck()
        
        // 等待检查完成
        wait(for: [mockDelegate.expectation!], timeout: 3.0)
        
        Logger.logInfo("强制网络检查测试完成")
    }
    
    // MARK: - 错误处理测试
    
    func testClientReinitialization() throws {
        // 测试客户端重新初始化
        wifiMonitorService.reinitializeClient()
        
        // 验证重新初始化后仍能正常工作
        let networkName = wifiMonitorService.getCurrentNetworkName()
        Logger.logInfo("重新初始化后的网络状态: \(networkName ?? "未连接")")
        
        // 测试重新初始化后的监控功能
        wifiMonitorService.startMonitoring()
        
        let expectation = expectation(description: "重新初始化后监控")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
        
        wifiMonitorService.stopMonitoring()
        
        Logger.logInfo("客户端重新初始化测试完成")
    }
    
    // MARK: - 性能测试
    
    func testMonitoringPerformance() throws {
        // 测试监控性能
        measure {
            wifiMonitorService.startMonitoring()
            
            // 模拟一段时间的监控
            for _ in 0..<10 {
                wifiMonitorService.forceNetworkCheck()
                Thread.sleep(forTimeInterval: 0.1)
            }
            
            wifiMonitorService.stopMonitoring()
        }
        
        Logger.logInfo("监控性能测试完成")
    }
    
    func testNetworkScanningPerformance() throws {
        // 测试网络扫描性能
        measure {
            let _ = wifiMonitorService.scanAvailableNetworks()
        }
        
        Logger.logInfo("网络扫描性能测试完成")
    }
    
    // MARK: - 稳定性测试
    
    func testLongRunningMonitoring() throws {
        // 测试长时间运行的监控稳定性
        let longRunExpectation = expectation(description: "长时间监控")
        
        wifiMonitorService.startMonitoring()
        
        // 模拟长时间运行（5秒）
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
            self.wifiMonitorService.stopMonitoring()
            longRunExpectation.fulfill()
        }
        
        // 在运行期间定期检查状态
        var checkCount = 0
        let timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { timer in
            checkCount += 1
            let networkName = self.wifiMonitorService.getCurrentNetworkName()
            Logger.logDebug("第\(checkCount)次检查 - 网络: \(networkName ?? "未连接")")
            
            if checkCount >= 5 {
                timer.invalidate()
            }
        }
        
        wait(for: [longRunExpectation], timeout: 10.0)
        timer.invalidate()
        
        Logger.logInfo("长时间监控稳定性测试完成")
    }
    
    func testRepeatedStartStop() throws {
        // 测试重复启动停止的稳定性
        for i in 1...5 {
            Logger.logDebug("第\(i)次启动停止循环")
            
            wifiMonitorService.startMonitoring()
            Thread.sleep(forTimeInterval: 0.5)
            
            wifiMonitorService.stopMonitoring()
            Thread.sleep(forTimeInterval: 0.5)
        }
        
        Logger.logInfo("重复启动停止稳定性测试完成")
    }
}

// MARK: - Mock Delegate
class MockWiFiMonitorDelegate: WiFiMonitorDelegate {
    
    var expectation: XCTestExpectation?
    var lastConnectedNetwork: String?
    var connectionCount = 0
    var disconnectionCount = 0
    var errorCount = 0
    
    func wifiDidConnect(to networkName: String) {
        Logger.logInfo("Mock代理收到连接事件: \(networkName)")
        lastConnectedNetwork = networkName
        connectionCount += 1
        expectation?.fulfill()
    }
    
    func wifiDidDisconnect() {
        Logger.logInfo("Mock代理收到断开事件")
        lastConnectedNetwork = nil
        disconnectionCount += 1
        expectation?.fulfill()
    }
    
    func wifiMonitoringDidFail(with error: WiFiVolumeError) {
        Logger.logError(error)
        errorCount += 1
        expectation?.fulfill()
    }
    
    func reset() {
        lastConnectedNetwork = nil
        connectionCount = 0
        disconnectionCount = 0
        errorCount = 0
    }
}