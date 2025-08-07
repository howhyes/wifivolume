import Foundation

/// 性能优化配置
struct PerformanceConfig {
    // MARK: - WiFi监控性能配置
    /// 网络信息缓存有效期（秒）
    static let networkCacheValidDuration: TimeInterval = 3.0
    
    /// 快速轮询间隔（网络变化时）
    static let fastPollingInterval: TimeInterval = 2.0
    
    /// 正常轮询间隔
    static let normalPollingInterval: TimeInterval = 10.0
    
    /// 慢速轮询间隔（网络稳定时）
    static let slowPollingInterval: TimeInterval = 30.0
    
    /// 网络稳定阈值（连续相同网络状态的次数）
    static let networkStableThreshold = 3
    
    /// 慢速轮询阈值
    static let slowPollingThreshold = 10
    
    // MARK: - 音量控制性能配置
    /// 音量变化防抖延迟（毫秒）
    static let volumeChangeDebounceDelay: TimeInterval = 0.5
    
    /// 批量配置保存延迟（秒）
    static let configSaveBatchDelay: TimeInterval = 2.0
    
    // MARK: - 通知性能配置
    /// 通知发送间隔限制（秒）
    static let notificationThrottleInterval: TimeInterval = 5.0
    
    /// 相同通知的最小间隔（秒）
    static let duplicateNotificationInterval: TimeInterval = 30.0
    
    // MARK: - 性能监控配置
    /// 性能指标收集间隔（秒）
    static let performanceMetricsInterval: TimeInterval = 60.0
    
    /// 性能日志保留天数
    static let performanceLogRetentionDays = 7
    
    // MARK: - 动态配置方法
    /// 根据系统性能动态调整轮询间隔
    static func getAdaptivePollingInterval(cpuUsage: Double, memoryPressure: Double) -> TimeInterval {
        if cpuUsage > 80 || memoryPressure > 0.8 {
            return slowPollingInterval * 1.5 // 系统压力大时进一步降低频率
        } else if cpuUsage > 60 || memoryPressure > 0.6 {
            return slowPollingInterval
        } else if cpuUsage > 40 || memoryPressure > 0.4 {
            return normalPollingInterval
        } else {
            return fastPollingInterval
        }
    }
    
    /// 根据电池状态调整性能配置
    static func getBatteryOptimizedConfig(batteryLevel: Float, isCharging: Bool) -> (cacheValidDuration: TimeInterval, pollingInterval: TimeInterval) {
        if !isCharging && batteryLevel < 0.2 {
            // 低电量时大幅降低频率
            return (cacheValidDuration: 10.0, pollingInterval: slowPollingInterval * 2)
        } else if !isCharging && batteryLevel < 0.5 {
            // 中等电量时适度降低频率
            return (cacheValidDuration: 6.0, pollingInterval: slowPollingInterval)
        } else {
            // 充电或高电量时使用正常配置
            return (cacheValidDuration: networkCacheValidDuration, pollingInterval: normalPollingInterval)
        }
    }
}

/// 性能优化建议
enum PerformanceOptimization {
    case reducePollingFrequency
    case increaseCacheDuration
    case enableBatchProcessing
    case disableNonEssentialFeatures
    case useBackgroundQueue
    
    var description: String {
        switch self {
        case .reducePollingFrequency:
            return "降低轮询频率以减少CPU使用"
        case .increaseCacheDuration:
            return "增加缓存时间以减少系统调用"
        case .enableBatchProcessing:
            return "启用批处理以提高效率"
        case .disableNonEssentialFeatures:
            return "禁用非必要功能以节省资源"
        case .useBackgroundQueue:
            return "使用后台队列避免阻塞主线程"
        }
    }
}