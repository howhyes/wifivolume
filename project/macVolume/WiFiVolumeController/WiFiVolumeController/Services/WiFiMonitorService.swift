import Foundation
import CoreWLAN
import AppKit
import SystemConfiguration

// MARK: - SCDynamicStore 回调函数

/// SCDynamicStore 网络配置变化回调函数
/// - Parameters:
///   - store: SCDynamicStore 实例
///   - changedKeys: 发生变化的配置键数组
///   - info: 用户信息指针
private func networkConfigurationCallback(
    store: SCDynamicStore,
    changedKeys: CFArray,
    info: UnsafeMutableRawPointer?
) {
    guard let info = info else { return }
    
    // 从用户信息指针恢复 WiFiMonitorService 实例
    let service = Unmanaged<WiFiMonitorService>.fromOpaque(info).takeUnretainedValue()
    
    // 将 CFArray 转换为 Swift 数组
    let keys = changedKeys as NSArray as! [String]
    
    // 在主队列中处理网络配置变化
    DispatchQueue.main.async {
        service.processNetworkConfigurationChange(changedKeys: keys)
    }
}

// MARK: - WiFi监控服务
class WiFiMonitorService: NSObject {
    
    // MARK: - Properties
    weak var delegate: WiFiMonitorDelegate?
    private var wlanClient: CWWiFiClient?
    private var currentInterface: CWInterface?
    private var isMonitoring = false
    private var monitoringTimer: Timer?
    private var lastKnownNetworkName: String?
    
    // 性能优化：智能缓存机制
    private var cachedNetworkName: String?
    private var cacheTimestamp: Date?
    private let cacheValidDuration: TimeInterval = 3.0 // 缓存3秒有效，大幅减少系统调用
    private var isRefreshing = false // 防止并发刷新
    private let refreshQueue = DispatchQueue(label: "WiFiRefresh", qos: .background)
    
    // 异步处理优化
    private let wifiAPIQueue = DispatchQueue(label: "WiFiAPI", qos: .utility) // 专用于WiFi API调用的后台队列
    private let debounceQueue = DispatchQueue(label: "WiFiDebounce", qos: .userInitiated) // 防抖处理队列
    
    // 高级异步处理
    private let highPriorityQueue = DispatchQueue(label: "WiFiHighPriority", qos: .userInitiated) // 高优先级任务队列
    private let batchProcessingQueue = DispatchQueue(label: "WiFiBatchProcessing", qos: .background) // 批处理队列
    private let concurrentQueue = DispatchQueue(label: "WiFiConcurrent", qos: .utility, attributes: .concurrent) // 并发队列
    
    // 并发控制
    private let semaphore = DispatchSemaphore(value: 3) // 限制并发 WiFi API 调用数量
    private var activeTaskCount = 0
    private let taskCountLock = NSLock()
    
    // 任务优先级管理
    private var pendingHighPriorityTasks: [() -> Void] = []
    private var pendingLowPriorityTasks: [() -> Void] = []
    private let taskQueueLock = NSLock()
    
    // 防抖机制
    private var debounceTimer: DispatchSourceTimer?
    private let debounceInterval: TimeInterval = 1.0 // 防抖间隔1秒
    private var pendingNetworkChange: (from: String?, to: String?)?
    
    // SCDynamicStore 网络监控
    private var dynamicStore: SCDynamicStore?
    private var runLoopSource: CFRunLoopSource?
    private let networkMonitorQueue = DispatchQueue(label: "NetworkMonitor", qos: .userInitiated)
    
    // 智能轮询优化（作为备用机制）
    private var networkStableCount = 0
    private var currentPollingInterval: TimeInterval = 2.0
    private let fastPollingInterval: TimeInterval = 2.0    // 网络变化时快速轮询
    private let normalPollingInterval: TimeInterval = 3.0  // 正常轮询
    private let slowPollingInterval: TimeInterval = 30.0   // 网络稳定时慢速轮询
    private var useFallbackPolling = false // 是否使用备用轮询机制
    
    // MARK: - Initialization
    override init() {
        super.init()
        setupWiFiClient()
    }
    
    deinit {
        stopMonitoring()
        // 确保清理所有异步资源
        cancelPendingDebounce()
        cleanupDynamicStore()
        cleanupAsyncResources()
    }
    
    // MARK: - Public Methods
    
    func startMonitoring() {
        guard !isMonitoring else { return }
        
        Logger.logInfo("开始WiFi监控")
        isMonitoring = true
        
        // 获取当前网络状态
        lastKnownNetworkName = getCurrentNetworkName()
        if let networkName = lastKnownNetworkName {
            Logger.logInfo("当前连接的网络: \(networkName)")
        } else {
            Logger.logInfo("当前未连接WiFi网络")
        }
        
        // 优先尝试使用 SCDynamicStore 进行事件驱动监控
        if setupDynamicStoreMonitoring() {
            Logger.logInfo("使用 SCDynamicStore 进行网络监控")
            useFallbackPolling = false
        } else {
            Logger.logWarning("SCDynamicStore 设置失败，使用备用轮询机制")
            useFallbackPolling = true
            setupMonitoringTimer()
        }
        
        // 设置系统事件监听
        setupEventListening()
    }
    
    func stopMonitoring() {
        guard isMonitoring else { return }
        
        Logger.logInfo("停止WiFi监控")
        isMonitoring = false
        
        // 清理 SCDynamicStore 监控
        cleanupDynamicStore()
        
        // 停止定时器（备用机制）
        monitoringTimer?.invalidate()
        monitoringTimer = nil
        
        // 取消防抖操作
        cancelPendingDebounce()
        
        // 停止事件监听
        stopEventListening()
    }
    
    func getCurrentNetworkName() -> String? {
        return PerformanceMonitor.shared.measure(operation: "获取当前网络名称") {
            // 智能缓存：检查缓存是否有效
            if let cachedName = cachedNetworkName,
               let timestamp = cacheTimestamp,
               Date().timeIntervalSince(timestamp) < cacheValidDuration {
                Logger.logDebug("使用缓存的网络名称: \(cachedName)")
                recordCacheHit()
                return cachedName
            }
            
            // 如果正在刷新，返回缓存值避免重复调用
            if isRefreshing {
                Logger.logDebug("正在刷新中，返回缓存值: \(cachedNetworkName ?? "无")")
                recordCacheHit() // 虽然是旧缓存，但避免了系统调用
                return cachedNetworkName
            }
            
            // 记录缓存未命中
            recordCacheMiss()
            
            // 异步刷新网络信息，立即返回缓存值
            refreshNetworkInfoAsync()
            return cachedNetworkName
        }
    }
    
