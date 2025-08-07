import Foundation

// MARK: - 性能监控工具
class PerformanceMonitor {
    
    // MARK: - 单例
    static let shared = PerformanceMonitor()
    
    // MARK: - Properties
    private var metrics: [String: PerformanceMetric] = [:]
    private let queue = DispatchQueue(label: "com.wifivolume.performance", qos: .utility)
    private var isEnabled = true
    
    // MARK: - 性能指标结构
    struct PerformanceMetric {
        var totalTime: TimeInterval = 0
        var callCount: Int = 0
        var averageTime: TimeInterval { totalTime / Double(max(callCount, 1)) }
        var lastCallTime: Date?
        var minTime: TimeInterval = Double.greatestFiniteMagnitude
        var maxTime: TimeInterval = 0
    }
    
    // MARK: - Initialization
    private init() {
        Logger.logInfo("性能监控器已初始化")
    }
    
    // MARK: - Public Methods
    
    /// 启用或禁用性能监控
    func setEnabled(_ enabled: Bool) {
        queue.async {
            self.isEnabled = enabled
            Logger.logInfo("性能监控已\(enabled ? "启用" : "禁用")")
        }
    }
    
    /// 测量代码块执行时间
    func measure<T>(operation: String, block: () throws -> T) rethrows -> T {
        guard isEnabled else {
            return try block()
        }
        
        let startTime = CFAbsoluteTimeGetCurrent()
        let result = try block()
        let endTime = CFAbsoluteTimeGetCurrent()
        
        let executionTime = endTime - startTime
        
        queue.async {
            self.recordMetric(operation: operation, executionTime: executionTime)
        }
        
        return result
    }
    
    /// 测量异步代码块执行时间
    func measureAsync<T>(operation: String, block: () async throws -> T) async rethrows -> T {
        guard isEnabled else {
            return try await block()
        }
        
        let startTime = CFAbsoluteTimeGetCurrent()
        let result = try await block()
        let endTime = CFAbsoluteTimeGetCurrent()
        
        let executionTime = endTime - startTime
        
        queue.async {
            self.recordMetric(operation: operation, executionTime: executionTime)
        }
        
        return result
    }
    
    /// 开始计时
    func startTiming(operation: String) -> PerformanceTimer {
        return PerformanceTimer(operation: operation, monitor: self)
    }
    
    /// 获取性能报告
    func getPerformanceReport() -> String {
        return queue.sync {
            guard !metrics.isEmpty else {
                return "无性能数据"
            }
            
            var report = "=== 性能监控报告 ===\n"
            
            let sortedMetrics = metrics.sorted { $0.value.totalTime > $1.value.totalTime }
            
            for (operation, metric) in sortedMetrics {
                report += String(format: """
                操作: %@
                  调用次数: %d
                  总时间: %.3f秒
                  平均时间: %.3f毫秒
                  最小时间: %.3f毫秒
                  最大时间: %.3f毫秒
                  最后调用: %@
                
                """,
                operation,
                metric.callCount,
                metric.totalTime,
                metric.averageTime * 1000,
                metric.minTime * 1000,
                metric.maxTime * 1000,
                metric.lastCallTime?.description ?? "未知"
                )
            }
            
            return report
        }
    }
    
    /// 获取特定操作的指标
    func getMetric(for operation: String) -> PerformanceMetric? {
        return queue.sync {
            return metrics[operation]
        }
    }
    
    /// 清除所有指标
    func clearMetrics() {
        queue.async {
            self.metrics.removeAll()
            Logger.logInfo("性能指标已清除")
        }
    }
    
    /// 记录内存使用情况
    func recordMemoryUsage() {
        let memoryInfo = getMemoryUsage()
        Logger.logInfo("内存使用: \(memoryInfo.used)MB / \(memoryInfo.total)MB (\(memoryInfo.percentage)%)")
    }
    
    /// 获取内存使用情况
    func getMemoryUsage() -> (used: Int, total: Int, percentage: Int) {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size)/4
        
