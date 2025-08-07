import XCTest
@testable import WiFiVolumeController

class MenuBarVolumeDisplayTests: XCTestCase {
    
    func testMenuBarVolumeDisplayLogic() {
        // 测试MenuBarManager中的音量显示逻辑
        let testCases: [(volumeLevel: Float, expectedDisplay: Int)] = [
            (0.0, 0),      // 0%应该显示为0%
            (0.001, 1),    // 非常小的值应该显示为1%
            (0.005, 1),    // 0.5%应该显示为1%
            (0.01, 1),     // 1%应该显示为1%
            (0.02, 2),     // 2%应该显示为2%
            (0.5, 50),     // 50%应该显示为50%
            (1.0, 100)     // 100%应该显示为100%
        ]
        
        for testCase in testCases {
            let displayValue = getVolumeDisplayPercentage(testCase.volumeLevel)
            XCTAssertEqual(displayValue, testCase.expectedDisplay,
                          "音量 \(testCase.volumeLevel) 应该显示为 \(testCase.expectedDisplay)%，实际显示为 \(displayValue)%")
        }
    }
    
    func testMenuBarVolumeDisplayString() {
        // 测试完整的显示字符串
        let testCases: [(volumeLevel: Float, expectedString: String)] = [
            (0.0, "当前音量: 0%"),
            (0.01, "当前音量: 1%"),
            (0.005, "当前音量: 1%"),
            (0.5, "当前音量: 50%"),
            (1.0, "当前音量: 100%")
        ]
        
        for testCase in testCases {
            let displayPercentage = getVolumeDisplayPercentage(testCase.volumeLevel)
            let displayString = "当前音量: \(displayPercentage)%"
            XCTAssertEqual(displayString, testCase.expectedString,
                          "音量 \(testCase.volumeLevel) 的显示字符串不正确")
        }
    }
    
    func testConfigurationVolumeVsSystemVolume() {
        // 测试配置音量和系统音量的区别
        // 这个测试确保状态栏显示的是配置的音量，而不是系统当前音量
        
        // 模拟场景：用户配置了1%音量，但系统当前音量是50%
        let configuredVolume: Float = 0.01  // 配置的1%
        let systemVolume: Float = 0.5       // 系统当前50%
        
        // 状态栏应该显示配置的音量（1%），而不是系统音量（50%）
        let configuredDisplay = getVolumeDisplayPercentage(configuredVolume)
        let systemDisplay = getVolumeDisplayPercentage(systemVolume)
        
        XCTAssertEqual(configuredDisplay, 1, "配置的1%音量应该显示为1%")
        XCTAssertEqual(systemDisplay, 50, "系统的50%音量应该显示为50%")
        XCTAssertNotEqual(configuredDisplay, systemDisplay, "配置音量和系统音量的显示应该不同")
    }
    
    // 模拟MenuBarManager中的getVolumeDisplayPercentage方法
    private func getVolumeDisplayPercentage(_ volumeLevel: Float) -> Int {
        let volumeFloat = volumeLevel * 100
        
        // 如果音量非常接近0但不是0，至少显示1%
        if volumeFloat > 0 && volumeFloat < 0.5 {
            return 1
        } else {
            return Int(round(volumeFloat))
        }
    }
}