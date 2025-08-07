#!/usr/bin/env swift

import Foundation
import CoreAudio

// 获取设备名称的改进版本
func getDeviceName(for deviceID: AudioDeviceID) -> String {
    guard deviceID != kAudioObjectUnknown else { return "Unknown" }
    
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioObjectPropertyName,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    
    var name: CFString? = nil
    var size = UInt32(MemoryLayout<CFString>.size)
    
    let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &name)
    if status == noErr, let deviceName = name as String? {
        return deviceName
    }
    
    // 备用方法
    var deviceName = "Device_\(deviceID)"
    return deviceName
}

// 获取所有音频设备
func getAllAudioDevices() -> [AudioDeviceID] {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDevices,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    
    var dataSize: UInt32 = 0
    var status = AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &dataSize)
    guard status == noErr else { return [] }
    
    let deviceCount = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
    let devices = UnsafeMutablePointer<AudioDeviceID>.allocate(capacity: deviceCount)
    defer { devices.deallocate() }
    
    status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &dataSize, devices)
    guard status == noErr else { return [] }
    
    return Array(UnsafeBufferPointer(start: devices, count: deviceCount))
}

// 获取当前默认输出设备
func getCurrentOutputDevice() -> AudioDeviceID {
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
    
    return status == noErr ? deviceID : kAudioObjectUnknown
}

// 检查设备是否支持音量控制
func supportsVolumeControl(_ deviceID: AudioDeviceID) -> Bool {
    guard deviceID != kAudioObjectUnknown else { return false }
    
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyVolumeScalar,
        mScope: kAudioObjectPropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain
    )
    
    var volume: Float32 = 0.0
    var size = UInt32(MemoryLayout<Float32>.size)
    
    let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &volume)
    return status == noErr
}

// 查找内置扬声器 - 使用更直接的方法
func findBuiltInSpeakerDevice() -> AudioDeviceID {
    let devices = getAllAudioDevices()
    let currentOutput = getCurrentOutputDevice()
    
    print("=== 所有设备 ===")
    for device in devices {
        let name = getDeviceName(for: device)
        let hasVolume = supportsVolumeControl(device)
        let isCurrent = device == currentOutput
        
        print("设备ID: \(device) - \(name) - 支持音量: \(hasVolume) - 当前: \(isCurrent)")
        
        // 检查设备名称是否包含内置扬声器关键词
        let lowerName = name.lowercased()
        if lowerName.contains("built-in") || 
           lowerName.contains("internal") || 
           lowerName.contains("speakers") {
            if hasVolume {
                return device
            }
        }
    }
    
    // 如果没有找到明确的内置扬声器，尝试使用系统默认的音频设备查找方法
    var deviceID: AudioDeviceID = kAudioObjectUnknown
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    
    // 尝试找到内置音频设备
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultSystemOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    
    let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
    if status == noErr && deviceID != kAudioObjectUnknown {
        let name = getDeviceName(for: deviceID)
        print("使用系统输出设备: \(name) (ID: \(deviceID))")
        return deviceID
    }
    
    // 最后尝试使用当前输出设备
    print("使用当前输出设备: \(getDeviceName(for: currentOutput)) (ID: \(currentOutput))")
    return currentOutput
}

// 主程序
let devices = getAllAudioDevices()
let currentOutput = getCurrentOutputDevice()

print("\n=== 设备列表 ===")
for device in devices {
    let name = getDeviceName(for: device)
    let hasVolume = supportsVolumeControl(device)
    let isCurrent = device == currentOutput
    
    print("ID: \(device), 名称: \(name), 支持音量: \(hasVolume), 当前: \(isCurrent)")
}

let builtInSpeaker = findBuiltInSpeakerDevice()
print("\n=== 结果 ===")
print("当前默认输出: \(getDeviceName(for: currentOutput)) (ID: \(currentOutput))")
print("识别的内置扬声器: \(getDeviceName(for: builtInSpeaker)) (ID: \(builtInSpeaker))")

// 检查音量
var volume: Float32 = 0.0
var size = UInt32(MemoryLayout<Float32>.size)
var address = AudioObjectPropertyAddress(
    mSelector: kAudioDevicePropertyVolumeScalar,
    mScope: kAudioObjectPropertyScopeOutput,
    mElement: kAudioObjectPropertyElementMain
)

let status = AudioObjectGetPropertyData(builtInSpeaker, &address, 0, nil, &size, &volume)
if status == noErr {
    print("内置扬声器当前音量: \(volume * 100)%")
}

let currentStatus = AudioObjectGetPropertyData(currentOutput, &address, 0, nil, &size, &volume)
if currentStatus == noErr {
    print("当前输出设备音量: \(volume * 100)%")
}

if builtInSpeaker != currentOutput {
    print("\n⚠️ 注意: 内置扬声器与当前默认输出设备不同")
    print("这可能是音量设置到耳机而不是内置扬声器的原因")
} else {
    print("\n✅ 内置扬声器与当前默认输出设备相同")
}