    /// 异步获取当前网络名称（完全非阻塞）
    func getCurrentNetworkNameAsync(completion: @escaping (String?) -> Void) {
        // 检查缓存是否有效
        if let cachedName = cachedNetworkName,
           let timestamp = cacheTimestamp,
           Date().timeIntervalSince(timestamp) < cacheValidDuration {
            Logger.logDebug("使用缓存的网络名称: \(cachedName)")
            recordCacheHit()
            completion(cachedName)
            return
        }
        
        // 使用优化的任务调度
        scheduleTask({
            let networkName = self.getNetworkNameDirect()
            
            DispatchQueue.main.async {
                self.updateNetworkCache(networkName)
                completion(networkName)
            }
        }, priority: .normal)
    }
    
    /// 异步刷新网络信息（优化版本）
    private func refreshNetworkInfoAsync() {
        guard !isRefreshing else { return }
        isRefreshing = true
        
        // 使用低优先级任务进行后台刷新
        scheduleTask({
            let networkName = self.getNetworkNameDirect()
            
            DispatchQueue.main.async {
                self.isRefreshing = false
                self.updateNetworkCache(networkName)
            }
        }, priority: .low)
    }
    
    /// 直接获取网络名称（在后台队列执行）
    private func getNetworkNameDirect() -> String? {
        Logger.logDebug("开始获取当前网络名称...")
        
        // 方法1: 使用system_profiler (macOS Sequoia兼容)
        if let networkName = getNetworkNameFromSystem() {
            return networkName
        }
        
        // 方法2: 使用CoreWLAN接口 (可能在新系统中失效)
        if let networkName = getNetworkNameFromCoreWLAN() {
            return networkName
        }
        
        // 方法3: 使用airport命令 (备用)
        if let networkName = getNetworkNameFromAirport() {
            return networkName
        }
        
        Logger.logDebug("未连接到WiFi网络")
        return nil
    }
    
    /// 更新网络缓存
    private func updateNetworkCache(_ networkName: String?) {
        cachedNetworkName = networkName
        cacheTimestamp = Date()
        Logger.logDebug("更新网络缓存: \(networkName ?? "无")")
    }
    
    /// 清除缓存
    private func invalidateCache() {
        cachedNetworkName = nil
        cacheTimestamp = nil
    }
    
    /// 获取系统网络名称
    private func getSystemNetworkName() -> String? {
        // 方法1: 使用 networksetup 命令
        let task = Process()
        task.launchPath = "/usr/sbin/networksetup"
        task.arguments = ["-getairportnetwork", "en0"]
        
        let pipe = Pipe()
        task.standardOutput = pipe
        
        do {
            try task.run()
            task.waitUntilExit()
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                let trimmedOutput = output.trimmingCharacters(in: .whitespacesAndNewlines)
                
                // 处理输出格式: "Current Wi-Fi Network: YourSSID" 或 "You are not associated with an AirPort network."
                if trimmedOutput.contains("Current Wi-Fi Network:") {
                    let components = trimmedOutput.components(separatedBy: "Current Wi-Fi Network:")
                    if components.count >= 2 {
                        let ssid = components[1].trimmingCharacters(in: .whitespacesAndNewlines)
                        if !ssid.isEmpty && !ssid.contains("You are not associated") {
                            return cleanSSIDString(ssid)
                        }
                    }
                }
            }
        } catch {
            Logger.logDebug("使用networksetup获取网络名称失败: \(error)")
        }
        
