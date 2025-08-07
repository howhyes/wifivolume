#!/usr/bin/env swift

import Foundation
import CoreAudio

// 更安全的字符串获取方法
func getDeviceName(for deviceID: AudioDeviceID) -> String {
    guard deviceID != kAudioObjectUnknown else { return "Unknown" }
    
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
    
    return "Device \(deviceID)"
}

func getDeviceManufacturer(for deviceID: AudioDeviceID) -> String {
    guard deviceID != kAudioObjectUnknown else { return "Unknown" }
    
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioObjectPropertyManufacturer,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    
    var manufacturerSize: UInt32 = 256
    var manufacturerBuffer = [CChar](repeating: 0, count: Int(manufacturerSize))
    
    let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &manufacturerSize, &manufacturerBuffer)
    if status == noErr {
        return String(cString: manufacturerBuffer)
    }
    
    return "Unknown"
}

// 检查设备是否是内置扬声器
func isBuiltInSpeaker(_ deviceID: AudioDeviceID) -> Bool {
    let name = getDeviceName(for: deviceID).lowercased()
    let manufacturer = getDeviceManufacturer(for: deviceID).lowercased()
    
    print("设备: \(getDeviceName(for: deviceID)) (厂商: \(getDeviceManufacturer(for: deviceID)))")
    
    // 检查名称和厂商
    let isBuiltIn = name.contains("built-in") || 
                    name.contains("internal") || 
                    name.contains("macbook") ||
                    name.contains("macintosh") ||
                    name.contains("speaker") ||
                    manufacturer.contains("apple")
    
    return isBuiltIn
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
    
    let selectors: [AudioObjectPropertySelector] = [
        kAudioDevicePropertyVolumeScalar
    ]
    
    for selector in selectors {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var size: UInt32 = 0
        let status = AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &size)
        if status == noErr && size > 0 {
            return true
        }
    }
    
    return false
}

// 主程序
let allDevices = getAllAudioDevices()
let currentOutput = getCurrentOutputDevice()

print("=== 所有音频设备 ===")
for device in allDevices {
    let name = getDeviceName(for: device)
    let manufacturer = getDeviceManufacturer(for: device)
    let isBuiltIn = isBuiltInSpeaker(device)
    let supportsVolume = supportsVolumeControl(device)
    let isCurrent = device == currentOutput
    
    print("设备ID: \(device)")
    print("  名称: \(name)")
    print("  厂商: \(manufacturer)")
    print("  内置扬声器: \(isBuiltIn)")
    print("  支持音量控制: \(supportsVolume)")
    print("  当前默认输出: \(isCurrent)")
    print()
}

// 找到内置扬声器
let builtInSpeaker = allDevices.first { device in
    isBuiltInSpeaker(device) && supportsVolumeControl(device)
}

print("=== 结果 ===")
print("当前默认输出设备: \(getDeviceName(for: currentOutput)) (ID: \(currentOutput))")
if let speaker = builtInSpeaker {
    print("找到的内置扬声器: \(getDeviceName(for: speaker)) (ID: \(speaker))")
    if speaker == currentOutput {
        print("内置扬声器就是当前默认输出")
    } else {
        print("内置扬声器不是当前默认输出")
    }
} else {
    print("未找到内置扬声器")
}

// 检查当前音量
if builtInSpeaker != nil {
    var volume: Float32 = 0.0
    var size = UInt32(MemoryLayout<Float32>.size)
    
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyVolumeScalar,
        mScope: kAudioObjectPropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain
    )
    
    let status = AudioObjectGetPropertyData(builtInSpeaker!, &address, 0, nil, &size, &volume)
    if status == noErr {
        print("内置扬声器当前音量: \(volume * 100)%")
    }
}

var volume: Float32 = 0.0
var size = UInt32(MemoryLayout<Float32>.size)
var address = AudioObjectPropertyAddress(
    mSelector: kAudioDevicePropertyVolumeScalar,
    mScope: kAudioObjectPropertyScopeOutput,
    mElement: kAudioObjectPropertyElementMain
)

let status = AudioObjectGetPropertyData(currentOutput, &address, 0, nil, &size, &volume)
if status == noErr {
    print("当前默认输出设备音量: \(volume * 100)%")
}