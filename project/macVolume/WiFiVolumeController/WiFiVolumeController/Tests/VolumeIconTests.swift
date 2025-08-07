import XCTest
@testable import WiFiVolumeController

class VolumeIconTests: XCTestCase {
    
    var menuBarManager: MenuBarManager!
    var mockConfigurationManager: MockConfigurationManager!
    var mockVolumeAdjustmentController: MockVolumeAdjustmentController!
    
    override func setUp() {
        super.setUp()
        
        mockConfigurationManager = MockConfigurationManager()
        mockVolumeAdjustmentController = MockVolumeAdjustmentController()
        
        menuBarManager = MenuBarManager(
            configurationManager: mockConfigurationManager,
            volumeAdjustmentController: mockVolumeAdjustmentController
        )
    }
    
    override func tearDown() {
        menuBarManager = nil
        mockConfigurationManager = nil
        mockVolumeAdjustmentController = nil
        super.tearDown()
    }
    
    // MARK: - 音量图标选择测试
    
    func testVolumeIconSelection_0Percent() {
        // 测试0%音量显示静音图标
        let iconName = getVolumeIconName(for: 0.0)
        XCTAssertEqual(iconName, "speaker.slash", "0%音量应该显示静音图标")
        
        let fallbackIcon = getFallbackIconName(for: 0.0)
        XCTAssertEqual(fallbackIcon, "NSVolumeOffTemplate", "0%音量的回退图标应该是静音模板")
    }
    
    func testVolumeIconSelection_1Percent() {
        // 测试1%音量显示低音量图标
        let iconName = getVolumeIconName(for: 0.01)
        XCTAssertEqual(iconName, "speaker.wave.1", "1%音量应该显示低音量图标")
        
        let fallbackIcon = getFallbackIconName(for: 0.01)
        XCTAssertEqual(fallbackIcon, "NSVolumeLowTemplate", "1%音量的回退图标应该是低音量模板")
    }
    
    func testVolumeIconSelection_32Percent() {
        // 测试32%音量显示低音量图标
        let iconName = getVolumeIconName(for: 0.32)
        XCTAssertEqual(iconName, "speaker.wave.1", "32%音量应该显示低音量图标")
        
        let fallbackIcon = getFallbackIconName(for: 0.32)
        XCTAssertEqual(fallbackIcon, "NSVolumeLowTemplate", "32%音量的回退图标应该是低音量模板")
    }
    
    func testVolumeIconSelection_33Percent() {
        // 测试33%音量显示中音量图标
        let iconName = getVolumeIconName(for: 0.33)
        XCTAssertEqual(iconName, "speaker.wave.2", "33%音量应该显示中音量图标")
        
        let fallbackIcon = getFallbackIconName(for: 0.33)
        XCTAssertEqual(fallbackIcon, "NSVolumeMediumTemplate", "33%音量的回退图标应该是中音量模板")
    }
    
    func testVolumeIconSelection_65Percent() {
        // 测试65%音量显示中音量图标
        let iconName = getVolumeIconName(for: 0.65)
        XCTAssertEqual(iconName, "speaker.wave.2", "65%音量应该显示中音量图标")
        
        let fallbackIcon = getFallbackIconName(for: 0.65)
        XCTAssertEqual(fallbackIcon, "NSVolumeMediumTemplate", "65%音量的回退图标应该是中音量模板")
    }
    
    func testVolumeIconSelection_66Percent() {
        // 测试66%音量显示高音量图标
        let iconName = getVolumeIconName(for: 0.66)
        XCTAssertEqual(iconName, "speaker.wave.3", "66%音量应该显示高音量图标")
        
        let fallbackIcon = getFallbackIconName(for: 0.66)
        XCTAssertEqual(fallbackIcon, "NSVolumeUpTemplate", "66%音量的回退图标应该是高音量模板")
    }
    
    func testVolumeIconSelection_100Percent() {
        // 测试100%音量显示高音量图标
        let iconName = getVolumeIconName(for: 1.0)
        XCTAssertEqual(iconName, "speaker.wave.3", "100%音量应该显示高音量图标")
        
        let fallbackIcon = getFallbackIconName(for: 1.0)
        XCTAssertEqual(fallbackIcon, "NSVolumeUpTemplate", "100%音量的回退图标应该是高音量模板")
    }
    
    // MARK: - 边界值测试
    