        return nil
    }
    
    func isWiFiEnabled() -> Bool {
        guard let interface = currentInterface else { return false }
        return interface.powerOn()
    }
    
    func getConnectionInfo() -> (ssid: String?, bssid: String?, rssi: Int?) {
        guard let interface = currentInterface,
              interface.powerOn() else {
            return (nil, nil, nil)
        }
        
        let ssid = interface.ssid()
        let bssid = interface.bssid()
        let rssi = interface.rssiValue()
        
        return (ssid, bssid, rssi != 0 ? Int(rssi) : nil)
    }
    
    /// 异步获取连接信息
    func getConnectionInfoAsync(completion: @escaping ((ssid: String?, bssid: String?, rssi: Int?)) -> Void) {
        wifiAPIQueue.async { [weak self] in
            guard let self = self else {
                completion((nil, nil, nil))
                return
            }
            
            guard let interface = self.currentInterface,
                  interface.powerOn() else {
                completion((nil, nil, nil))
                return
            }
            
            let ssid = interface.ssid()
            let bssid = interface.bssid()
            let rssi = interface.rssiValue()
            
            let result = (ssid: ssid, bssid: bssid, rssi: rssi != 0 ? Int(rssi) : nil)
            
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }
    
    // MARK: - Private Methods
    
    // MARK: - SCDynamicStore 网络监控
    
    /// 设置 SCDynamicStore 网络监控
    /// - Returns: 是否设置成功
    private func setupDynamicStoreMonitoring() -> Bool {
        // 创建 SCDynamicStore 上下文
        var context = SCDynamicStoreContext(
            version: 0,
            info: UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque()),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        
        // 创建 SCDynamicStore
        guard let store = SCDynamicStoreCreate(
            kCFAllocatorDefault,
            "WiFiVolumeController" as CFString,
            networkConfigurationCallback,
            &context
        ) else {
            Logger.logError(WiFiVolumeError.wifiAccessDenied)
            return false
        }
        
        dynamicStore = store
        
        // 设置要监控的网络配置键
        let keys = [
            "State:/Network/Global/IPv4",
            "State:/Network/Global/IPv6",
            "State:/Network/Interface/en0/AirPort",
            "State:/Network/Interface/en1/AirPort",
            "Setup:/Network/Interface/en0/AirPort",
            "Setup:/Network/Interface/en1/AirPort"
        ] as CFArray
        
        let patterns = [
            "State:/Network/Interface/.*/AirPort",
            "State:/Network/Interface/.*/IPv4",
            "State:/Network/Global/.*"
        ] as CFArray
        
        // 设置监控的键和模式
        if !SCDynamicStoreSetNotificationKeys(store, keys, patterns) {
            Logger.logError(WiFiVolumeError.wifiAccessDenied)
            cleanupDynamicStore()
            return false
        }
        
        // 创建运行循环源
        runLoopSource = SCDynamicStoreCreateRunLoopSource(kCFAllocatorDefault, store, 0)
        guard let source = runLoopSource else {
            Logger.logError(WiFiVolumeError.wifiAccessDenied)
            cleanupDynamicStore()
            return false
        }
        
        // 在后台队列中添加到运行循环
        networkMonitorQueue.async { [weak self] in
            guard let self = self else { return }
            
            let runLoop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(runLoop, source, CFRunLoopMode.defaultMode)
            
            Logger.logInfo("SCDynamicStore 监控已启动")
            
            // 运行循环
            while self.isMonitoring && self.dynamicStore != nil {
                let result = CFRunLoopRunInMode(CFRunLoopMode.defaultMode, 1.0, true)
                if result == CFRunLoopRunResult.stopped || result == CFRunLoopRunResult.finished {
                    break
                }
            }
            
            Logger.logInfo("SCDynamicStore 监控循环结束")
        }
        
        return true
    }
    
    /// 清理 SCDynamicStore 资源
    private func cleanupDynamicStore() {
        if let source = runLoopSource {
            networkMonitorQueue.async {
                let runLoop = CFRunLoopGetCurrent()
                CFRunLoopRemoveSource(runLoop, source, CFRunLoopMode.defaultMode)
                CFRunLoopStop(runLoop)
            }
            runLoopSource = nil
        }
        
        dynamicStore = nil
        Logger.logInfo("SCDynamicStore 资源已清理")
    }
    
    /// 处理网络配置变化的回调（内部方法，由 SCDynamicStore 回调调用）
    internal func processNetworkConfigurationChange(changedKeys: [String]) {
        Logger.logDebug("网络配置变化: \(changedKeys)")
        
        // 检查是否是 WiFi 相关的变化
        let wifiRelatedKeys = changedKeys.filter { key in
            key.contains("AirPort") || 
            key.contains("IPv4") || 
            key.contains("IPv6") ||
            key.contains("Global")
        }
        
        if !wifiRelatedKeys.isEmpty {
            Logger.logInfo("检测到 WiFi 相关配置变化: \(wifiRelatedKeys)")
            
            // 延迟一点时间让网络状态稳定
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.handleNetworkStateChange()
            }
        }
    }
    
    /// 处理网络状态变化
    private func handleNetworkStateChange() {
        // 清除缓存，强制获取最新状态
        invalidateCache()
        
        // 异步获取当前网络状态
        getCurrentNetworkNameAsync { [weak self] currentNetworkName in
            guard let self = self else { return }
            
            let networkChanged = currentNetworkName != self.lastKnownNetworkName
            
            if networkChanged {
                Logger.logInfo("SCDynamicStore 检测到网络变化: \(self.lastKnownNetworkName ?? "无") → \(currentNetworkName ?? "无")")
                self.handleNetworkChange(from: self.lastKnownNetworkName, to: currentNetworkName)
                self.lastKnownNetworkName = currentNetworkName
            }
        }
    }
    
    private func setupWiFiClient() {
        Logger.logInfo("初始化WiFi客户端")
        
        wlanClient = CWWiFiClient.shared()
        
        // 尝试多个接口，优先选择活跃的接口
        currentInterface = findActiveWiFiInterface()
        
        if let interface = currentInterface {
            Logger.logInfo("WiFi接口初始化成功: \(interface.interfaceName ?? "未知")")
        } else {
            Logger.logError(WiFiVolumeError.wifiAccessDenied)
            delegate?.wifiMonitoringDidFail(with: .wifiAccessDenied)
        }
    }
    
    private func setupMonitoringTimer() {
        guard useFallbackPolling else {
            Logger.logInfo("使用 SCDynamicStore 监控，跳过定时器设置")
            return
        }
        
        // 智能轮询：根据网络状态动态调整检查间隔
        currentPollingInterval = fastPollingInterval
        scheduleNextPolling()
        Logger.logInfo("WiFi监控定时器已启动（备用轮询模式）")
    }
    
    /// 调度下一次轮询（仅在备用模式下使用）
    private func scheduleNextPolling() {
        guard useFallbackPolling else { return }
        
        monitoringTimer?.invalidate()
        monitoringTimer = Timer.scheduledTimer(withTimeInterval: currentPollingInterval, repeats: false) { [weak self] _ in
            self?.checkWiFiStatus()
            self?.scheduleNextPolling() // 递归调度下一次
        }
        Logger.logDebug("下次轮询间隔: \(currentPollingInterval)秒（备用模式）")
    }
    
    /// 根据网络状态调整轮询间隔（仅在备用模式下使用）
    private func adjustPollingInterval(networkChanged: Bool) {
        guard useFallbackPolling else { return }
        
        if networkChanged {
            // 网络发生变化，使用快速轮询
            currentPollingInterval = fastPollingInterval
            networkStableCount = 0
            Logger.logInfo("网络状态变化，切换到快速轮询模式（备用）")
        } else {
            // 网络稳定，逐渐增加轮询间隔
            networkStableCount += 1
            if networkStableCount < 3 {
                currentPollingInterval = fastPollingInterval
            } else if networkStableCount < 10 {
                currentPollingInterval = normalPollingInterval
            } else {
                currentPollingInterval = slowPollingInterval
            }
            Logger.logDebug("网络稳定计数: \(networkStableCount), 轮询间隔: \(currentPollingInterval)秒（备用）")
        }
    }
    
    private func checkWiFiStatus() {
        guard isMonitoring && useFallbackPolling else { return }
        
        // 使用完全异步的方式获取网络状态
        getCurrentNetworkNameAsync { [weak self] currentNetworkName in
            guard let self = self else { return }
            
            let networkChanged = currentNetworkName != self.lastKnownNetworkName
            
            // 调整轮询间隔
            self.adjustPollingInterval(networkChanged: networkChanged)
            
            // 检查网络状态变化
            if networkChanged {
                Logger.logDebug("WiFi状态变化检测（备用轮询）: \(self.lastKnownNetworkName ?? "无") → \(currentNetworkName ?? "无")")
                self.handleNetworkChange(from: self.lastKnownNetworkName, to: currentNetworkName)
                self.lastKnownNetworkName = currentNetworkName
            }
        }
    }
    
    private func handleNetworkChange(from oldNetwork: String?, to newNetwork: String?) {
        Logger.logInfo("检测到WiFi网络变化: \(oldNetwork ?? "无") -> \(newNetwork ?? "无")")
        
        // 使用防抖机制，避免频繁触发
        debouncedHandleNetworkChange(from: oldNetwork, to: newNetwork)
    }
    
    /// 防抖处理网络变化
    private func debouncedHandleNetworkChange(from oldNetwork: String?, to newNetwork: String?) {
        // 取消之前的防抖定时器
        debounceTimer?.cancel()
        
        // 保存待处理的网络变化
        pendingNetworkChange = (from: oldNetwork, to: newNetwork)
        
        // 创建新的防抖定时器
        debounceTimer = DispatchSource.makeTimerSource(queue: debounceQueue)
        debounceTimer?.schedule(deadline: .now() + debounceInterval)
        debounceTimer?.setEventHandler { [weak self] in
            self?.processPendingNetworkChange()
        }
        debounceTimer?.resume()
        
        Logger.logDebug("网络变化已加入防抖队列，将在 \(debounceInterval) 秒后处理")
    }
    
    /// 处理待处理的网络变化
    private func processPendingNetworkChange() {
        guard let change = pendingNetworkChange else { return }
        
        // 清除待处理的变化
        pendingNetworkChange = nil
        debounceTimer?.cancel()
        debounceTimer = nil
        
        Logger.logInfo("处理防抖后的网络变化: \(change.from ?? "无") -> \(change.to ?? "无")")
        
        // 在主队列执行实际的网络变化处理
        DispatchQueue.main.async { [weak self] in
            self?.executeNetworkChange(from: change.from, to: change.to)
        }
    }
    
    /// 执行实际的网络变化处理
    private func executeNetworkChange(from oldNetwork: String?, to newNetwork: String?) {
        // 处理断开连接
        if oldNetwork != nil && newNetwork == nil {
            Logger.logInfo("WiFi已断开连接")
            delegate?.wifiDidDisconnect()
        }
        
        // 处理新连接
        if let newNetworkName = newNetwork {
            Logger.logInfo("已连接到WiFi: \(newNetworkName)")
            delegate?.wifiDidConnect(to: newNetworkName)
        }
        
        // 通知UI更新
        NotificationCenter.default.post(name: .wifiNetworkDidChange, object: newNetwork)
    }
    
    private func setupEventListening() {
        // 尝试设置系统通知监听
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleSystemWakeup),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleSystemSleep),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )
        
        Logger.logInfo("系统事件监听已设置")
    }
    
    private func stopEventListening() {
        NotificationCenter.default.removeObserver(self)
        Logger.logInfo("系统事件监听已停止")
    }
    
    @objc private func handleSystemWakeup() {
        Logger.logInfo("系统唤醒，重新检查WiFi状态")
        
        // 延迟一点时间让系统稳定
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.checkWiFiStatus()
        }
    }
    
    @objc private func handleSystemSleep() {
        Logger.logInfo("系统即将休眠")
    }
    
    // MARK: - Public Helper Methods
    
    /// 手动触发网络状态检查
    func forceNetworkCheck() {
        Logger.logInfo("手动触发网络状态检查")
        // 清除缓存并强制刷新
        invalidateCache()
        // 取消任何待处理的防抖操作
        cancelPendingDebounce()
        checkWiFiStatus()
    }
    
    /// 强制刷新网络信息（清除缓存）
    func forceRefresh() {
        Logger.logInfo("强制刷新网络状态")
        invalidateCache()
        // 取消任何待处理的防抖操作
        cancelPendingDebounce()
        refreshNetworkInfoAsync()
    }
    
    /// 取消待处理的防抖操作
    private func cancelPendingDebounce() {
        debounceTimer?.cancel()
        debounceTimer = nil
        pendingNetworkChange = nil
        Logger.logDebug("已取消待处理的防抖操作")
    }
    
    /// 获取缓存的网络名称（不触发刷新）
    func getCachedNetworkName() -> String? {
        return cachedNetworkName
    }
    
    /// 检查缓存是否有效
    func isCacheValid() -> Bool {
        guard let timestamp = cacheTimestamp else { return false }
        return Date().timeIntervalSince(timestamp) < cacheValidDuration
    }
    
    /// 重新初始化WiFi客户端
    func reinitializeClient() {
        Logger.logInfo("重新初始化WiFi客户端")
        
        let wasMonitoring = isMonitoring
        if wasMonitoring {
            stopMonitoring()
        }
        
        setupWiFiClient()
        
        if wasMonitoring {
            startMonitoring()
        }
    }
    
    /// 获取当前监控模式
    func getMonitoringMode() -> String {
        if !isMonitoring {
            return "未监控"
        } else if useFallbackPolling {
            return "备用轮询模式"
        } else {
            return "SCDynamicStore 事件模式"
        }
    }
    
    /// 检查 SCDynamicStore 是否可用
    func isDynamicStoreAvailable() -> Bool {
        return dynamicStore != nil && !useFallbackPolling
    }
    
    /// 强制切换到备用轮询模式
    func switchToFallbackPolling() {
        guard !useFallbackPolling else { return }
        
        Logger.logInfo("切换到备用轮询模式")
        
        // 清理 SCDynamicStore
        cleanupDynamicStore()
        useFallbackPolling = true
        
        // 如果正在监控，启动轮询定时器
        if isMonitoring {
            setupMonitoringTimer()
        }
    }
    
    /// 获取可用的WiFi网络列表（用于调试）
    func scanAvailableNetworks() -> [String] {
        guard let interface = currentInterface,
              interface.powerOn() else {
            Logger.logWarning("无法扫描网络：WiFi接口不可用")
            return []
        }
        
        do {
            let networks = try interface.scanForNetworks(withSSID: nil)
            let networkNames = networks.compactMap { $0.ssid }.sorted()
            Logger.logDebug("扫描到 \(networkNames.count) 个网络")
            return networkNames
        } catch {
            Logger.logError(error)
            return []
        }
    }
    
    /// 异步扫描可用的WiFi网络列表
    func scanAvailableNetworksAsync(completion: @escaping ([String]) -> Void) {
        wifiAPIQueue.async { [weak self] in
            guard let self = self else {
                completion([])
                return
            }
            
            guard let interface = self.currentInterface,
                  interface.powerOn() else {
                Logger.logWarning("无法扫描网络：WiFi接口不可用")
                DispatchQueue.main.async {
                    completion([])
                }
                return
            }
            
            do {
                let networks = try interface.scanForNetworks(withSSID: nil)
                let networkNames = networks.compactMap { $0.ssid }.sorted()
                Logger.logDebug("扫描到 \(networkNames.count) 个网络")
                
                DispatchQueue.main.async {
                    completion(networkNames)
                }
            } catch {
                Logger.logError(error)
                DispatchQueue.main.async {
                    completion([])
                }
            }
        }
    }
    
    // MARK: - 个人热点检测
    
    /// 获取个人热点的实际SSID
    private func getPersonalHotspotSSID() -> String? {
        // 方法1: 尝试通过系统配置获取热点SSID
        if let hotspotSSID = getHotspotSSIDFromSystem() {
            let cleanSSID = cleanSSIDString(hotspotSSID)
            return "📱 \(cleanSSID)"
        }
        
        // 方法2: 通过WiFi配置获取
        if let wifiSSID = getHotspotSSIDFromWiFi() {
            let cleanSSID = cleanSSIDString(wifiSSID)
            return "📱 \(cleanSSID)"
        }
        
        return nil
    }
    
    /// 获取通过USB连接的设备名称
    private func getUSBDeviceName() -> String? {
        let task = Process()
        task.launchPath = "/usr/sbin/system_profiler"
        task.arguments = ["SPUSBDataType"]
        
        let pipe = Pipe()
        task.standardOutput = pipe
        
        do {
            try task.run()
            task.waitUntilExit()
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                // 查找iPhone或其他移动设备
                let lines = output.components(separatedBy: .newlines)
                for line in lines {
                    if line.contains("iPhone") || line.contains("iPad") {
                        return line.trimmingCharacters(in: .whitespacesAndNewlines)
                            .replacingOccurrences(of: "iPhone", with: "iPhone")
                            .replacingOccurrences(of: "iPad", with: "iPad")
                            .trimmingCharacters(in: CharacterSet(charactersIn: " :"))
                    }
                }
            }
        } catch {
            Logger.logDebug("获取USB设备名称失败: \(error)")
        }
        
        return nil
    }
    
    /// 获取蓝牙连接的设备名称
    private func getBluetoothDeviceName() -> String? {
        let task = Process()
        task.launchPath = "/usr/sbin/system_profiler"
        task.arguments = ["SPBluetoothDataType"]
        
        let pipe = Pipe()
        task.standardOutput = pipe
        
        do {
            try task.run()
            task.waitUntilExit()
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                // 查找连接的蓝牙设备
                let lines = output.components(separatedBy: .newlines)
                for (index, line) in lines.enumerated() {
                    if line.contains("Connected: Yes") {
                        // 查找设备名称（通常在上一行或前几行）
                        if index > 0 {
                            let deviceLine = lines[index - 1]
                            let deviceName = deviceLine.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !deviceName.isEmpty && !deviceName.contains("Connected") {
                                return deviceName
                            }
                        }
                    }
                }
            }
        } catch {
            Logger.logDebug("获取蓝牙设备名称失败: \(error)")
        }
        
        return nil
    }
    
    /// 从系统配置获取热点SSID
    private func getHotspotSSIDFromSystem() -> String? {
        // 使用 networksetup 命令获取当前WiFi网络名称
        let task = Process()
        task.launchPath = "/usr/sbin/networksetup"
        task.arguments = ["-getairportnetwork", "en0"]
        
        let pipe = Pipe()
        task.standardOutput = pipe
        
        do {
            try task.run()
            task.waitUntilExit()
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                // 解析输出格式: "Current Wi-Fi Network: YourSSID"
                let components = output.components(separatedBy: ":")
                if components.count >= 2 {
                    let ssid = components[1].trimmingCharacters(in: .whitespacesAndNewlines)
                    if !ssid.isEmpty && !ssid.contains("You are not associated") {
                        return cleanSSIDString(ssid)
                    }
                }
            }
        } catch {
            Logger.logDebug("获取系统WiFi网络名称失败: \(error)")
        }
        
        return nil
    }
    
    /// 从WiFi配置获取热点SSID
    private func getHotspotSSIDFromWiFi() -> String? {
        // 使用 iwgetid 命令（如果可用）
        let task = Process()
        task.launchPath = "/usr/local/bin/iwgetid"
        task.arguments = ["-r"]
        
        let pipe = Pipe()
        task.standardOutput = pipe
        
        do {
            try task.run()
            task.waitUntilExit()
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let ssid = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) {
                if !ssid.isEmpty {
                    return ssid
                }
            }
        } catch {
            Logger.logDebug("使用iwgetid获取SSID失败: \(error)")
        }
        
        // 备用方法：使用 airport 命令
        return getSSIDFromAirport()
    }
    
    /// 使用 airport 命令获取SSID
    private func getSSIDFromAirport() -> String? {
        let task = Process()
        task.launchPath = "/System/Library/PrivateFrameworks/Apple80211.framework/Versions/Current/Resources/airport"
        task.arguments = ["-I"]
        
        let pipe = Pipe()
        task.standardOutput = pipe
        
        do {
            try task.run()
            task.waitUntilExit()
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                // 解析 airport -I 输出中的SSID
                let lines = output.components(separatedBy: .newlines)
                for line in lines {
                    if line.contains("SSID:") {
                        let components = line.components(separatedBy: ":")
                        if components.count >= 2 {
                            let ssid = components[1].trimmingCharacters(in: .whitespacesAndNewlines)
                            if !ssid.isEmpty {
                                return cleanSSIDString(ssid)
                            }
                        }
                    }
                }
            }
        } catch {
            Logger.logDebug("使用airport命令获取SSID失败: \(error)")
        }
        
        return nil
    }
    
    // MARK: - 接口检测工具方法
    
    /// 查找活跃的WiFi接口
    /// - Returns: 最活跃的WiFi接口
    private func findActiveWiFiInterface() -> CWInterface? {
        guard let client = wlanClient else { return nil }
        
        // 方法1: 获取所有接口并选择最活跃的
        let interfaces = client.interfaces()
        
        if let interfaces = interfaces, !interfaces.isEmpty {
            Logger.logDebug("发现 \(interfaces.count) 个WiFi接口")
            
            // 优先选择已连接且开启的接口
            for interface in interfaces {
                if interface.powerOn() {
                    let ssid = interface.ssid()
                    if ssid != nil {
                        Logger.logInfo("选择活跃接口: \(interface.interfaceName ?? "未知")")
                        return interface
                    }
                }
            }
            
            // 如果没有连接的接口，选择第一个开启的接口
            for interface in interfaces {
                if interface.powerOn() {
                    Logger.logInfo("选择开启的接口: \(interface.interfaceName ?? "未知")")
                    return interface
                }
            }
            
            // 如果都没有连接，返回默认接口
            if let defaultInterface = client.interface() {
                Logger.logInfo("使用默认接口: \(defaultInterface.interfaceName ?? "未知")")
                return defaultInterface
            }
        }
        
        // 方法2: 使用默认接口
        return client.interface()
    }
    
    /// 获取所有可用的WiFi接口名称
    private func getAvailableInterfaces() -> [String] {
        guard let client = wlanClient else { return [] }
        
        let interfaces = client.interfaces()
        return interfaces?.compactMap { $0.interfaceName } ?? []
    }
    
    // MARK: - 字符串处理工具方法
    
    /// 清理和验证SSID字符串，确保正确显示
    /// - Parameter ssid: 原始SSID字符串
    /// - Returns: 清理后的SSID字符串
    private func cleanSSIDString(_ ssid: String) -> String {
        // 移除控制字符和不可见字符
        let controlChars = CharacterSet.controlCharacters
        let cleaned = ssid.trimmingCharacters(in: controlChars)
        
        // 处理Unicode字符，确保正确显示
        // 使用CharacterSet来过滤控制字符和格式字符
        var filtered = ""
        for scalar in cleaned.unicodeScalars {
            let generalCategory = scalar.properties.generalCategory
            // 过滤控制字符(Cc)、格式字符(Cf)、私有使用区(Co)、代理(Cs)、未分配(Cn)
            if generalCategory != .control && 
               generalCategory != .format && 
               generalCategory != .privateUse && 
               generalCategory != .surrogate && 
               generalCategory != .unassigned {
                filtered.unicodeScalars.append(scalar)
            }
        }
        
        // 如果过滤后为空，返回原始字符串的转义版本
        if filtered.isEmpty {
            return ssid.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ssid
        }
        
        return filtered
    }
    
    /// 验证WiFi名称是否有效
    private func isValidSSID(_ ssid: String) -> Bool {
        // 检查长度限制（通常WiFi SSID最长32字节）
        guard ssid.count <= 32 else { return false }
        
        // 检查是否只包含空格或特殊字符
        let trimmed = ssid.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        
        // 检查是否包含非法字符
        let allowedChars = CharacterSet.alphanumerics
            .union(CharacterSet(charactersIn: " -_.~!@#$%^&*()+=`[]{}\\|;:'\",.<>/?"))
        
        let invalidChars = CharacterSet(charactersIn: trimmed).subtracting(allowedChars)
        return invalidChars.isEmpty
    }
    
    /// 从CoreWLAN获取网络名称
    private func getNetworkNameFromCoreWLAN() -> String? {
        guard let interface = currentInterface else {
            Logger.logDebug("WiFi接口不可用")
            return nil
        }
        
        // 检查接口是否开启
        guard interface.powerOn() else {
            Logger.logDebug("WiFi接口未开启")
            return nil
        }
        
        // 获取当前连接的网络
        let ssid = interface.ssid()
        let rssi = interface.rssiValue()
        
        if let ssid = ssid, !ssid.isEmpty {
            let cleanSSID = cleanSSIDString(ssid)
            
            // 更新缓存
            cachedNetworkName = cleanSSID
            cacheTimestamp = Date()
            
            Logger.logDebug("从CoreWLAN获取到网络: \(cleanSSID)")
            return cleanSSID
        }
        
        return nil
    }
    
    /// 从system_profiler获取网络名称 (macOS Sequoia兼容)
    private func getNetworkNameFromSystem() -> String? {
        return executeSystemCommand(
            path: "/usr/sbin/system_profiler",
            arguments: ["SPAirPortDataType"],
            parser: { output in
                let lines = output.components(separatedBy: .newlines)
                
                // 查找当前网络信息
                for (index, line) in lines.enumerated() {
                    if line.contains("Current Network Information:") {
                        // 下一行包含网络名称
                        if index + 1 < lines.count {
                            let networkLine = lines[index + 1].trimmingCharacters(in: .whitespacesAndNewlines)
                            
                            // 移除可能的缩进和冒号
                            let cleanSSID = networkLine
                                .replacingOccurrences(of: "^-\\s*", with: "", options: .regularExpression)
                                .replacingOccurrences(of: ":", with: "")
                                .trimmingCharacters(in: .whitespacesAndNewlines)
                            
                            if !cleanSSID.isEmpty {
                                let finalSSID = self.cleanSSIDString(cleanSSID)
                                Logger.logDebug("从system_profiler获取到网络: \(finalSSID)")
                                return finalSSID
                            }
                        }
                    }
                }
                return nil
            }
        )
    }
    
    /// 通用的系统命令执行方法（在后台队列执行）
    private func executeSystemCommand<T>(
        path: String,
        arguments: [String],
        parser: (String) -> T?
    ) -> T? {
        let task = Process()
        task.launchPath = path
        task.arguments = arguments
        
        let pipe = Pipe()
        task.standardOutput = pipe
        
        do {
            try task.run()
            task.waitUntilExit()
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                return parser(output)
            }
        } catch {
            Logger.logDebug("执行系统命令失败 \(path): \(error)")
        }
        
        return nil
    }
    
    /// 从airport命令获取网络名称
    private func getNetworkNameFromAirport() -> String? {
        return executeSystemCommand(
            path: "/System/Library/PrivateFrameworks/Apple80211.framework/Versions/Current/Resources/airport",
            arguments: ["-I"],
            parser: { output in
                let lines = output.components(separatedBy: .newlines)
                for line in lines {
                    if line.contains("SSID:") {
                        let components = line.components(separatedBy: ":")
                        if components.count >= 2 {
                            let ssid = components[1].trimmingCharacters(in: .whitespacesAndNewlines)
                            if !ssid.isEmpty {
                                let cleanSSID = self.cleanSSIDString(ssid)
                                Logger.logDebug("从airport命令获取到网络: \(cleanSSID)")
                                return cleanSSID
                            }
                        }
                    }
                }
                return nil
            }
        )
    }
    
    /// 获取当前WiFi接口的详细信息（用于调试）
    func getInterfaceDiagnostics() -> [String: Any] {
        guard let interface = currentInterface else {
            return ["error": "No interface available"]
        }
        
        return [
            "interfaceName": interface.interfaceName ?? "unknown",
            "powerOn": interface.powerOn(),
            "ssid": interface.ssid() ?? "none",
            "bssid": interface.bssid() ?? "none",
            "rssi": interface.rssiValue(),
            "availableInterfaces": getAvailableInterfaces(),
            "currentNetwork": getCurrentNetworkName() ?? "未连接"
        ]
    }
    
    /// 异步获取WiFi接口诊断信息
    func getInterfaceDiagnosticsAsync(completion: @escaping ([String: Any]) -> Void) {
        wifiAPIQueue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async {
                    completion(["error": "Service unavailable"])
                }
                return
            }
            
            guard let interface = self.currentInterface else {
                DispatchQueue.main.async {
                    completion(["error": "No interface available"])
                }
                return
            }
            
            let diagnostics = [
                "interfaceName": interface.interfaceName ?? "unknown",
                "powerOn": interface.powerOn(),
                "ssid": interface.ssid() ?? "none",
                "bssid": interface.bssid() ?? "none",
                "rssi": interface.rssiValue(),
                "availableInterfaces": self.getAvailableInterfaces(),
                "currentNetwork": self.cachedNetworkName ?? "未连接",
                "asyncProcessingEnabled": true,
                "backgroundQueueActive": true
            ] as [String: Any]
            
            DispatchQueue.main.async {
                completion(diagnostics)
            }
        }
    }
    
    /// 执行完整的异步健康检查
    func performHealthCheckAsync(completion: @escaping ([String: Any]) -> Void) {
        wifiAPIQueue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async {
                    completion(["status": "failed", "error": "Service unavailable"])
                }
                return
            }
            
            var healthStatus: [String: Any] = [
                "timestamp": Date().description,
                "status": "checking"
            ]
            
            // 检查WiFi接口状态
            if let interface = self.currentInterface {
                healthStatus["interface"] = [
                    "available": true,
                    "name": interface.interfaceName ?? "unknown",
                    "powerOn": interface.powerOn()
                ]
            } else {
                healthStatus["interface"] = ["available": false]
            }
            
            // 检查缓存状态
            healthStatus["cache"] = [
                "valid": self.isCacheValid(),
                "lastUpdate": self.cacheTimestamp?.description ?? "never",
                "hitRate": self.getCacheHitRate()
            ]
            
            // 检查异步处理状态
            healthStatus["asyncProcessing"] = [
                "refreshing": self.isRefreshing,
                "pendingDebounce": self.pendingNetworkChange != nil,
                "monitoring": self.isMonitoring
            ]
            
            // 尝试获取当前网络
            let networkName = self.getNetworkNameDirect()
            healthStatus["networkDetection"] = [
                "successful": networkName != nil,
                "networkName": networkName ?? "none"
            ]
            
            healthStatus["status"] = "completed"
            
            DispatchQueue.main.async {
                completion(healthStatus)
            }
        }
    }
}