        let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_,
                         task_flavor_t(MACH_TASK_BASIC_INFO),
                         $0,
                         &count)
            }
        }
        
        if kerr == KERN_SUCCESS {
            let usedMB = Int(info.resident_size) / 1024 / 1024
            let totalMB = Int(ProcessInfo.processInfo.physicalMemory) / 1024 / 1024
            let percentage = totalMB > 0 ? (usedMB * 100) / totalMB : 0
            
            return (usedMB, totalMB, percentage)
        } else {
            return (0, 0, 0)
        }
    }
    
    /// 监控CPU使用率
    func getCPUUsage() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size)/4
        
        let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_,
                         task_flavor_t(MACH_TASK_BASIC_INFO),
                         $0,
                         &count)
            }
        }
        
        if kerr == KERN_SUCCESS {
            return Double(info.user_time.seconds + info.system_time.seconds)
        }
        
        return 0.0
    }
    
    // MARK: - Internal Methods
    
    /// 异步记录性能指标（供PerformanceTimer使用）
    internal func recordMetricAsync(operation: String, executionTime: TimeInterval) {
        queue.async {
            self.recordMetric(operation: operation, executionTime: executionTime)
        }
    }
    
    // MARK: - Private Methods
    
    private func recordMetric(operation: String, executionTime: TimeInterval) {
        var metric = metrics[operation] ?? PerformanceMetric()
        
        metric.totalTime += executionTime
        metric.callCount += 1
        metric.lastCallTime = Date()
        metric.minTime = min(metric.minTime, executionTime)
        metric.maxTime = max(metric.maxTime, executionTime)
        
        metrics[operation] = metric
        
        // 如果执行时间过长，记录警告
        if executionTime > 0.1 { // 100ms
            Logger.logWarning("操作 '\(operation)' 执行时间过长: \(String(format: "%.3f", executionTime * 1000))ms")
        }
    }
}

// MARK: - 性能计时器
class PerformanceTimer {
    private let operation: String
    private let startTime: CFAbsoluteTime
    private weak var monitor: PerformanceMonitor?
    
    init(operation: String, monitor: PerformanceMonitor) {
        self.operation = operation
        self.monitor = monitor
        self.startTime = CFAbsoluteTimeGetCurrent()
    }
    
    func stop() {
        let endTime = CFAbsoluteTimeGetCurrent()
        let executionTime = endTime - startTime
        
        monitor?.recordMetricAsync(operation: operation, executionTime: executionTime)
    }
    
    deinit {
        stop()
    }
}

// MARK: - 性能监控扩展
extension PerformanceMonitor {
    
    /// 监控应用启动性能
    func monitorAppLaunch() {
        let timer = startTiming(operation: "应用启动")
        
        // 在应用完全启动后停止计时
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            timer.stop()
        }
    }
    
    /// 定期记录系统资源使用情况
    func startResourceMonitoring(interval: TimeInterval = 30.0) {
        Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            self.recordMemoryUsage()
            
            let cpuUsage = self.getCPUUsage()
            Logger.logDebug("CPU使用: \(String(format: "%.2f", cpuUsage))%")
        }
    }
    
    /// 生成性能摘要
    func getPerformanceSummary() -> [String: Any] {
        return queue.sync {
            let memoryUsage = getMemoryUsage()
            let cpuUsage = getCPUUsage()
            
            var summary: [String: Any] = [
                "memory_used_mb": memoryUsage.used,
                "memory_total_mb": memoryUsage.total,
                "memory_percentage": memoryUsage.percentage,
                "cpu_usage": cpuUsage,
                "metrics_count": metrics.count
            ]
            
            // 添加最耗时的操作
            if let slowestOperation = metrics.max(by: { $0.value.averageTime < $1.value.averageTime }) {
                summary["slowest_operation"] = slowestOperation.key
                summary["slowest_operation_avg_time_ms"] = slowestOperation.value.averageTime * 1000
            }
            
            // 添加最频繁的操作
            if let mostFrequentOperation = metrics.max(by: { $0.value.callCount < $1.value.callCount }) {
                summary["most_frequent_operation"] = mostFrequentOperation.key
                summary["most_frequent_operation_count"] = mostFrequentOperation.value.callCount
            }
            
            return summary
        }
    }
}