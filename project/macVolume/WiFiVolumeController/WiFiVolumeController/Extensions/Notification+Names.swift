import Foundation

// MARK: - 通知名称扩展
extension Notification.Name {
    /// WiFi网络状态变化通知
    static let wifiNetworkDidChange = Notification.Name("wifiNetworkDidChange")
    
    /// WiFi监控状态变化通知
    static let wifiMonitoringStatusDidChange = Notification.Name("wifiMonitoringStatusDidChange")
    
    /// 音量调整完成通知
    static let volumeAdjustmentDidComplete = Notification.Name("volumeAdjustmentDidComplete")
    
    /// 配置更新通知
    static let configurationDidUpdate = Notification.Name("configurationDidUpdate")
    
    /// 性能统计更新通知
    static let performanceStatsDidUpdate = Notification.Name("performanceStatsDidUpdate")
}