// MARK: - Performance Monitoring Extension
extension WiFiMonitorService {
    /// 获取性能统计信息
    func getPerformanceStats() -> [String: Any] {
        return [
            "currentPollingInterval": currentPollingInterval,
            "networkStableCount": networkStableCount,
            "cacheValidDuration": cacheValidDuration,
            "lastCacheTime": cacheTimestamp?.description ?? "无",
            "isCacheValid": isCacheValid(),
            "cachedNetworkName": cachedNetworkName ?? "无",
            "isRefreshing": isRefreshing,
            "isMonitoring": isMonitoring,
            "fastPollingInterval": fastPollingInterval,
            "normalPollingInterval": normalPollingInterval,
            "slowPollingInterval": slowPollingInterval,
            // 异步处理统计
            "debounceInterval": debounceInterval,
            "hasPendingNetworkChange": pendingNetworkChange != nil,
            "pendingChangeDescription": pendingNetworkChange.map { "\($0.from ?? "无") -> \($0.to ?? "无")" } ?? "无",
            "cacheHitRate": getCacheHitRate(),
            "totalCacheHits": Self.cacheHits,
            "totalCacheMisses": Self.cacheMisses
        ]
    }
    
    /// 重置性能计数器
    func resetPerformanceCounters() {
        networkStableCount = 0
        currentPollingInterval = fastPollingInterval
        Self.cacheHits = 0
        Self.cacheMisses = 0
        Logger.logInfo("性能计数器已重置")
    }
    
