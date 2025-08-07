import Foundation
import CoreAudio

// MARK: - WiFi配置模型
struct WiFiVolumeConfig: Codable, Identifiable, Equatable {
    let id: UUID
    let networkName: String
    let volumeLevel: Float // 0.0 - 1.0
    let createdAt: Date
    let updatedAt: Date
    
    init(networkName: String, volumeLevel: Float) {
        self.id = UUID()
        self.networkName = networkName
        self.volumeLevel = max(0.0, min(1.0, volumeLevel)) // 确保在有效范围内
        self.createdAt = Date()
        self.updatedAt = Date()
    }
    
    // 更新配置的便利方法
    func updated(networkName: String? = nil, volumeLevel: Float? = nil) -> WiFiVolumeConfig {
        var config = self
        if let networkName = networkName {
            config = WiFiVolumeConfig(
                id: self.id,
                networkName: networkName,
                volumeLevel: self.volumeLevel,
                createdAt: self.createdAt,
                updatedAt: Date()
            )
        }
        if let volumeLevel = volumeLevel {
            config = WiFiVolumeConfig(
                id: config.id,
                networkName: config.networkName,
                volumeLevel: max(0.0, min(1.0, volumeLevel)),
                createdAt: config.createdAt,
                updatedAt: Date()
            )
        }
        return config
    }
    
    private init(id: UUID, networkName: String, volumeLevel: Float, createdAt: Date, updatedAt: Date) {
        self.id = id
        self.networkName = networkName
        self.volumeLevel = volumeLevel
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - 应用设置模型
struct AppSettings: Codable {
    var isMonitoringEnabled: Bool
    var showNotifications: Bool
    var launchAtStartup: Bool
    
    static let `default` = AppSettings(
        isMonitoringEnabled: true,
        showNotifications: true,
        launchAtStartup: false
    )
}

// MARK: - 通知名称扩展
extension Notification.Name {
    static let volumeDidChange = Notification.Name("volumeDidChange")
    static let wifiNetworkDidChange = Notification.Name("wifiNetworkDidChange")
    static let configurationDidChange = Notification.Name("configurationDidChange")
}

// MARK: - 错误类型定义
enum WiFiVolumeError: Error, LocalizedError {
    case wifiAccessDenied
    case volumeControlFailed
    case configurationCorrupted
    case networkNotFound
    case invalidVolumeLevel
    case serviceUnavailable
    
    var errorDescription: String? {
        switch self {
        case .wifiAccessDenied:
            return "无法访问Wi-Fi信息，请检查系统权限设置"
        case .volumeControlFailed:
            return "音量控制失败，请检查系统音频设置"
        case .configurationCorrupted:
            return "配置文件已损坏，将创建新的配置文件"
        case .networkNotFound:
            return "未找到指定的Wi-Fi网络"
        case .invalidVolumeLevel:
            return "音量值无效，请输入0-100之间的数值"
        case .serviceUnavailable:
            return "服务暂时不可用，请稍后重试"
        }
    }
}

// MARK: - 协议定义

// WiFi监控服务协议
protocol WiFiMonitorDelegate: AnyObject {
    func wifiDidConnect(to networkName: String)
    func wifiDidDisconnect()
    func wifiMonitoringDidFail(with error: WiFiVolumeError)
}

// 音量控制服务协议
protocol VolumeControlServiceProtocol {
    func getCurrentVolume() -> Float?
    func setVolume(_ volume: Float) -> Result<Void, WiFiVolumeError>
    func getDeviceDiagnostics() -> [String: Any]
}

// 配置管理协议
protocol ConfigurationManagerProtocol {
    func saveConfiguration(_ config: WiFiVolumeConfig) -> Result<Void, WiFiVolumeError>
    func getConfiguration(for networkName: String) -> WiFiVolumeConfig?
    func getAllConfigurations() -> [WiFiVolumeConfig]
    func deleteConfiguration(for networkName: String) -> Result<Void, WiFiVolumeError>
    func getAppSettings() -> AppSettings
    func saveAppSettings(_ settings: AppSettings) -> Result<Void, WiFiVolumeError>
    func hasConfiguration(for networkName: String) -> Bool
    func getConfigurationCount() -> Int
    func clearAllConfigurations() -> Result<Void, WiFiVolumeError>
    func resetAppSettings() -> Result<Void, WiFiVolumeError>
    func validateConfiguration(_ config: WiFiVolumeConfig) -> Result<Void, WiFiVolumeError>
}

// 通知服务协议
protocol NotificationServiceProtocol {
    func requestPermission(completion: @escaping (Bool) -> Void)
    func sendVolumeChangeNotification(networkName: String, volume: Float)
    func sendErrorNotification(message: String)
    func sendWiFiConnectionNotification(networkName: String, connected: Bool)
    func sendInfoNotification(title: String, message: String)
}

// 日志记录协议
protocol LoggerProtocol {
    static func logInfo(_ message: String)
    static func logWarning(_ message: String)
    static func logError(_ error: Error)
    static func logDebug(_ message: String)
}