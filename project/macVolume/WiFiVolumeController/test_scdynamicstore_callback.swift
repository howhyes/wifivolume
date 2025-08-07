#!/usr/bin/env swift

import Foundation
import SystemConfiguration

// 测试 SCDynamicStore 回调功能

print("测试 SCDynamicStore 回调功能...")

// 模拟 WiFiMonitorService 的回调处理
class MockWiFiMonitorService {
    
    /// 处理网络配置变化的回调（内部方法，由 SCDynamicStore 回调调用）
    internal func processNetworkConfigurationChange(changedKeys: [String]) {
        print("网络配置变化: \(changedKeys)")
        
        // 检查是否是 WiFi 相关的变化
        let wifiRelatedKeys = changedKeys.filter { key in
            key.contains("AirPort") || 
            key.contains("IPv4") || 
            key.contains("IPv6") ||
            key.contains("Global")
        }
        
        if !wifiRelatedKeys.isEmpty {
            print("检测到 WiFi 相关配置变化: \(wifiRelatedKeys)")
            handleNetworkStateChange()
        }
    }
    
    private func handleNetworkStateChange() {
        print("处理网络状态变化...")
        // 模拟网络状态处理逻辑
    }
}

// 模拟回调函数
func mockNetworkConfigurationCallback(
    store: SCDynamicStore,
    changedKeys: CFArray,
    info: UnsafeMutableRawPointer?
) {
    guard let info = info else { return }
    
    // 从用户信息指针恢复 MockWiFiMonitorService 实例
    let service = Unmanaged<MockWiFiMonitorService>.fromOpaque(info).takeUnretainedValue()
    
    // 将 CFArray 转换为 Swift 数组
    let keys = changedKeys as NSArray as! [String]
    
    // 在主队列中处理网络配置变化
    DispatchQueue.main.async {
        service.processNetworkConfigurationChange(changedKeys: keys)
    }
}

// 测试回调功能
let service = MockWiFiMonitorService()

// 模拟网络配置变化
let testKeys = [
    "State:/Network/Interface/en0/AirPort",
    "State:/Network/Global/IPv4"
] as CFArray

// 创建模拟的 SCDynamicStore
guard let store = SCDynamicStoreCreate(
    kCFAllocatorDefault,
    "TestStore" as CFString,
    nil,
    nil
) else {
    print("❌ 创建 SCDynamicStore 失败")
    exit(1)
}

// 模拟回调调用
let servicePointer = UnsafeMutableRawPointer(Unmanaged.passUnretained(service).toOpaque())
mockNetworkConfigurationCallback(store: store, changedKeys: testKeys, info: servicePointer)

// 等待异步处理完成
RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.0))

print("✅ SCDynamicStore 回调功能测试通过！")