    /// 设置防抖间隔
    func setDebounceInterval(_ interval: TimeInterval) {
        guard interval > 0 && interval <= 10.0 else {
            Logger.logWarning("防抖间隔必须在0-10秒之间，当前值: \(interval)")
            return
        }
        
        // 如果有待处理的防抖操作，先取消
        if pendingNetworkChange != nil {
            cancelPendingDebounce()
        }
        
        // 这里不能直接修改let常量，需要通过其他方式实现
        Logger.logInfo("防抖间隔设置请求: \(interval)秒（当前固定为\(debounceInterval)秒）")
    }
    
    /// 获取当前防抖状态
    func getDebounceStatus() -> [String: Any] {
        return [
            "debounceInterval": debounceInterval,
            "hasPendingChange": pendingNetworkChange != nil,
            "pendingChange": pendingNetworkChange.map { 
                ["from": $0.from ?? "无", "to": $0.to ?? "无"] 
            } ?? [:],
            "timerActive": debounceTimer != nil
        ]
    }
    
    /// 获取缓存命中率统计（用于性能分析）
    private static var cacheHits = 0
    private static var cacheMisses = 0
    
    func getCacheHitRate() -> Double {
        let total = Self.cacheHits + Self.cacheMisses
        guard total > 0 else { return 0.0 }
        return Double(Self.cacheHits) / Double(total)
    }
    
