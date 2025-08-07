import Foundation
import UserNotifications

// MARK: - 通知服务
class NotificationService: NSObject, NotificationServiceProtocol {
    
    // MARK: - Properties
    private let notificationCenter = UNUserNotificationCenter.current()
    private var hasPermission = false
    
    // 通知标识符
    private enum NotificationIdentifier {
        static let volumeChange = "wifi.volume.change"
        static let error = "wifi.volume.error"
        static let info = "wifi.volume.info"
    }
    
    // MARK: - Initialization
    override init() {
        super.init()
        notificationCenter.delegate = self
        checkCurrentPermissionStatus()
    }
    
    // MARK: - NotificationServiceProtocol
    
    func requestPermission(completion: @escaping (Bool) -> Void) {
        Logger.logInfo("请求通知权限")
        
        notificationCenter.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, error in
            DispatchQueue.main.async {
                if let error = error {
                    Logger.logError(error)
                    completion(false)
                    return
                }
                
                self?.hasPermission = granted
                
                if granted {
                    Logger.logInfo("通知权限已获得")
                } else {
                    Logger.logWarning("通知权限被拒绝")
                }
                
                completion(granted)
            }
        }
    }
    
    func sendVolumeChangeNotification(networkName: String, volume: Float) {
        Logger.logInfo("发送音量变化通知: \(networkName) -> \(Int(volume * 100))%")
        
        guard hasPermission else {
            Logger.logWarning("无通知权限，跳过音量变化通知")
            return
        }
        
        let content = UNMutableNotificationContent()
        content.title = "WiFi 音量控制"
        content.body = "已连接到 \(networkName)，音量已调整为 \(Int(volume * 100))%"
        content.sound = .default
        
        // 添加自定义数据
        content.userInfo = [
            "type": "volume_change",
            "networkName": networkName,
            "volume": volume
        ]
        
        // 创建请求
        let request = UNNotificationRequest(
            identifier: NotificationIdentifier.volumeChange,
            content: content,
            trigger: nil // 立即显示
        )
        
        // 发送通知
        notificationCenter.add(request) { error in
            if let error = error {
                Logger.logError(error)
            } else {
                Logger.logDebug("音量变化通知已发送")
            }
        }
    }
    
    func sendErrorNotification(message: String) {
        Logger.logInfo("发送错误通知: \(message)")
        
        guard hasPermission else {
            Logger.logWarning("无通知权限，跳过错误通知")
            return
        }
        
        let content = UNMutableNotificationContent()
        content.title = "WiFi 音量控制 - 错误"
        content.body = message
        content.sound = .default
        
        // 添加自定义数据
        content.userInfo = [
            "type": "error",
            "message": message
        ]
        
        // 创建请求
        let request = UNNotificationRequest(
            identifier: NotificationIdentifier.error,
            content: content,
            trigger: nil
        )
        
        // 发送通知
        notificationCenter.add(request) { error in
            if let error = error {
                Logger.logError(error)
            } else {
                Logger.logDebug("错误通知已发送")
            }
        }
    }
    
    func sendWiFiConnectionNotification(networkName: String, connected: Bool) {
        Logger.logInfo("发送WiFi连接通知: \(networkName) - \(connected ? "已连接" : "已断开")")
        
        guard hasPermission else {
            Logger.logWarning("无通知权限，跳过WiFi连接通知")
            return
        }
        
        let content = UNMutableNotificationContent()
        content.title = "WiFi 连接状态"
        content.body = connected ? "已连接到 \(networkName)" : "已从 \(networkName) 断开连接"
        content.sound = .default
        
        // 添加自定义数据
        content.userInfo = [
            "type": "wifi_connection",
            "networkName": networkName,
            "connected": connected
        ]
        
        // 创建请求
        let request = UNNotificationRequest(
            identifier: NotificationIdentifier.info,
            content: content,
            trigger: nil
        )
        
        // 发送通知
        notificationCenter.add(request) { error in
            if let error = error {
                Logger.logError(error)
            } else {
                Logger.logDebug("WiFi连接通知已发送")
            }
        }
    }
    
    // MARK: - Additional Methods
    
    /// 发送信息通知
    func sendInfoNotification(title: String, message: String) {
        Logger.logInfo("发送信息通知: \(title) - \(message)")
        
        guard hasPermission else {
            Logger.logWarning("无通知权限，跳过信息通知")
            return
        }
        
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = message
        content.sound = .default
        
        content.userInfo = [
            "type": "info",
            "title": title,
            "message": message
        ]
        
        let request = UNNotificationRequest(
            identifier: NotificationIdentifier.info,
            content: content,
            trigger: nil
        )
        
        notificationCenter.add(request) { error in
            if let error = error {
                Logger.logError(error)
            } else {
                Logger.logDebug("信息通知已发送")
            }
        }
    }
    
    
    /// 清除所有通知
    func clearAllNotifications() {
        Logger.logInfo("清除所有通知")
        notificationCenter.removeAllPendingNotificationRequests()
        notificationCenter.removeAllDeliveredNotifications()
    }
    
    /// 清除特定类型的通知
    func clearNotifications(withIdentifier identifier: String) {
        Logger.logInfo("清除通知: \(identifier)")
        notificationCenter.removePendingNotificationRequests(withIdentifiers: [identifier])
        notificationCenter.removeDeliveredNotifications(withIdentifiers: [identifier])
    }
    
    /// 检查当前权限状态
    private func checkCurrentPermissionStatus() {
        notificationCenter.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                self?.hasPermission = settings.authorizationStatus == .authorized
                Logger.logDebug("当前通知权限状态: \(settings.authorizationStatus.rawValue)")
            }
        }
    }
    
    /// 获取权限状态
    func getPermissionStatus(completion: @escaping (UNAuthorizationStatus) -> Void) {
        notificationCenter.getNotificationSettings { settings in
            DispatchQueue.main.async {
                completion(settings.authorizationStatus)
            }
        }
    }
}

