import Foundation
import class WiFiVolumeController.Logger

// MARK: - 配置管理器
class ConfigurationManager: ConfigurationManagerProtocol {
    
    // MARK: - Properties
    private let userDefaults = UserDefaults.standard
    private let configurationsKey = "WiFiVolumeConfigurations"
    private let appSettingsKey = "AppSettings"
    
    // 性能优化：内存缓存
    private var cachedConfigurations: [WiFiVolumeConfig]?
    private var cachedAppSettings: AppSettings?
    private var configurationsCacheTimestamp: Date?
    private var appSettingsCacheTimestamp: Date?
    private let cacheValidDuration: TimeInterval = 5.0 // 缓存5秒有效
    
    // MARK: - ConfigurationManagerProtocol
    
    func saveConfiguration(_ config: WiFiVolumeConfig) -> Result<Void, WiFiVolumeError> {
        Logger.logInfo("保存WiFi配置: \(config.networkName)")
        
        // 验证配置
        switch validateConfiguration(config) {
        case .success:
            break
        case .failure(let error):
            return .failure(error)
        }
        
        var configurations = getAllConfigurations()
        
        // 检查是否已存在相同网络的配置，如果存在则更新
        if let existingIndex = configurations.firstIndex(where: { $0.networkName == config.networkName }) {
            configurations[existingIndex] = config
            Logger.logInfo("更新现有配置: \(config.networkName)")
        } else {
            configurations.append(config)
            Logger.logInfo("添加新配置: \(config.networkName)")
        }
        
        // 保存到UserDefaults
        do {
            let data = try JSONEncoder().encode(configurations)
            userDefaults.set(data, forKey: configurationsKey)
            userDefaults.synchronize()
            
            // 更新缓存
            updateConfigurationsCache(configurations)
            
            Logger.logInfo("配置保存成功")
            return .success(())
        } catch {
            Logger.logError(error)
            invalidateConfigurationsCache()
            return .failure(.configurationCorrupted)
        }
    }
    
    func getConfiguration(for networkName: String) -> WiFiVolumeConfig? {
        Logger.logDebug("获取WiFi配置: \(networkName)")
        
        let configurations = getAllConfigurations()
        let config = configurations.first { $0.networkName == networkName }
        
        if config != nil {
            Logger.logDebug("找到配置: \(networkName)")
        } else {
            Logger.logDebug("未找到配置: \(networkName)")
        }
        
        return config
    }
    
    func getAllConfigurations() -> [WiFiVolumeConfig] {
        // 性能优化：使用内存缓存
        if let cached = cachedConfigurations,
           let timestamp = configurationsCacheTimestamp,
           Date().timeIntervalSince(timestamp) < cacheValidDuration {
            Logger.logDebug("使用缓存的配置数据 (\(cached.count) 个)")
            return cached
        }
        
        Logger.logDebug("从存储加载WiFi配置")
        
        guard let data = userDefaults.data(forKey: configurationsKey) else {
            Logger.logDebug("未找到配置数据，返回空数组")
            let emptyConfigs: [WiFiVolumeConfig] = []
            updateConfigurationsCache(emptyConfigs)
            return emptyConfigs
        }
        
        do {
            let configurations = try JSONDecoder().decode([WiFiVolumeConfig].self, from: data)
            Logger.logDebug("成功加载 \(configurations.count) 个配置")
            updateConfigurationsCache(configurations)
            return configurations
        } catch {
            Logger.logError(error)
            Logger.logWarning("配置数据解析失败，返回空数组")
            let emptyConfigs: [WiFiVolumeConfig] = []
            updateConfigurationsCache(emptyConfigs)
            return emptyConfigs
        }
    }
    
    /// 更新配置缓存
    private func updateConfigurationsCache(_ configurations: [WiFiVolumeConfig]) {
        cachedConfigurations = configurations
        configurationsCacheTimestamp = Date()
    }
    
    /// 清除配置缓存
    private func invalidateConfigurationsCache() {
        cachedConfigurations = nil
        configurationsCacheTimestamp = nil
    }
    
    func deleteConfiguration(for networkName: String) -> Result<Void, WiFiVolumeError> {
        Logger.logInfo("删除WiFi配置: \(networkName)")
        
        var configurations = getAllConfigurations()
        
        guard let index = configurations.firstIndex(where: { $0.networkName == networkName }) else {
            Logger.logWarning("未找到要删除的配置: \(networkName)")
            return .failure(.networkNotFound)
        }
        
        configurations.remove(at: index)
        
        // 保存更新后的配置列表
        do {
            let data = try JSONEncoder().encode(configurations)
            userDefaults.set(data, forKey: configurationsKey)
            userDefaults.synchronize()
            Logger.logInfo("配置删除成功: \(networkName)")
            return .success(())
        } catch {
            Logger.logError(error)
            return .failure(.configurationCorrupted)
        }
    }
    
    func getAppSettings() -> AppSettings {
        Logger.logDebug("获取应用设置")
        
        guard let data = userDefaults.data(forKey: appSettingsKey) else {
            Logger.logDebug("未找到应用设置，返回默认设置")
            return AppSettings.default
        }
        
        do {
            let settings = try JSONDecoder().decode(AppSettings.self, from: data)
            Logger.logDebug("成功加载应用设置")
            return settings
        } catch {
            Logger.logError(error)
            Logger.logWarning("应用设置解析失败，返回默认设置")
            return AppSettings.default
        }
    }
    
    func saveAppSettings(_ settings: AppSettings) -> Result<Void, WiFiVolumeError> {
        Logger.logInfo("保存应用设置")
        
        do {
            let data = try JSONEncoder().encode(settings)
            userDefaults.set(data, forKey: appSettingsKey)
            userDefaults.synchronize()
            Logger.logInfo("应用设置保存成功")
            return .success(())
        } catch {
            Logger.logError(error)
            return .failure(.configurationCorrupted)
        }
    }
    
    // MARK: - Additional Helper Methods
    
    /// 检查是否存在指定网络的配置
    func hasConfiguration(for networkName: String) -> Bool {
        return getConfiguration(for: networkName) != nil
    }
    
    /// 获取配置数量
    func getConfigurationCount() -> Int {
        return getAllConfigurations().count
    }
    
    /// 清空所有配置
    func clearAllConfigurations() -> Result<Void, WiFiVolumeError> {
        Logger.logInfo("清空所有WiFi配置")
        
        userDefaults.removeObject(forKey: configurationsKey)
        userDefaults.synchronize()
        
        Logger.logInfo("所有配置已清空")
        return .success(())
    }
    
    /// 重置应用设置为默认值
    func resetAppSettings() -> Result<Void, WiFiVolumeError> {
        Logger.logInfo("重置应用设置为默认值")
        
        return saveAppSettings(AppSettings.default)
    }
    
    /// 验证配置数据的完整性
    func validateConfiguration(_ config: WiFiVolumeConfig) -> Result<Void, WiFiVolumeError> {
        // 检查网络名称
        guard !config.networkName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            Logger.logWarning("配置验证失败：网络名称为空")
            return .failure(.networkNotFound)
        }
        
        // 检查音量值范围
        guard config.volumeLevel >= 0.0 && config.volumeLevel <= 1.0 else {
            Logger.logWarning("配置验证失败：音量值超出范围 \(config.volumeLevel)")
            return .failure(.invalidVolumeLevel)
        }
        
        Logger.logDebug("配置验证通过: \(config.networkName)")
        return .success(())
    }
}