    /// 记录缓存命中
    private func recordCacheHit() {
        Self.cacheHits += 1
    }
    
    /// 记录缓存未命中
    private func recordCacheMiss() {
        Self.cacheMisses += 1
    }
    
    // MARK: - 高级异步处理
    
    /// 执行高优先级异步任务
    /// - Parameter task: 要执行的任务
    private func executeHighPriorityTask(_ task: @escaping () -> Void) {
        highPriorityQueue.async { [weak self] in
            self?.acquireTaskSlot()
            defer { self?.releaseTaskSlot() }
            
            task()
        }
    }
    
    /// 执行低优先级异步任务
    /// - Parameter task: 要执行的任务
    private func executeLowPriorityTask(_ task: @escaping () -> Void) {
        batchProcessingQueue.async { [weak self] in
            self?.acquireTaskSlot()
            defer { self?.releaseTaskSlot() }
            
            task()
        }
    }
    
    /// 执行并发任务
    /// - Parameter tasks: 要并发执行的任务数组
    private func executeConcurrentTasks(_ tasks: [() -> Void]) {
        let group = DispatchGroup()
        
        for task in tasks {
            concurrentQueue.async(group: group) { [weak self] in
                self?.acquireTaskSlot()
                defer { self?.releaseTaskSlot() }
                
                task()
            }
        }
        
        group.notify(queue: DispatchQueue.main) {
            Logger.logDebug("并发任务批次完成")
        }
    }
    
