import XCTest
@testable import WiFiVolumeController

class WiFiMonitorServiceAsyncTests: XCTestCase {
    
    var wifiMonitorService: WiFiMonitorService!
    
    override func setUp() {
        super.setUp()
        wifiMonitorService = WiFiMonitorService()
    }
    
    override func tearDown() {
        wifiMonitorService.stopMonitoring()
        wifiMonitorService = nil
        super.tearDown()
    }
    
    // MARK: - 异步处理机制测试
    
    func testAsyncNetworkNameRetrieval() {
        let expectation = XCTestExpectation(description: "异步获取网络名称")
        
        wifiMonitorService.getCurrentNetworkNameAsync { networkName in
            // 验证回调在主队列执行
            XCTAssertTrue(Thread.isMainThread, "回调应该在主队列执行")
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 5.0)
    }
    
    func testAsyncConnectionInfo() {
        let expectation = XCTestExpectation(description: "异步获取连接信息")
        
        wifiMonitorService.getConnectionInfoAsync { connectionInfo in
            // 验证回调在主队列执行
            XCTAssertTrue(Thread.isMainThread, "回调应该在主队列执行")
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 5.0)
    }
    
    func testAsyncNetworkScan() {
        let expectation = XCTestExpectation(description: "异步扫描网络")
        
        wifiMonitorService.scanAvailableNetworksAsync { networks in
            // 验证回调在主队列执行
            XCTAssertTrue(Thread.isMainThread, "回调应该在主队列执行")
            XCTAssertTrue(networks is [String], "返回值应该是字符串数组")
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 10.0)
    }
    
    func testAsyncHealthCheck() {
        let expectation = XCTestExpectation(description: "异步健康检查")
        
        wifiMonitorService.performHealthCheckAsync { healthStatus in
            // 验证回调在主队列执行
            XCTAssertTrue(Thread.isMainThread, "回调应该在主队列执行")
            
            // 验证健康检查结果包含必要字段
            XCTAssertNotNil(healthStatus["status"], "应该包含状态字段")
            XCTAssertNotNil(healthStatus["interface"], "应该包含接口信息")
            XCTAssertNotNil(healthStatus["cache"], "应该包含缓存信息")
            XCTAssertNotNil(healthStatus["asyncProcessing"], "应该包含异步处理信息")
            
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 10.0)
    }
    
    // MARK: - 防抖机制测试
    
    func testDebounceStatus() {
        let debounceStatus = wifiMonitorService.getDebounceStatus()
        
        XCTAssertNotNil(debounceStatus["debounceInterval"], "应该包含防抖间隔")
        XCTAssertNotNil(debounceStatus["hasPendingChange"], "应该包含待处理变化状态")
        XCTAssertNotNil(debounceStatus["timerActive"], "应该包含定时器状态")
    }
    
    func testAsyncProcessingConfig() {
        let config = wifiMonitorService.getAsyncProcessingConfig()
        
        XCTAssertEqual(config["wifiAPIQueueLabel"] as? String, "WiFiAPI", "WiFi API队列标签应该正确")
        XCTAssertEqual(config["debounceQueueLabel"] as? String, "WiFiDebounce", "防抖队列标签应该正确")
        XCTAssertNotNil(config["debounceInterval"], "应该包含防抖间隔")
        XCTAssertNotNil(config["cacheValidDuration"], "应该包含缓存有效期")
    }
    
    // MARK: - 性能统计测试
    
    func testPerformanceStatsIncludeAsyncMetrics() {
        let stats = wifiMonitorService.getPerformanceStats()
        
        // 验证包含异步处理相关的统计信息
        XCTAssertNotNil(stats["debounceInterval"], "应该包含防抖间隔统计")
        XCTAssertNotNil(stats["hasPendingNetworkChange"], "应该包含待处理网络变化统计")
        XCTAssertNotNil(stats["cacheHitRate"], "应该包含缓存命中率")
        XCTAssertNotNil(stats["totalCacheHits"], "应该包含总缓存命中数")
        XCTAssertNotNil(stats["totalCacheMisses"], "应该包含总缓存未命中数")
    }
    
    // MARK: - 缓存机制测试
    
