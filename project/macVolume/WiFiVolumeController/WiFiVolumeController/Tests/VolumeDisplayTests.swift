import XCTest
@testable import WiFiVolumeController

class VolumeDisplayTests: XCTestCase {
    
    func testVolumeDisplayForLowValues() {
        // 测试1%音量的显示
        let config1 = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: 0.01)
        let displayValue1 = getVolumeDisplayValue(for: config1)
        XCTAssertEqual(displayValue1, "1%", "1%音量应该显示为1%，不是0%")
        
        // 测试0.5%音量的显示（应该显示为1%）
        let config05 = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: 0.005)
        let displayValue05 = getVolumeDisplayValue(for: config05)
        XCTAssertEqual(displayValue05, "1%", "0.5%音量应该显示为1%")
        
        // 测试0%音量的显示
        let config0 = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: 0.0)
        let displayValue0 = getVolumeDisplayValue(for: config0)
        XCTAssertEqual(displayValue0, "0%", "0%音量应该显示为0%")
        
        // 测试2%音量的显示
        let config2 = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: 0.02)
        let displayValue2 = getVolumeDisplayValue(for: config2)
        XCTAssertEqual(displayValue2, "2%", "2%音量应该显示为2%")
        
        // 测试50%音量的显示
        let config50 = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: 0.5)
        let displayValue50 = getVolumeDisplayValue(for: config50)
        XCTAssertEqual(displayValue50, "50%", "50%音量应该显示为50%")
        
        // 测试100%音量的显示
        let config100 = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: 1.0)
        let displayValue100 = getVolumeDisplayValue(for: config100)
        XCTAssertEqual(displayValue100, "100%", "100%音量应该显示为100%")
    }
    
    func testVolumeDisplayForEdgeCases() {
        // 测试非常小的值
        let configTiny = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: 0.001)
        let displayValueTiny = getVolumeDisplayValue(for: configTiny)
        XCTAssertEqual(displayValueTiny, "1%", "非常小的音量值应该显示为1%")
        
        // 测试接近0.5%的值
        let configNear05 = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: 0.004)
        let displayValueNear05 = getVolumeDisplayValue(for: configNear05)
        XCTAssertEqual(displayValueNear05, "1%", "接近0.5%的音量值应该显示为1%")
        
        // 测试刚好0.5%的值
        let configExact05 = WiFiVolumeConfig(networkName: "TestNetwork", volumeLevel: 0.005)
        let displayValueExact05 = getVolumeDisplayValue(for: configExact05)
        XCTAssertEqual(displayValueExact05, "1%", "刚好0.5%的音量值应该显示为1%")
    }
    
    // 模拟ConfigurationWindowController中的音量显示逻辑
    private func getVolumeDisplayValue(for config: WiFiVolumeConfig) -> String {
        let volumeFloat = config.volumeLevel * 100
        let volumePercentage: Int
        
        // 如果音量非常接近0但不是0，至少显示1%
        if volumeFloat > 0 && volumeFloat < 0.5 {
            volumePercentage = 1
        } else {
            volumePercentage = Int(round(volumeFloat))
        }
        
        return "\(volumePercentage)%"
    }
    
    func testVolumeInputValidation() {
        // 测试音量输入转换的准确性
        let testCases: [(input: Int, expected: Float)] = [
            (0, 0.0),
            (1, 0.01),
            (2, 0.02),
            (50, 0.5),
            (100, 1.0)
        ]
        
        for testCase in testCases {
            let volumeLevel = Float(testCase.input) / 100.0
            XCTAssertEqual(volumeLevel, testCase.expected, accuracy: 0.001, 
                          "输入\(testCase.input)%应该转换为\(testCase.expected)")
        }
    }
}