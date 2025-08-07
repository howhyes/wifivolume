#!/usr/bin/env swift

import Foundation
import CoreAudio

func findBuiltInSpeakerDevice() -> AudioDeviceID {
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
    
    print("找到 \(deviceCount) 个音频设备:")
    
    // 查找内置扬声器
    for i in 0..<deviceCount {
        let device = devices[i]
        
        // 获取设备名称
        var nameAddress = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var nameSize: UInt32 = 0
        var nameStatus = AudioObjectGetPropertyDataSize(device, &nameAddress, 0, nil, &nameSize)
        if nameStatus != noErr { continue }
        
        let name = UnsafeMutablePointer<CChar>.allocate(capacity: Int(nameSize))
        defer { name.deallocate() }
        
        nameStatus = AudioObjectGetPropertyData(device, &nameAddress, 0, nil, &nameSize, name)
        if nameStatus != noErr { continue }
        
        let deviceName = String(cString: name)
        
        print("设备 \(i): \(deviceName) (ID: \(device))")
        
        // 检查是否是内置扬声器
        let lowercasedName = deviceName.lowercased()
        if lowercasedName.contains("built-in") || 
           lowercasedName.contains("internal") || 
           lowercasedName.contains("macbook") ||
           lowercasedName.contains("macintosh") ||
           lowercasedName.contains("speaker") {
            
            print("  -> 这是内置扬声器")
            return device
        }
    }
    
    return kAudioObjectUnknown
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
    
    if status == noErr {
        return deviceID
    }
    
    return kAudioObjectUnknown
}

// 获取设备名称
func getDeviceName(for deviceID: AudioDeviceID) -> String? {
    guard deviceID != kAudioObjectUnknown else { return nil }
    
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioObjectPropertyName,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    
    var size: UInt32 = 0
    var status = AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &size)
    guard status == noErr else { return nil }
    
    let name = UnsafeMutablePointer<CChar>.allocate(capacity: Int(size))
    defer { name.deallocate() }
    
    status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, name)
    guard status == noErr else { return nil }
    
    return String(cString: name)
}

// 主程序
let builtInSpeakerID = findBuiltInSpeakerDevice()
let currentOutputID = getCurrentOutputDevice()

print("\n=== 设备信息 ===")
print("内置扬声器设备ID: \(builtInSpeakerID)")
if let name = getDeviceName(for: builtInSpeakerID) {
    print("内置扬声器名称: \(name)")
}

print("当前默认输出设备ID: \(currentOutputID)")
if let name = getDeviceName(for: currentOutputID) {
    print("当前默认输出设备名称: \(name)")
}

if builtInSpeakerID == currentOutputID {
    print("内置扬声器 == 当前默认输出设备")
} else {
    print("内置扬声器 != 当前默认输出设备")
}