    /// 获取任务槽位（并发控制）
    private func acquireTaskSlot() {
        semaphore.wait()
        taskCountLock.lock()
        activeTaskCount += 1
        taskCountLock.unlock()
        
        Logger.logDebug("获取任务槽位，当前活跃任务数: \(activeTaskCount)")
    }
    
    /// 释放任务槽位
    private func releaseTaskSlot() {
        taskCountLock.lock()
        activeTaskCount -= 1
        taskCountLock.unlock()
        semaphore.signal()
        
        Logger.logDebug("释放任务槽位，当前活跃任务数: \(activeTaskCount)")
    }
    
    /// 批量处理网络状态查询
    /// - Parameter completions: 完成回调数组
    func batchGetNetworkStatus(completions: [((String?) -> Void)]) {
        guard !completions.isEmpty else { return }
        
        Logger.logInfo("开始批量网络状态查询，任务数: \(completions.count)")
        
        // 如果缓存有效，直接返回缓存结果
        if let cachedName = cachedNetworkName,
           let timestamp = cacheTimestamp,
           Date().timeIntervalSince(timestamp) < cacheValidDuration {
            
            Logger.logDebug("使用缓存批量响应")
            for completion in completions {
                DispatchQueue.main.async {
                    completion(cachedName)
                }
            }
            return
        }
        
        // 执行单次网络查询，然后批量响应
        executeLowPriorityTask { [weak self] in
            guard let self = self else {
                for completion in completions {
                    DispatchQueue.main.async {
                        completion(nil)
                    }
                }
                return
            }
            
            let networkName = self.getNetworkNameDirect()
            
            DispatchQueue.main.async {
                self.updateNetworkCache(networkName)
                
                // 批量响应所有请求
                for completion in completions {
                    completion(networkName)
                }
                
                Logger.logInfo("批量网络状态查询完成")
            }
        }
    }
    
