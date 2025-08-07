#!/usr/bin/env swift

import Foundation
import SystemConfiguration

// 简单测试 SCDynamicStore 是否可以访问网络配置

func testNetworkKeys() {
    print("测试 SCDynamicStore 网络配置访问...")
    
    // 创建 SCDynamicStore
    guard let store = SCDynamicStoreCreate(
        kCFAllocatorDefault,
        "NetworkTest" as CFString,
        nil,
        nil
    ) else {
        print("❌ 创建 SCDynamicStore 失败")
        return
    }
    
    print("✅ SCDynamicStore 创建成功")
    
    // 测试获取网络配置键
    let testKeys = [
        "State:/Network/Global/IPv4",
        "State:/Network/Interface/en0/AirPort",
        "State:/Network/Interface/en1/AirPort"
    ]
    
    for key in testKeys {
        if let value = SCDynamicStoreCopyValue(store, key as CFString) {
            print("✅ \(key): 有数据")
            if let dict = value as? [String: Any] {
                for (k, v) in dict {
                    if k == "SSID_STR" {
                        print("   当前 WiFi: \(v)")
                    }
                }
            }
        } else {
            print("⚠️  \(key): 无数据")
        }
    }
    
    // 测试获取所有可用的键
    if let allKeys = SCDynamicStoreCopyKeyList(store, "State:/Network/.*" as CFString) as? [String] {
        print("\n可用的网络配置键:")
        let filteredKeys = allKeys.filter { $0.contains("AirPort") || $0.contains("Global") }
        for key in filteredKeys.prefix(10) {
            print("  - \(key)")
        }
        if filteredKeys.count > 10 {
            print("  ... 还有 \(filteredKeys.count - 10) 个键")
        }
    }
}

testNetworkKeys()