    func testCacheValidation() {
        // 测试缓存有效性检查
        let initialValidity = wifiMonitorService.isCacheValid()
        
        // 强制刷新后应该有有效缓存
        wifiMonitorService.forceRefresh()
        
        // 等待一小段时间让异步操作完成
        let expectation = XCTestExpectation(description: "等待缓存更新")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 3.0)
    }
    
    // MARK: - 资源清理测试
    
    func testResourceCleanup() {
        // 启动监控
        wifiMonitorService.startMonitoring()
        XCTAssertTrue(wifiMonitorService.getPerformanceStats()["isMonitoring"] as? Bool ?? false, "监控应该已启动")
        
        // 停止监控
        wifiMonitorService.stopMonitoring()
        XCTAssertFalse(wifiMonitorService.getPerformanceStats()["isMonitoring"] as? Bool ?? true, "监控应该已停止")
        
        // 验证防抖状态被清理
        let debounceStatus = wifiMonitorService.getDebounceStatus()
        XCTAssertFalse(debounceStatus["hasPendingChange"] as? Bool ?? true, "不应该有待处理的变化")
        XCTAssertFalse(debounceStatus["timerActive"] as? Bool ?? true, "防抖定时器应该已停止")
    }
    
    // MARK: - 高级异步处理测试
    
    /// 测试批量网络状态查询
    func testBatchNetworkStatusQuery() {
        let expectation = XCTestExpectation(description: "批量网络状态查询")
        expectation.expectedFulfillmentCount = 3
        
        wifiMonitorService.startMonitoring()
        
        let completions: [(String?) -> Void] = [
            { networkName in
                XCTAssertTrue(Thread.isMainThread, "回调应该在主队列执行")
                expectation.fulfill()
            },
            { networkName in
                XCTAssertTrue(Thread.isMainThread, "回调应该在主队列执行")
                expectation.fulfill()
            },
            { networkName in
                XCTAssertTrue(Thread.isMainThread, "回调应该在主队列执行")
                expectation.fulfill()
            }
        ]
        
        wifiMonitorService.batchGetNetworkStatus(completions: completions)
        
        wait(for: [expectation], timeout: 5.0)
    }
    
    /// 测试优化的网络检查
    func testOptimizedNetworkCheck() {
        let expectation = XCTestExpectation(description: "优化的网络检查")
        
        wifiMonitorService.startMonitoring()
        
        let startTime = CFAbsoluteTimeGetCurrent()
        
        wifiMonitorService.optimizedNetworkCheck { networkName in
            let endTime = CFAbsoluteTimeGetCurrent()
            let duration = endTime - startTime
            
            XCTAssertTrue(Thread.isMainThread, "回调应该在主队列执行")
            // 优化的检查应该很快返回
            XCTAssertLessThan(duration, 2.0, "优化的网络检查应该在2秒内完成")
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 3.0)
    }
    
    /// 测试任务调度系统
    func testTaskScheduling() {
        let expectation = XCTestExpectation(description: "任务调度")
        expectation.expectedFulfillmentCount = 3
        
        wifiMonitorService.startMonitoring()
        
        // 测试不同优先级的任务
        wifiMonitorService.scheduleTask({
            expectation.fulfill()
        }, priority: .high)
        
        wifiMonitorService.scheduleTask({
            expectation.fulfill()
        }, priority: .normal)
        
        wifiMonitorService.scheduleTask({
            expectation.fulfill()
        }, priority: .low)
        
        wait(for: [expectation], timeout: 5.0)
    }
    
    /// 测试延迟任务调度
    func testDelayedTaskScheduling() {
        let expectation = XCTestExpectation(description: "延迟任务调度")
        
        wifiMonitorService.startMonitoring()
        
        let startTime = CFAbsoluteTimeGetCurrent()
        
        wifiMonitorService.scheduleTask({
            let endTime = CFAbsoluteTimeGetCurrent()
            let duration = endTime - startTime
            
            // 验证任务确实被延迟执行
            XCTAssertGreaterThanOrEqual(duration, 0.5, "任务应该被延迟至少0.5秒")
            expectation.fulfill()
        }, priority: .normal, delay: 0.5)
        
        wait(for: [expectation], timeout: 2.0)
    }
    
    /// 测试异步处理统计
    func testAsyncProcessingStats() {
        wifiMonitorService.startMonitoring()
        
        let stats = wifiMonitorService.getAsyncProcessingStats()
        
        XCTAssertNotNil(stats["activeTaskCount"])
        XCTAssertNotNil(stats["maxConcurrentTasks"])
        XCTAssertNotNil(stats["cacheValid"])
        XCTAssertNotNil(stats["pendingHighPriorityTasks"])
        XCTAssertNotNil(stats["pendingLowPriorityTasks"])
        
        let maxConcurrentTasks = stats["maxConcurrentTasks"] as? Int
        XCTAssertEqual(maxConcurrentTasks, 3, "最大并发任务数应该是3")
    }
    
    /// 测试并发控制
    func testConcurrencyControl() {
        let expectation = XCTestExpectation(description: "并发控制测试")
        expectation.expectedFulfillmentCount = 5
        
        wifiMonitorService.startMonitoring()
        
        // 同时启动多个任务，测试并发控制
        for i in 0..<5 {
            wifiMonitorService.scheduleTask({
                // 模拟一些工作
                Thread.sleep(forTimeInterval: 0.1)
                expectation.fulfill()
            }, priority: .normal)
        }
        
        wait(for: [expectation], timeout: 10.0)
        
        // 验证最终所有任务都完成了
        let finalStats = wifiMonitorService.getAsyncProcessingStats()
        let activeCount = finalStats["activeTaskCount"] as? Int ?? -1
        XCTAssertEqual(activeCount, 0, "所有任务完成后活跃任务数应该为0")
    }
    
    /// 测试高级异步处理配置
    func testAdvancedAsyncConfig() {
        let config = wifiMonitorService.getAsyncProcessingConfig()
        
        // 验证新增的队列配置
        XCTAssertEqual(config["highPriorityQueueLabel"] as? String, "WiFiHighPriority")
        XCTAssertEqual(config["batchProcessingQueueLabel"] as? String, "WiFiBatchProcessing")
        XCTAssertEqual(config["concurrentQueueLabel"] as? String, "WiFiConcurrent")
        
        // 验证并发控制配置
        XCTAssertEqual(config["maxConcurrentTasks"] as? Int, 3)
        
        // 验证QoS配置
        XCTAssertEqual(config["highPriorityQueueQoS"] as? String, "userInitiated")
        XCTAssertEqual(config["batchProcessingQueueQoS"] as? String, "background")
        XCTAssertEqual(config["concurrentQueueQoS"] as? String, "utility")
    }
}