    func testVolumeIconSelection_BoundaryValues() {
        // 测试关键边界值
        let testCases: [(Float, String, String)] = [
            (0.0, "speaker.slash", "NSVolumeOffTemplate"),           // 0%
            (0.001, "speaker.wave.1", "NSVolumeLowTemplate"),        // 0.1%
            (0.01, "speaker.wave.1", "NSVolumeLowTemplate"),         // 1%
            (0.329, "speaker.wave.1", "NSVolumeLowTemplate"),        // 32.9%
            (0.33, "speaker.wave.2", "NSVolumeMediumTemplate"),      // 33%
            (0.659, "speaker.wave.2", "NSVolumeMediumTemplate"),     // 65.9%
            (0.66, "speaker.wave.3", "NSVolumeUpTemplate"),          // 66%
            (1.0, "speaker.wave.3", "NSVolumeUpTemplate")            // 100%
        ]
        
        for (volume, expectedIcon, expectedFallback) in testCases {
            let iconName = getVolumeIconName(for: volume)
            let fallbackIcon = getFallbackIconName(for: volume)
            
            XCTAssertEqual(iconName, expectedIcon, 
                          "音量 \(Int(volume * 100))% 应该显示图标 \(expectedIcon)")
            XCTAssertEqual(fallbackIcon, expectedFallback, 
                          "音量 \(Int(volume * 100))% 的回退图标应该是 \(expectedFallback)")
        }
    }
    
    // MARK: - 特殊情况测试
    
    func testVolumeIconSelection_VeryLowVolumes() {
        // 测试非常低的音量值
        let veryLowVolumes: [Float] = [0.001, 0.005, 0.009, 0.01, 0.02, 0.05]
        
        for volume in veryLowVolumes {
            let iconName = getVolumeIconName(for: volume)
            let fallbackIcon = getFallbackIconName(for: volume)
            
            XCTAssertEqual(iconName, "speaker.wave.1", 
                          "非常低的音量 \(volume) 应该显示低音量图标")
            XCTAssertEqual(fallbackIcon, "NSVolumeLowTemplate", 
                          "非常低的音量 \(volume) 的回退图标应该是低音量模板")
        }
    }
    
    func testVolumeIconSelection_InvalidValues() {
        // 测试无效或边界外的值
        let invalidVolumes: [Float] = [-0.1, 1.1, 2.0]
        
        for volume in invalidVolumes {
            let iconName = getVolumeIconName(for: volume)
            let fallbackIcon = getFallbackIconName(for: volume)
            
            // 负值应该被当作静音处理
            if volume < 0 {
                XCTAssertEqual(iconName, "speaker.slash", 
                              "负音量值应该显示静音图标")
                XCTAssertEqual(fallbackIcon, "NSVolumeOffTemplate", 
                              "负音量值的回退图标应该是静音模板")
            } else {
                // 超过100%的值应该被当作高音量处理
                XCTAssertEqual(iconName, "speaker.wave.3", 
                              "超过100%的音量值应该显示高音量图标")
                XCTAssertEqual(fallbackIcon, "NSVolumeUpTemplate", 
                              "超过100%的音量值的回退图标应该是高音量模板")
            }
        }
    }
    
    // MARK: - 辅助方法（模拟MenuBarManager的私有方法）
    
    private func getVolumeIconName(for volume: Float) -> String {
        // 使用更精确的音量判断，确保1%音量显示正确的图标
        let volumePercentage = volume * 100
        
        switch volumePercentage {
        case 0.0:
            return "speaker.slash"           // 静音 (0%)
        case 0.1..<33.0:
            return "speaker.wave.1"          // 低音量 (1%-32%)
        case 33.0..<66.0:
            return "speaker.wave.2"          // 中音量 (33%-65%)
        default:
            return "speaker.wave.3"          // 高音量 (66%-100%)
        }
    }
    
    private func getFallbackIconName(for volume: Float) -> String {
        // 使用更精确的音量判断，确保1%音量显示正确的图标
        let volumePercentage = volume * 100
        
        switch volumePercentage {
        case 0.0:
            return "NSVolumeOffTemplate"     // 静音 (0%)
        case 0.1..<33.0:
            return "NSVolumeLowTemplate"     // 低音量 (1%-32%)
        case 33.0..<66.0:
            return "NSVolumeMediumTemplate"  // 中音量 (33%-65%)
        default:
            return "NSVolumeUpTemplate"      // 高音量 (66%-100%)
        }
    }
}

// MARK: - Mock Classes

class MockVolumeAdjustmentController {
    var mockNetworkName: String?
    var mockHasConfig: Bool = false
    var mockCurrentVolume: Float?
    
    func getCurrentNetworkStatus() -> (networkName: String?, hasConfig: Bool, currentVolume: Float?) {
        return (mockNetworkName, mockHasConfig, mockCurrentVolume)
    }
}