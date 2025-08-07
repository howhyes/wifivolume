import Foundation
import os.log

// MARK: - Logger实现
class Logger: LoggerProtocol {
    
    // MARK: - Properties
    private static let subsystem = "com.example.WiFiVolumeController"
    private static let category = "WiFiVolumeController"
    
    private static let osLog = OSLog(subsystem: subsystem, category: category)
    
    // 日志文件路径
    private static let logFileURL: URL = {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return documentsPath.appendingPathComponent("WiFiVolumeController.log")
    }()
    
    // 日志级别
    enum LogLevel: String, CaseIterable {
        case debug = "DEBUG"
        case info = "INFO"
        case warning = "WARNING"
        case error = "ERROR"
    }
    
    // MARK: - Public Methods
    
    static func logInfo(_ message: String) {
        log(message: message, level: .info)
        os_log("%{public}@", log: osLog, type: .info, message)
    }
    
    static func logWarning(_ message: String) {
        log(message: message, level: .warning)
        os_log("%{public}@", log: osLog, type: .default, message)
    }
    
    static func logError(_ error: Error) {
        let message = "Error: \(error.localizedDescription)"
        log(message: message, level: .error)
        os_log("%{public}@", log: osLog, type: .error, message)
    }
    
    static func logDebug(_ message: String) {
        #if DEBUG
        log(message: message, level: .debug)
        os_log("%{public}@", log: osLog, type: .debug, message)
        #endif
    }
    
    // MARK: - Private Methods
    
    private static func log(message: String, level: LogLevel) {
        let timestamp = DateFormatter.logFormatter.string(from: Date())
        let logMessage = "[\(timestamp)] [\(level.rawValue)] \(message)"
        
        // 写入文件
        writeToFile(logMessage)
        
        // 控制台输出
        print(logMessage)
    }
    
    private static func writeToFile(_ message: String) {
        let messageWithNewline = message + "\n"
        
        guard let data = messageWithNewline.data(using: .utf8) else { return }
        
        // 如果文件不存在，创建文件
        if !FileManager.default.fileExists(atPath: logFileURL.path) {
            FileManager.default.createFile(atPath: logFileURL.path, contents: nil, attributes: nil)
        }
        
        // 追加写入
        if let fileHandle = try? FileHandle(forWritingTo: logFileURL) {
            fileHandle.seekToEndOfFile()
            fileHandle.write(data)
            fileHandle.closeFile()
        }
        
        // 日志轮转 - 如果文件太大，创建新文件
        rotateLogFileIfNeeded()
    }
    
    private static func rotateLogFileIfNeeded() {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: logFileURL.path),
              let fileSize = attributes[.size] as? Int64 else { return }
        
        // 如果文件大于5MB，进行轮转
        if fileSize > 5 * 1024 * 1024 {
            let backupURL = logFileURL.appendingPathExtension("old")
            
            // 删除旧的备份文件
            try? FileManager.default.removeItem(at: backupURL)
            
            // 将当前日志文件重命名为备份文件
            try? FileManager.default.moveItem(at: logFileURL, to: backupURL)
            
            // 创建新的日志文件
            FileManager.default.createFile(atPath: logFileURL.path, contents: nil, attributes: nil)
        }
    }
    
    // MARK: - Public Utility Methods
    
    /// 获取日志文件内容
    static func getLogFileContent() -> String? {
        return try? String(contentsOf: logFileURL, encoding: .utf8)
    }
    
    /// 清空日志文件
    static func clearLogFile() {
        try? FileManager.default.removeItem(at: logFileURL)
        FileManager.default.createFile(atPath: logFileURL.path, contents: nil, attributes: nil)
        logInfo("日志文件已清空")
    }
    
    /// 获取日志文件路径
    static func getLogFilePath() -> String {
        return logFileURL.path
    }
}

// MARK: - DateFormatter Extension
private extension DateFormatter {
    static let logFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()
}