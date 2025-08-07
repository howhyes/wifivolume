import Foundation

// MARK: - 音量显示修复演示
// 此文件演示了修复音量显示问题的解决方案

/*
 问题描述：
 当用户配置音量为1%时，在UI中显示为0%
 
 问题原因：
 使用 Int(config.volumeLevel * 100) 进行显示转换时，
 由于浮点数精度问题，可能导致1%显示为0%
 
 解决方案：
 使用更精确的显示逻辑，确保非零的小音量值至少显示为1%
 */

class VolumeDisplayFixDemo {
    
    // MARK: - 问题演示
    
    /// 演示修复前的问题
    func demonstrateOriginalProblem() {
        print("=== 修复前的问题演示 ===")
        
        let testConfigs = [
            ("0%音量", 0.0),
            ("1%音量", 0.01),
            ("0.5%音量", 0.005),
            ("0.1%音量", 0.001),
            ("2%音量", 0.02)
        ]
        
        for (description, volumeLevel) in testConfigs {
            let originalDisplay = Int(volumeLevel * 100)
            print("\(description) (volumeLevel: \(volumeLevel)) -> 原始显示: \(originalDisplay)%")
        }
    }
    
    /// 演示修复后的效果
    func demonstrateFixedSolution() {
        print("\n=== 修复后的效果演示 ===")
        
        let testConfigs = [
            ("0%音量", 0.0),
            ("1%音量", 0.01),
            ("0.5%音量", 0.005),
            ("0.1%音量", 0.001),
            ("2%音量", 0.02),
            ("50%音量", 0.5),
            ("100%音量", 1.0)
        ]
        
        for (description, volumeLevel) in testConfigs {
            let fixedDisplay = getFixedVolumeDisplay(volumeLevel)
            print("\(description) (volumeLevel: \(volumeLevel)) -> 修复后显示: \(fixedDisplay)")
        }
    }
    
    // MARK: - 修复后的显示逻辑
    
    /// 修复后的音量显示逻辑
    /// - Parameter volumeLevel: 音量级别 (0.0 - 1.0)
    /// - Returns: 显示字符串
    private func getFixedVolumeDisplay(_ volumeLevel: Float) -> String {
        let volumeFloat = volumeLevel * 100
        let volumePercentage: Int
        
        // 如果音量非常接近0但不是0，至少显示1%
        if volumeFloat > 0 && volumeFloat < 0.5 {
            volumePercentage = 1
        } else {
            volumePercentage = Int(round(volumeFloat))
        }
        
        return "\(volumePercentage)%"
    }
    
    // MARK: - 测试用例
    
    /// 运行所有测试用例
    func runAllTests() {
        print("音量显示修复演示")
        print("==================")
        
        demonstrateOriginalProblem()
        demonstrateFixedSolution()
        
        print("\n=== 修复验证 ===")
        verifyFix()
    }
    
    /// 验证修复是否正确
    private func verifyFix() {
        let testCases: [(volumeLevel: Float, expectedDisplay: String)] = [
            (0.0, "0%"),      // 真正的0%应该显示为0%
            (0.001, "1%"),    // 非常小的值应该显示为1%
            (0.005, "1%"),    // 0.5%应该显示为1%
            (0.01, "1%"),     // 1%应该显示为1%
            (0.02, "2%"),     // 2%应该显示为2%
            (0.5, "50%"),     // 50%应该显示为50%
            (1.0, "100%")     // 100%应该显示为100%
        ]
        
        var allPassed = true
        
        for testCase in testCases {
            let actualDisplay = getFixedVolumeDisplay(testCase.volumeLevel)
            let passed = actualDisplay == testCase.expectedDisplay
            
            if passed {
                print("✅ volumeLevel \(testCase.volumeLevel) -> \(actualDisplay) (期望: \(testCase.expectedDisplay))")
            } else {
                print("❌ volumeLevel \(testCase.volumeLevel) -> \(actualDisplay) (期望: \(testCase.expectedDisplay))")
                allPassed = false
            }
        }
        
        print("\n修复验证结果: \(allPassed ? "✅ 所有测试通过" : "❌ 部分测试失败")")
    }
    
    // MARK: - 使用示例
    
    /// 展示如何在实际代码中使用修复后的逻辑
    func showUsageExample() {
        print("\n=== 使用示例 ===")
        
        // 模拟用户配置
        struct MockWiFiVolumeConfig {
            let networkName: String
            let volumeLevel: Float
        }
        
        let configs = [
            MockWiFiVolumeConfig(networkName: "家庭WiFi", volumeLevel: 0.01),
            MockWiFiVolumeConfig(networkName: "办公室WiFi", volumeLevel: 0.5),
            MockWiFiVolumeConfig(networkName: "咖啡厅WiFi", volumeLevel: 0.005)
        ]
        
        print("配置列表显示:")
        for config in configs {
            let displayVolume = getFixedVolumeDisplay(config.volumeLevel)
            print("  \(config.networkName): \(displayVolume)")
        }
    }
}

// 使用示例
/*
let demo = VolumeDisplayFixDemo()
demo.runAllTests()
demo.showUsageExample()
*/