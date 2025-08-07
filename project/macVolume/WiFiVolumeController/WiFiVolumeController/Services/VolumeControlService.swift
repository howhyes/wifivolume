import Foundation
import CoreAudio
import AudioToolbox

// MARK: - 音量控制服务
class VolumeControlService: VolumeControlServiceProtocol {
    
    // MARK: - Properties
    private var outputDeviceID: AudioDeviceID = kAudioObjectUnknown
    private var builtInSpeakerDeviceID: AudioDeviceID = kAudioObjectUnknown
    
    // 性能优化：缓存当前音量值
    private var cachedVolume: Float?
    private var volumeCacheTimestamp: Date?
    private let volumeCacheValidDuration: TimeInterval = 0.5 // 音量缓存0.5秒有效
    
    // MARK: - Initialization
    init() {
        setupAudioDevice()
        setupDeviceChangeListener()
        setupVolumeChangeListener()
    }
    
    deinit {
        // 清理监听器
        cleanupListeners()
    }
    
    private func cleanupListeners() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let deviceCallback: AudioObjectPropertyListenerProc = { (objectID, numberAddresses, addresses, clientData) in
            guard let clientData = clientData else { return noErr }
            
            let service = Unmanaged<VolumeControlService>.fromOpaque(clientData).takeUnretainedValue()
            service.handleDeviceChange()
            
            return noErr
        }
        
        let volumeCallback: AudioObjectPropertyListenerProc = { (objectID, numberAddresses, addresses, clientData) in
            guard let clientData = clientData else { return noErr }
            
            let service = Unmanaged<VolumeControlService>.fromOpaque(clientData).takeUnretainedValue()
            service.handleVolumeChange()
            
            return noErr
        }
        
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        
        // 清理设备变化监听器
        AudioObjectRemovePropertyListener(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            deviceCallback,
            selfPointer
        )
        
