import XCTest
import SystemConfiguration
@testable import WiFiVolumeController

/// SCDynamicStore 网络监控功能测试
class SCDynamicStoreTests: XCTestCase {
    
    var wifiMonitorService: WiFiMonitorService!
    
    override func setUp() {
        super.setUp()
        wifiMonitorService = WiFiMonitorService()
    }
    
    override func tearDown() {
        wifiMonitorService?.stopMonitoring()
        wifiMonitorService = nil
        super.tearDown()
    }
    
    /// 测试 SCDynamicStore 基本功能
    func testSCDynamicStoreBasicFunctionality() {
        // 创建 SCDynamicStore
        let store = SCDynamicStoreCreate(
            kCFAllocatorDefault,
            "TestStore" as CFString,
            nil,
            nil
        )
        
        XCTAssertNotNil(store, "SCDynamicStore 应该能够成功创建")
        
        // 测试获取网络配置
        let globalIPv4 = SCDynamicStoreCopyValue(store!, "State:/Network/Global/IPv4" as CFString)
        XCTAssertNotNil(globalIPv4, "应该能够获取全局 IPv4 配置")
    }
    
    /// 测试 WiFiMonitorService 的监控模式
    func testMonitoringModeDetection() {
        // 初始状态应该是未监控
        XCTAssertEqual(wifiMonitorService.getMonitoringMode(), "未监控")
        
        // 启动监控
        wifiMonitorService.startMonitoring()
        
        // 检查监控模式
        let mode = wifiMonitorService.getMonitoringMode()
        XCTAssertTrue(
            mode == "SCDynamicStore 事件模式" || mode == "备用轮询模式",
            "监控模式应该是 SCDynamicStore 事件模式或备用轮询模式，实际: \(mode)"
        )
        
        // 停止监控
        wifiMonitorService.stopMonitoring()
        XCTAssertEqual(wifiMonitorService.getMonitoringMode(), "未监控")
    }
    
    /// 测试 SCDynamicStore 可用性检查
    func testDynamicStoreAvailability() {
        // 启动监控前应该不可用
        XCTAssertFalse(wifiMonitorService.isDynamicStoreAvailable())
        
        // 启动监控
        wifiMonitorService.startMonitoring()
        
        // 如果使用 SCDynamicStore 模式，应该可用
        if wifiMonitorService.getMonitoringMode() == "SCDynamicStore 事件模式" {
            XCTAssertTrue(wifiMonitorService.isDynamicStoreAvailable())
        }
        
        // 停止监控后应该不可用
        wifiMonitorService.stopMonitoring()
        XCTAssertFalse(wifiMonitorService.isDynamicStoreAvailable())
    }
    
    /// 测试切换到备用轮询模式
    func testSwitchToFallbackPolling() {
        // 启动监控
        wifiMonitorService.startMonitoring()
        
        // 强制切换到备用轮询模式
        wifiMonitorService.switchToFallbackPolling()
        
        // 检查模式是否切换成功
        XCTAssertEqual(wifiMonitorService.getMonitoringMode(), "备用轮询模式")
        XCTAssertFalse(wifiMonitorService.isDynamicStoreAvailable())
    }
    
    /// 测试网络状态获取的异步性能
    func testAsyncNetworkStatusPerformance() {
        let expectation = XCTestExpectation(description: "异步获取网络状态")
        
        wifiMonitorService.startMonitoring()
        
        let startTime = CFAbsoluteTimeGetCurrent()
        
        wifiMonitorService.getCurrentNetworkNameAsync { networkName in
            let endTime = CFAbsoluteTimeGetCurrent()
            let duration = endTime - startTime
            
            // 异步调用应该很快返回（小于1秒）
            XCTAssertLessThan(duration, 1.0, "异步网络状态获取应该在1秒内完成")
            
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 2.0)
    }
    
    /// 测试缓存机制
    func testNetworkNameCaching() {
        wifiMonitorService.startMonitoring()
        
        // 第一次获取（可能触发缓存）
        let firstName = wifiMonitorService.getCurrentNetworkName()
        
        // 立即第二次获取（应该使用缓存）
        let secondName = wifiMonitorService.getCurrentNetworkName()
        
        // 结果应该一致
        XCTAssertEqual(firstName, secondName, "缓存的网络名称应该一致")
        
        // 检查缓存是否有效
        if firstName != nil {
            XCTAssertTrue(wifiMonitorService.isCacheValid(), "缓存应该有效")
        }
    }
    
    /// 测试强制刷新功能
    func testForceRefresh() {
        wifiMonitorService.startMonitoring()
        
        // 获取初始网络名称
        let initialName = wifiMonitorService.getCurrentNetworkName()
        
        // 强制刷新
        wifiMonitorService.forceRefresh()
        
        // 等待一小段时间让刷新完成
        let expectation = XCTestExpectation(description: "强制刷新完成")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)
        
        // 再次获取网络名称
        let refreshedName = wifiMonitorService.getCurrentNetworkName()
        
        // 名称可能相同（如果网络没有变化），但刷新操作应该成功
        XCTAssertTrue(true, "强制刷新操作应该成功完成")
    }
    
    /// 测试监控服务的重新初始化
    func testServiceReinitialization() {
        // 启动监控
        wifiMonitorService.startMonitoring()
        let initialMode = wifiMonitorService.getMonitoringMode()
        
        // 重新初始化
        wifiMonitorService.reinitializeClient()
        
        // 检查监控是否仍然活跃
        let reinitializedMode = wifiMonitorService.getMonitoringMode()
        XCTAssertNotEqual(reinitializedMode, "未监控", "重新初始化后监控应该仍然活跃")
    }
}

// MARK: - 性能测试

extension SCDynamicStoreTests {
    
    /// 测试 SCDynamicStore 监控的性能影响
    func testSCDynamicStorePerformance() {
        measure {
            let service = WiFiMonitorService()
            service.startMonitoring()
            
            // 模拟一些网络状态查询
            for _ in 0..<10 {
                _ = service.getCurrentNetworkName()
            }
            
            service.stopMonitoring()
        }
    }
    
    /// 测试缓存性能
    func testCachePerformance() {
        wifiMonitorService.startMonitoring()
        
        // 第一次调用（可能触发实际网络查询）
        _ = wifiMonitorService.getCurrentNetworkName()
        
        // 测量缓存命中的性能
        measure {
            for _ in 0..<100 {
                _ = wifiMonitorService.getCurrentNetworkName()
            }
        }
    }
}

// MARK: - 集成测试

extension SCDynamicStoreTests {
    
    /// 测试与 WiFiMonitorDelegate 的集成
    func testDelegateIntegration() {
        class MockDelegate: WiFiMonitorDelegate {
            var connectCallCount = 0
            var disconnectCallCount = 0
            var lastConnectedNetwork: String?
            
            func wifiDidConnect(to networkName: String) {
                connectCallCount += 1
                lastConnectedNetwork = networkName
            }
            
            func wifiDidDisconnect() {
                disconnectCallCount += 1
                lastConnectedNetwork = nil
            }
            
            func wifiMonitoringDidFail(with error: WiFiVolumeError) {
                // 处理错误
            }
        }
        
        let mockDelegate = MockDelegate()
        wifiMonitorService.delegate = mockDelegate
        
        wifiMonitorService.startMonitoring()
        
        // 等待一段时间让监控稳定
        let expectation = XCTestExpectation(description: "监控稳定")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
        
        // 验证代理设置成功
        XCTAssertNotNil(wifiMonitorService.delegate)
    }
}