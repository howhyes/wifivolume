#!/usr/bin/env swift

import Foundation
import CoreAudio

// 直接获取设备名称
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
    
    return "Device_\(deviceID)"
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

// 查找MacBook Pro扬声器
func findMacBookProSpeaker() -> AudioDeviceID {
    let devices = getAllAudioDevices()
    
    for device in devices {
        let name = getDeviceName(for: device)
        if name == "MacBook Pro扬声器" {
            return device
        }
    }
    
    return kAudioObjectUnknown
}

// 获取当前音量
func getVolume(for deviceID: AudioDeviceID) -> Float? {
    guard deviceID != kAudioObjectUnknown else { return nil }
    
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyVolumeScalar,
        mScope: kAudioObjectPropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain
    )
    
    var volume: Float32 = 0.0
    var size = UInt32(MemoryLayout<Float32>.size)
    
    let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &volume)
    if status == noErr {
        return volume
    }
    
    return nil
}

// 设置音量
func setVolume(_ volume: Float, for deviceID: AudioDeviceID) -> Bool {
    guard deviceID != kAudioObjectUnknown else { return false }
    
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyVolumeScalar,
        mScope: kAudioObjectPropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain
    )
    
    var volumeValue: Float32 = volume
    let size = UInt32(MemoryLayout<Float32>.size)
    
    let status = AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &volumeValue)
    return status == noErr
}

// 主测试程序
print("=== 音量控制测试 ===")

let macBookSpeaker = findMacBookProSpeaker()
print("MacBook Pro扬声器 ID: \(macBookSpeaker)")

if let currentVolume = getVolume(for: macBookSpeaker) {
    print("MacBook Pro扬声器 当前音量: \(currentVolume * 100)%")
} else {
    print("无法获取MacBook Pro扬声器音量")
}

// 测试设置音量到50%
let testVolume: Float = 0.5
print("尝试设置MacBook Pro扬声器音量到50%...")
let success = setVolume(testVolume, for: macBookSpeaker)

if success {
    print("✅ 成功设置MacBook Pro扬声器音量到50%")
    if let newVolume = getVolume(for: macBookSpeaker) {
        print("验证: 新音量 = \(newVolume * 100)%")
    }
} else {
    print("❌ 无法设置MacBook Pro扬声器音量")
}

// 检查当前默认输出设备
var currentOutput: AudioDeviceID = kAudioObjectUnknown
var size = UInt32(MemoryLayout<AudioDeviceID>.size)
var address = AudioObjectPropertyAddress(
    mSelector: kAudioHardwarePropertyDefaultOutputDevice,
    mScope: kAudioObjectPropertyScopeGlobal,
    mElement: kAudioObjectPropertyElementMain
)

let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &currentOutput)
if status == noErr {
    print("当前默认输出设备: \(getDeviceName(for: currentOutput)) (ID: \(currentOutput))")
    if let currentVol = getVolume(for: currentOutput) {
        print("当前默认输出设备音量: \(currentVol * 100)%")
    }
}

print("\n=== 关键发现 ===")
if macBookSpeaker != currentOutput {
    print("⚠️ 警告: MacBook Pro扬声器与当前默认输出不同")
    print("这意味着系统音量控制可能作用于当前默认设备而非MacBook扬声器")
} else {
    print("✅ MacBook Pro扬声器就是当前默认输出")
}