        // 清理音量变化监听器
        if builtInSpeakerDeviceID != kAudioObjectUnknown {
            var volumeAddress = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioObjectPropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            
            AudioObjectRemovePropertyListener(
                builtInSpeakerDeviceID,
                &volumeAddress,
                volumeCallback,
                selfPointer
            )
        }
    }
    
    // MARK: - VolumeControlServiceProtocol
    
    func getCurrentVolume() -> Float? {
        // 性能优化：使用缓存减少音频系统调用
        if let cached = cachedVolume,
           let timestamp = volumeCacheTimestamp,
           Date().timeIntervalSince(timestamp) < volumeCacheValidDuration {
            return cached
        }
        
        guard builtInSpeakerDeviceID != kAudioObjectUnknown else {
            return nil
        }
        
        // 简化的音量获取：直接尝试获取内置扬声器音量值
        var volume: Float32 = 0.0
        var size = UInt32(MemoryLayout<Float32>.size)
        
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let status = AudioObjectGetPropertyData(
            builtInSpeakerDeviceID,
            &address,
            0,
            nil,
            &size,
            &volume
        )
        
        if status == noErr {
            let clampedVolume = max(0.0, min(1.0, volume))
            cachedVolume = clampedVolume
            volumeCacheTimestamp = Date()
            return clampedVolume
        }
        
        return nil
    }
    
    /// 备用音量获取方法
    private func getCurrentVolumeFallback() -> Float? {
        Logger.logDebug("尝试备用音量获取方法")
        
        var volume: Float32 = 0.0
        var size = UInt32(MemoryLayout<Float32>.size)
        
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let status = AudioObjectGetPropertyData(
            builtInSpeakerDeviceID,
            &address,
            0,
            nil,
            &size,
            &volume
        )
        
        if status == noErr {
            let clampedVolume = max(0.0, min(1.0, volume))
            Logger.logDebug("备用方法获取内置扬声器音量成功: \(clampedVolume)")
            return clampedVolume
        } else {
            Logger.logError(WiFiVolumeError.volumeControlFailed)
            return nil
        }
    }
    
    /// 清除音量缓存
    private func invalidateVolumeCache() {
        cachedVolume = nil
        volumeCacheTimestamp = nil
    }
    
    func setVolume(_ volume: Float) -> Result<Void, WiFiVolumeError> {
        Logger.logInfo("设置系统音量: \(volume)")
        
        // 验证音量范围
        let clampedVolume = max(0.0, min(1.0, volume))
        if clampedVolume != volume {
            Logger.logWarning("音量值已调整到有效范围: \(clampedVolume)")
        }
        
        // 性能优化：避免设置相同的音量值
        if let currentVolume = getCurrentVolume(),
           abs(currentVolume - clampedVolume) < 0.01 {
            Logger.logDebug("音量值未变化，跳过设置")
            return .success(())
        }
        
        guard builtInSpeakerDeviceID != kAudioObjectUnknown else {
            Logger.logError(WiFiVolumeError.volumeControlFailed)
            return .failure(.volumeControlFailed)
        }
        
        var volumeValue: Float32 = clampedVolume
        let size = UInt32(MemoryLayout<Float32>.size)
        
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let status = AudioObjectSetPropertyData(
            builtInSpeakerDeviceID,
            &address,
            0,
            nil,
            size,
            &volumeValue
        )
        
        if status == noErr {
            // 更新缓存
            cachedVolume = clampedVolume
            volumeCacheTimestamp = Date()
            
            Logger.logInfo("音量设置成功: \(clampedVolume)")
            return .success(())
        } else {
            Logger.logError(WiFiVolumeError.volumeControlFailed)
            invalidateVolumeCache()
            return .failure(.volumeControlFailed)
        }
    }
    
    // MARK: - Private Methods
    
    private func setupAudioDevice() {
        Logger.logInfo("初始化音频设备")
        
        // 1. 设置当前默认输出设备
        setupCurrentOutputDevice()
        
        // 2. 专门设置内置扬声器设备
        setupBuiltInSpeakerDevice()
    }
    
    private func setupCurrentOutputDevice() {
        var deviceID: AudioDeviceID = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        
        if status == noErr && deviceID != kAudioObjectUnknown {
            outputDeviceID = deviceID
            Logger.logInfo("当前输出设备ID: \(deviceID)")
        }
    }
    
    private func setupBuiltInSpeakerDevice() {
        let builtInID = findBuiltInSpeakerDevice()
        if builtInID != kAudioObjectUnknown {
            builtInSpeakerDeviceID = builtInID
            Logger.logInfo("内置扬声器设备ID: \(builtInID)")
        } else {
            Logger.logWarning("未找到内置扬声器设备，使用当前输出设备")
            builtInSpeakerDeviceID = outputDeviceID
        }
    }
    
    /// 检查当前音频设备是否支持音量控制
    private func isVolumeControlSupported() -> Bool {
        return isVolumeControlSupported(for: builtInSpeakerDeviceID)
    }
    
    /// 查找内置扬声器设备
    private func findBuiltInSpeakerDevice() -> AudioDeviceID {
        var deviceID: AudioDeviceID = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        
        // 获取所有音频设备
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var dataSize: UInt32 = 0
        var status = AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &dataSize)
        guard status == noErr else { return kAudioObjectUnknown }
        
        let deviceCount = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        let devices = UnsafeMutablePointer<AudioDeviceID>.allocate(capacity: deviceCount)
        defer { devices.deallocate() }
        
        status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &dataSize, devices)
        guard status == noErr else { return kAudioObjectUnknown }
        
        // 查找内置扬声器
        for i in 0..<deviceCount {
            let device = devices[i]
            
            // 获取设备名称
            var nameAddress = AudioObjectPropertyAddress(
                mSelector: kAudioObjectPropertyName,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            
            var nameSize: UInt32 = 256
            var nameBuffer = [CChar](repeating: 0, count: Int(nameSize))
            
            let nameStatus = AudioObjectGetPropertyData(device, &nameAddress, 0, nil, &nameSize, &nameBuffer)
            if nameStatus != noErr { continue }
            
            let deviceName = String(cString: nameBuffer)
            
            // 检查是否是内置扬声器 (MacBook Pro扬声器 或包含 "Built-in", "Internal", "MacBook", "Speaker" 等关键词)
            let lowercasedName = deviceName.lowercased()
            if deviceName == "MacBook Pro扬声器" ||
               lowercasedName.contains("macbook pro扬声器") ||
               lowercasedName.contains("built-in") || 
               lowercasedName.contains("internal") || 
               lowercasedName.contains("macbook") ||
               lowercasedName.contains("macintosh") ||
               lowercasedName.contains("speaker") {
                
                // 验证设备是否支持音量控制
                if isVolumeControlSupported(for: device) {
                    Logger.logDebug("找到内置扬声器: \(deviceName) (ID: \(device))")
                    return device
                }
            }
        }
        
        return kAudioObjectUnknown
    }
    
    /// 检查指定设备是否支持音量控制
    private func isVolumeControlSupported(for deviceID: AudioDeviceID) -> Bool {
        let selectors = [
            kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            kAudioDevicePropertyVolumeScalar,
            kAudioDevicePropertyVolumeDecibels
        ]
        
        for selector in selectors {
            var address = AudioObjectPropertyAddress(
                mSelector: selector,
                mScope: kAudioObjectPropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            
            if AudioObjectHasProperty(deviceID, &address) {
                return true
            }
        }
        
        return false
    }
    
    /// 获取音频设备名称（用于调试）
    private func getDeviceName(for deviceID: AudioDeviceID) -> String? {
        guard deviceID != kAudioObjectUnknown else { return nil }
        
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var nameSize: UInt32 = 256
        var nameBuffer = [CChar](repeating: 0, count: Int(nameSize))
        
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &nameSize, &nameBuffer)
        if status == noErr {
            return String(cString: nameBuffer)
        }
        
        return nil
    }
    
    /// 监听音频设备变化
    private func setupDeviceChangeListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let callback: AudioObjectPropertyListenerProc = { (objectID, numberAddresses, addresses, clientData) in
            guard let clientData = clientData else { return noErr }
            
            let service = Unmanaged<VolumeControlService>.fromOpaque(clientData).takeUnretainedValue()
            service.handleDeviceChange()
            
            return noErr
        }
        
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        
        AudioObjectAddPropertyListener(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            callback,
            selfPointer
        )
    }
    
    /// 监听系统音量变化
    private func setupVolumeChangeListener() {
        guard builtInSpeakerDeviceID != kAudioObjectUnknown else { return }
        
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let callback: AudioObjectPropertyListenerProc = { (objectID, numberAddresses, addresses, clientData) in
            guard let clientData = clientData else { return noErr }
            
            let service = Unmanaged<VolumeControlService>.fromOpaque(clientData).takeUnretainedValue()
            service.handleVolumeChange()
            
            return noErr
        }
        
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        
        AudioObjectAddPropertyListener(
            builtInSpeakerDeviceID,
            &address,
            callback,
            selfPointer
        )
    }
    
    /// 处理音频设备变化
    private func handleDeviceChange() {
        Logger.logInfo("检测到音频设备变化，重新初始化")
        
        // 清理监听器
        cleanupListeners()
        
        // 重新初始化音频设备（包括内置扬声器）
        setupAudioDevice()
        
        // 重新设置音量变化监听
        setupVolumeChangeListener()
    }
    
    /// 处理音量变化
    private func handleVolumeChange() {
        Logger.logDebug("检测到系统音量变化")
        
        // 清除缓存以获取最新音量值
        invalidateVolumeCache()
        
        // 通知UI更新
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .volumeDidChange, object: nil)
        }
    }
    
    // MARK: - Public Helper Methods
    
    /// 获取当前音频设备信息
    func getDeviceInfo() -> (name: String?, supportsVolumeControl: Bool, deviceID: AudioDeviceID) {
        return (getDeviceName(for: builtInSpeakerDeviceID), isVolumeControlSupported(), builtInSpeakerDeviceID)
    }
    
    /// 获取详细的设备诊断信息
    func getDeviceDiagnostics() -> [String: Any] {
        let deviceName = getDeviceName(for: builtInSpeakerDeviceID) ?? "未知"
        let supportsVolume = isVolumeControlSupported()
        let currentVolume = getCurrentVolume() ?? -1.0
        
        return [
            "deviceName": deviceName,
            "supportsVolumeControl": supportsVolume,
            "currentVolume": currentVolume,
            "deviceID": builtInSpeakerDeviceID,
            "isValidDevice": builtInSpeakerDeviceID != kAudioObjectUnknown
        ]
    }
    
    /// 重新初始化音频设备
    func reinitializeDevice() {
        Logger.logInfo("手动重新初始化音频设备")
        setupAudioDevice()
    }
}