#!/usr/bin/env swift

import Foundation
import SystemConfiguration

// 测试 SCDynamicStore 网络监控功能

class NetworkMonitorTest {
    private var dynamicStore: SCDynamicStore?
    private var runLoopSource: CFRunLoopSource?
    
    func testSCDynamicStore() {
        print("开始测试 SCDynamicStore 网络监控...")
        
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
            "NetworkMonitorTest" as CFString,
            { (store, changedKeys, info) in
                print("网络配置发生变化:")
                let keys = changedKeys as NSArray as! [String]
                for key in keys {
                    print("  - \(key)")
                    
                    // 获取键值
                    if let value = SCDynamicStoreCopyValue(store, key as CFString) {
                        print("    值: \(value)")
                    }
                }
            },
            &context
        ) else {
            print("❌ 创建 SCDynamicStore 失败")
            return
        }
        
        dynamicStore = store
        
        // 设置要监控的网络配置键
        let keys = [
            "State:/Network/Global/IPv4",
            "State:/Network/Global/IPv6",
            "State:/Network/Interface/en0/AirPort",
            "State:/Network/Interface/en1/AirPort"
        ] as CFArray
        
        let patterns = [
            "State:/Network/Interface/.*/AirPort",
            "State:/Network/Interface/.*/IPv4",
            "State:/Network/Global/.*"
        ] as CFArray
        
        // 设置监控的键和模式
        if !SCDynamicStoreSetNotificationKeys(store, keys, patterns) {
            print("❌ 设置监控键失败")
            return
        }
        
        // 创建运行循环源
        runLoopSource = SCDynamicStoreCreateRunLoopSource(kCFAllocatorDefault, store, 0)
        guard let source = runLoopSource else {
            print("❌ 创建运行循环源失败")
            return
        }
        
        // 添加到当前运行循环
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, CFRunLoopMode.defaultMode)
        
        print("✅ SCDynamicStore 监控已启动")
        print("请尝试连接/断开 WiFi 网络来测试监控功能...")
        print("按 Ctrl+C 退出测试")
        
        // 显示当前网络状态
        showCurrentNetworkStatus()
        
        // 运行循环
        CFRunLoopRun()
    }
    
    func showCurrentNetworkStatus() {
        guard let store = dynamicStore else { return }
        
        print("\n当前网络状态:")
        
        // 检查 AirPort 接口
        let airportKeys = [
            "State:/Network/Interface/en0/AirPort",
            "State:/Network/Interface/en1/AirPort"
        ]
        
        for key in airportKeys {
            if let value = SCDynamicStoreCopyValue(store, key as CFString) as? [String: Any] {
                print("  \(key):")
                if let ssid = value["SSID_STR"] as? String {
                    print("    SSID: \(ssid)")
                }
                if let bssid = value["BSSID"] as? String {
                    print("    BSSID: \(bssid)")
                }
                if let power = value["Power Status"] as? Bool {
                    print("    电源状态: \(power ? "开启" : "关闭")")
                }
            }
        }
        
        // 检查全局 IPv4 状态
        if let value = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any] {
            print("  全局 IPv4 状态:")
            if let primaryInterface = value["PrimaryInterface"] as? String {
                print("    主接口: \(primaryInterface)")
            }
            if let primaryService = value["PrimaryService"] as? String {
                print("    主服务: \(primaryService)")
            }
        }
        
        print("")
    }
    
    deinit {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, CFRunLoopMode.defaultMode)
        }
    }
}

// 运行测试
let test = NetworkMonitorTest()
test.testSCDynamicStore()