    /// 智能任务调度
    /// - Parameters:
    ///   - task: 要执行的任务
    ///   - priority: 任务优先级
    ///   - delay: 延迟执行时间
    func scheduleTask(_ task: @escaping () -> Void, priority: TaskPriority = .normal, delay: TimeInterval = 0) {
        let executeTask = {
            switch priority {
            case .high:
                self.executeHighPriorityTask(task)
            case .normal:
                self.wifiAPIQueue.async {
                    self.acquireTaskSlot()
                    defer { self.releaseTaskSlot() }
                    task()
                }
            case .low:
                self.executeLowPriorityTask(task)
            }
        }
        
        if delay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                executeTask()
            }
        } else {
            executeTask()
        }
    }
    
    /// 任务优先级枚举
    enum TaskPriority {
        case high
        case normal
        case low
    }
    
    /// 获取异步处理统计信息
    func getAsyncProcessingStats() -> [String: Any] {
        taskCountLock.lock()
        let currentActiveCount = activeTaskCount
        taskCountLock.unlock()
        
        taskQueueLock.lock()
        let highPriorityCount = pendingHighPriorityTasks.count
        let lowPriorityCount = pendingLowPriorityTasks.count
        taskQueueLock.unlock()
        
        return [
            "activeTaskCount": currentActiveCount,
            "maxConcurrentTasks": 3,
            "pendingHighPriorityTasks": highPriorityCount,
            "pendingLowPriorityTasks": lowPriorityCount,
            "isRefreshing": isRefreshing,
            "hasPendingDebounce": pendingNetworkChange != nil,
            "cacheValid": isCacheValid()
        ]
    }
    
    /// 优化的异步网络状态检查
    func optimizedNetworkCheck(completion: @escaping (String?) -> Void) {
        // 检查缓存
        if let cachedName = cachedNetworkName,
           let timestamp = cacheTimestamp,
           Date().timeIntervalSince(timestamp) < cacheValidDuration {
            
            Logger.logDebug("使用缓存响应优化检查")
            completion(cachedName)
            return
        }
        
        // 如果正在刷新，等待刷新完成
        if isRefreshing {
            Logger.logDebug("等待现有刷新完成")
            scheduleTask({
                self.optimizedNetworkCheck(completion: completion)
            }, priority: .normal, delay: 0.1)
            return
        }
        
        // 执行高优先级网络检查
        scheduleTask({
            let networkName = self.getNetworkNameDirect()
            DispatchQueue.main.async {
                self.updateNetworkCache(networkName)
                completion(networkName)
            }
        }, priority: .high)
    }
    
    /// 清理异步处理资源
    private func cleanupAsyncResources() {
        // 等待所有活跃任务完成
        let maxWaitTime = 5.0
        let startTime = Date()
        
        while activeTaskCount > 0 && Date().timeIntervalSince(startTime) < maxWaitTime {
            Thread.sleep(forTimeInterval: 0.1)
        }
        
        // 清理待处理任务
        taskQueueLock.lock()
        pendingHighPriorityTasks.removeAll()
        pendingLowPriorityTasks.removeAll()
        taskQueueLock.unlock()
        
        Logger.logInfo("异步处理资源已清理")
    }
    
    /// 配置异步处理行为
    func configureAsyncProcessing(
        enableDebouncing: Bool = true,
        customDebounceInterval: TimeInterval? = nil
    ) {
        if !enableDebouncing {
            // 禁用防抖时，立即处理任何待处理的变化
            if let pending = pendingNetworkChange {
                cancelPendingDebounce()
                DispatchQueue.main.async { [weak self] in
                    self?.executeNetworkChange(from: pending.from, to: pending.to)
                }
            }
        }
        
        Logger.logInfo("异步处理配置更新 - 防抖: \(enableDebouncing)")
    }
    
    /// 获取异步处理配置
    func getAsyncProcessingConfig() -> [String: Any] {
        return [
            "wifiAPIQueueLabel": "WiFiAPI",
            "debounceQueueLabel": "WiFiDebounce",
            "refreshQueueLabel": "WiFiRefresh",
            "highPriorityQueueLabel": "WiFiHighPriority",
            "batchProcessingQueueLabel": "WiFiBatchProcessing",
            "concurrentQueueLabel": "WiFiConcurrent",
            "debounceInterval": debounceInterval,
            "cacheValidDuration": cacheValidDuration,
            "maxConcurrentTasks": 3,
            "backgroundQueueQoS": "utility",
            "debounceQueueQoS": "userInitiated",
            "refreshQueueQoS": "background",
            "highPriorityQueueQoS": "userInitiated",
            "batchProcessingQueueQoS": "background",
            "concurrentQueueQoS": "utility"
        ]
    }
}