// MARK: - UNUserNotificationCenterDelegate
extension NotificationService: UNUserNotificationCenterDelegate {
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        Logger.logDebug("即将显示通知: \(notification.request.identifier)")
        
        // 在应用前台时也显示通知
        if #available(macOS 11.0, *) {
            completionHandler([.banner, .sound])
        } else {
            completionHandler([.alert, .sound])
        }
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        Logger.logInfo("用户点击了通知: \(response.notification.request.identifier)")
        
        let userInfo = response.notification.request.content.userInfo
        
        // 根据通知类型处理点击事件
        if let type = userInfo["type"] as? String {
            handleNotificationResponse(type: type, userInfo: userInfo, actionIdentifier: response.actionIdentifier)
        }
        
        completionHandler()
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, openSettingsFor notification: UNNotification?) {
        Logger.logInfo("用户请求打开通知设置")
        
        // 可以在这里打开应用的设置界面
        // 或者引导用户到系统设置
    }
    
    // MARK: - Private Helper Methods
    
    private func handleNotificationResponse(type: String, userInfo: [AnyHashable: Any], actionIdentifier: String) {
        Logger.logDebug("处理通知响应: \(type), 动作: \(actionIdentifier)")
        
        switch type {
        case "volume_change":
            handleVolumeChangeNotificationResponse(userInfo: userInfo, actionIdentifier: actionIdentifier)
            
        case "error":
            handleErrorNotificationResponse(userInfo: userInfo, actionIdentifier: actionIdentifier)
            
        case "wifi_connection":
            handleWiFiConnectionNotificationResponse(userInfo: userInfo, actionIdentifier: actionIdentifier)
            
        case "info":
            handleInfoNotificationResponse(userInfo: userInfo, actionIdentifier: actionIdentifier)
            
        default:
            Logger.logWarning("未知的通知类型: \(type)")
        }
    }
    
    private func handleVolumeChangeNotificationResponse(userInfo: [AnyHashable: Any], actionIdentifier: String) {
        guard let networkName = userInfo["networkName"] as? String,
              let volume = userInfo["volume"] as? Float else {
            Logger.logWarning("音量变化通知数据不完整")
            return
        }
        
        Logger.logInfo("处理音量变化通知响应: \(networkName), 音量: \(volume)")
        
        // 这里可以添加特定的处理逻辑，比如打开配置窗口
        if actionIdentifier == UNNotificationDefaultActionIdentifier {
            // 用户点击了通知本身
            Logger.logDebug("用户点击了音量变化通知")
        }
    }
    
    private func handleErrorNotificationResponse(userInfo: [AnyHashable: Any], actionIdentifier: String) {
        guard let message = userInfo["message"] as? String else {
            Logger.logWarning("错误通知数据不完整")
            return
        }
        
        Logger.logInfo("处理错误通知响应: \(message)")
        
        if actionIdentifier == UNNotificationDefaultActionIdentifier {
            Logger.logDebug("用户点击了错误通知")
        }
    }
    
    private func handleWiFiConnectionNotificationResponse(userInfo: [AnyHashable: Any], actionIdentifier: String) {
        guard let networkName = userInfo["networkName"] as? String,
              let connected = userInfo["connected"] as? Bool else {
            Logger.logWarning("WiFi连接通知数据不完整")
            return
        }
        
        Logger.logInfo("处理WiFi连接通知响应: \(networkName), 连接状态: \(connected)")
        
        if actionIdentifier == UNNotificationDefaultActionIdentifier {
            Logger.logDebug("用户点击了WiFi连接通知")
        }
    }
    
    private func handleInfoNotificationResponse(userInfo: [AnyHashable: Any], actionIdentifier: String) {
        guard let title = userInfo["title"] as? String,
              let message = userInfo["message"] as? String else {
            Logger.logWarning("信息通知数据不完整")
            return
        }
        
        Logger.logInfo("处理信息通知响应: \(title) - \(message)")
        
        if actionIdentifier == UNNotificationDefaultActionIdentifier {
            Logger.logDebug("用户点击了信息通知")
        }
    }
}