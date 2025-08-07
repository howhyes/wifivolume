import Cocoa
import Foundation

// MARK: - 配置窗口控制器
class ConfigurationWindowController: NSWindowController {
    
    // MARK: - Properties
    private let configurationManager: ConfigurationManagerProtocol
    
    // UI 组件
    private var tableView: NSTableView!
    private var scrollView: NSScrollView!
    private var addButton: NSButton!
    private var editButton: NSButton!
    private var deleteButton: NSButton!
    private var refreshButton: NSButton!
    
    // 应用设置控件
    private var showNotificationsCheckbox: NSButton!
    private var launchAtStartupCheckbox: NSButton!
    
    // 数据源
    private var configurations: [WiFiVolumeConfig] = []
    
    // MARK: - Initialization
    init(configurationManager: ConfigurationManagerProtocol) {
        self.configurationManager = configurationManager
        
        super.init(window: nil)
        
        setupWindow()
        setupUI()
        loadConfigurations()
        loadAppSettings()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Setup Methods
    
    private func setupWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 500),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        
        window.title = "WiFi 音量控制 - 配置管理"
        window.center()
        window.minSize = NSSize(width: 500, height: 400)
        
        self.window = window
    }
    
    private func setupUI() {
        guard let window = window else { return }
        
        let contentView = NSView(frame: window.contentView!.bounds)
        contentView.autoresizingMask = [.width, .height]
        window.contentView = contentView
        
        // 创建主要布局
        setupConfigurationsList(in: contentView)
        setupButtons(in: contentView)
        setupAppSettings(in: contentView)
        
        // 设置约束
        setupConstraints(in: contentView)
        
        // 更新按钮状态
        updateButtonStates()
    }
    
    private func setupConfigurationsList(in contentView: NSView) {
        // 创建表格视图
        tableView = NSTableView()
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.allowsMultipleSelection = false
        tableView.usesAlternatingRowBackgroundColors = true
        
        // 设置双击动作
        tableView.doubleAction = #selector(handleTableViewDoubleClick)
        tableView.target = self
        
        // 创建列
        let networkColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("network"))
        networkColumn.title = "网络名称"
        networkColumn.width = 200
        networkColumn.minWidth = 150
        tableView.addTableColumn(networkColumn)
        
        let volumeColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("volume"))
        volumeColumn.title = "音量"
        volumeColumn.width = 80
        volumeColumn.minWidth = 60
        tableView.addTableColumn(volumeColumn)
        
        let dateColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("date"))
        dateColumn.title = "更新时间"
        dateColumn.width = 150
        dateColumn.minWidth = 120
        tableView.addTableColumn(dateColumn)
        
        // 创建滚动视图
        scrollView = NSScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        
        contentView.addSubview(scrollView)
    }
    
    private func setupButtons(in contentView: NSView) {
        // 添加按钮
        addButton = NSButton(title: "添加", target: self, action: #selector(addConfiguration))
        addButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(addButton)
        
        // 编辑按钮
        editButton = NSButton(title: "编辑", target: self, action: #selector(editSelectedConfiguration))
        editButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(editButton)
        
        // 删除按钮
        deleteButton = NSButton(title: "删除", target: self, action: #selector(deleteSelectedConfiguration))
        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(deleteButton)
        
        // 刷新按钮
        refreshButton = NSButton(title: "刷新", target: self, action: #selector(refreshConfigurations))
        refreshButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(refreshButton)
    }
    
    private func setupAppSettings(in contentView: NSView) {
        // 通知开关
        showNotificationsCheckbox = NSButton(checkboxWithTitle: "显示通知", target: self, action: #selector(appSettingsChanged))
        showNotificationsCheckbox.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(showNotificationsCheckbox)
        
        // 开机启动
        launchAtStartupCheckbox = NSButton(checkboxWithTitle: "开机启动", target: self, action: #selector(appSettingsChanged))
        launchAtStartupCheckbox.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(launchAtStartupCheckbox)
    }
    
    private func setupConstraints(in contentView: NSView) {
        NSLayoutConstraint.activate([
            // 表格视图约束
            scrollView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            scrollView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            scrollView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            scrollView.heightAnchor.constraint(equalToConstant: 250),
            
            // 按钮约束
            addButton.topAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: 10),
            addButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            
            editButton.topAnchor.constraint(equalTo: addButton.topAnchor),
            editButton.leadingAnchor.constraint(equalTo: addButton.trailingAnchor, constant: 10),
            
            deleteButton.topAnchor.constraint(equalTo: addButton.topAnchor),
            deleteButton.leadingAnchor.constraint(equalTo: editButton.trailingAnchor, constant: 10),
            
            refreshButton.topAnchor.constraint(equalTo: addButton.topAnchor),
            refreshButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            // 应用设置约束
            showNotificationsCheckbox.topAnchor.constraint(equalTo: addButton.bottomAnchor, constant: 30),
            showNotificationsCheckbox.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            
            launchAtStartupCheckbox.topAnchor.constraint(equalTo: showNotificationsCheckbox.bottomAnchor, constant: 10),
            launchAtStartupCheckbox.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
        ])
    }
    
    // MARK: - Public Methods
    
    override func showWindow(_ sender: Any?) {
        Logger.logInfo("显示配置窗口")
        
        loadConfigurations()
        loadAppSettings()
        updateButtonStates()
        
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(nil)
    }
    
    // MARK: - Data Management
    
    private func loadConfigurations() {
        configurations = configurationManager.getAllConfigurations()
        tableView?.reloadData()
        updateButtonStates()
        
        Logger.logDebug("加载了 \(configurations.count) 个配置")
    }
    
    private func loadAppSettings() {
        let settings = configurationManager.getAppSettings()
        
        showNotificationsCheckbox?.state = settings.showNotifications ? .on : .off
        launchAtStartupCheckbox?.state = settings.launchAtStartup ? .on : .off
    }
    
    private func updateButtonStates() {
        let hasSelection = tableView?.selectedRow != -1
        editButton?.isEnabled = hasSelection
        deleteButton?.isEnabled = hasSelection
    }
    
    // MARK: - Action Methods
    
    @objc private func addConfiguration() {
        Logger.logInfo("用户添加新配置")
        showConfigurationDialog(config: nil) { [weak self] config in
            self?.saveConfiguration(config)
        }
    }
    
    @objc private func editSelectedConfiguration() {
        let selectedRow = tableView.selectedRow
        guard selectedRow >= 0 && selectedRow < configurations.count else { return }
        
        let config = configurations[selectedRow]
        Logger.logInfo("用户编辑配置: \(config.networkName)")
        
        showConfigurationDialog(config: config) { [weak self] updatedConfig in
            self?.saveConfiguration(updatedConfig)
        }
    }
    
    @objc private func deleteSelectedConfiguration() {
        let selectedRow = tableView.selectedRow
        guard selectedRow >= 0 && selectedRow < configurations.count else { return }
        
        let config = configurations[selectedRow]
        
        let alert = NSAlert()
        alert.messageText = "删除配置"
        alert.informativeText = "确定要删除网络 \"\(config.networkName)\" 的配置吗？"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "删除")
        alert.addButton(withTitle: "取消")
        
        if alert.runModal() == .alertFirstButtonReturn {
            deleteConfiguration(config)
        }
    }
    
    @objc private func refreshConfigurations() {
        Logger.logInfo("用户刷新配置列表")
        loadConfigurations()
    }
    
    @objc private func handleTableViewDoubleClick() {
        let clickedRow = tableView.clickedRow
        
        // 检查是否点击了有效的行
        guard clickedRow >= 0 && clickedRow < configurations.count else {
            return
        }
        
        Logger.logInfo("用户双击编辑配置，行号: \(clickedRow)")
        
        // 选中被双击的行
        tableView.selectRowIndexes(IndexSet(integer: clickedRow), byExtendingSelection: false)
        
        // 触发编辑操作
        editSelectedConfiguration()
    }
    
    @objc private func appSettingsChanged() {
        Logger.logInfo("用户修改应用设置")
        
        let settings = AppSettings(
            isMonitoringEnabled: true, // WiFi监控始终启用
            showNotifications: showNotificationsCheckbox.state == .on,
            launchAtStartup: launchAtStartupCheckbox.state == .on
        )
        
        switch configurationManager.saveAppSettings(settings) {
        case .success:
            Logger.logInfo("应用设置已保存")
        case .failure(let error):
            Logger.logError(error)
            showAlert(title: "保存设置失败", message: error.localizedDescription)
        }
    }
    
    // MARK: - Helper Methods
    
    private func saveConfiguration(_ config: WiFiVolumeConfig) {
        switch configurationManager.saveConfiguration(config) {
        case .success:
            Logger.logInfo("配置保存成功: \(config.networkName)")
            loadConfigurations()
            
            // 通知菜单栏更新配置列表
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .configurationDidChange, object: config)
            }
            
        case .failure(let error):
            Logger.logError(error)
            showAlert(title: "保存配置失败", message: error.localizedDescription)
        }
    }
    
    func deleteConfiguration(_ config: WiFiVolumeConfig) {
        switch configurationManager.deleteConfiguration(for: config.networkName) {
        case .success:
            Logger.logInfo("配置删除成功: \(config.networkName)")
            loadConfigurations()
            
            // 通知菜单栏更新配置列表
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .configurationDidChange, object: config.networkName)
            }
            
        case .failure(let error):
            Logger.logError(error)
            showAlert(title: "删除配置失败", message: error.localizedDescription)
        }
    }
    
    private func showConfigurationDialog(config: WiFiVolumeConfig?, completion: @escaping (WiFiVolumeConfig) -> Void) {
        let alert = NSAlert()
        alert.messageText = config == nil ? "添加配置" : "编辑配置"
        alert.informativeText = "请输入网络名称和音量设置"
        alert.alertStyle = .informational
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        
        // 创建输入视图
        let inputView = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 80))
        
        let networkLabel = NSTextField(labelWithString: "网络名称:")
        networkLabel.frame = NSRect(x: 0, y: 50, width: 80, height: 20)
        inputView.addSubview(networkLabel)
        
        let networkField = NSTextField(frame: NSRect(x: 90, y: 50, width: 200, height: 20))
        networkField.stringValue = config?.networkName ?? ""
        inputView.addSubview(networkField)
        
        let volumeLabel = NSTextField(labelWithString: "音量 (0-100):")
        volumeLabel.frame = NSRect(x: 0, y: 20, width: 80, height: 20)
        inputView.addSubview(volumeLabel)
        
        let volumeField = NSTextField(frame: NSRect(x: 90, y: 20, width: 200, height: 20))
        if let config = config {
            // 使用与表格显示相同的逻辑来显示音量值
            let volumeFloat = config.volumeLevel * 100
            let volumePercentage: Int
            
            if volumeFloat > 0 && volumeFloat < 0.5 {
                volumePercentage = 1
            } else {
                volumePercentage = Int(round(volumeFloat))
            }
            
            volumeField.stringValue = "\(volumePercentage)"
        } else {
            volumeField.stringValue = "50"
        }
        inputView.addSubview(volumeField)
        
        alert.accessoryView = inputView
        
        // 根据是添加还是编辑来设置不同的焦点
        DispatchQueue.main.async {
            if config == nil {
                // 添加新配置：焦点在网络名称输入框
                networkField.becomeFirstResponder()
                networkField.selectText(nil)
            } else {
                // 编辑现有配置：焦点在音量输入框，并选中所有文本
                volumeField.becomeFirstResponder()
                volumeField.selectText(nil)
            }
        }
        
        if alert.runModal() == .alertFirstButtonReturn {
            let networkName = networkField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            
            guard !networkName.isEmpty else {
                showAlert(title: "输入错误", message: "网络名称不能为空")
                return
            }
            
            guard let volumeInt = Int(volumeField.stringValue),
                  volumeInt >= 0 && volumeInt <= 100 else {
                showAlert(title: "输入错误", message: "音量值必须在0-100之间")
                return
            }
            
            let newConfig = WiFiVolumeConfig(networkName: networkName, volumeLevel: Float(volumeInt) / 100.0)
            completion(newConfig)
        }
    }
    
    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "确定")
        alert.runModal()
    }
}

// MARK: - NSTableViewDataSource
extension ConfigurationWindowController: NSTableViewDataSource {
    
    func numberOfRows(in tableView: NSTableView) -> Int {
        return configurations.count
    }
}

// MARK: - NSTableViewDelegate
extension ConfigurationWindowController: NSTableViewDelegate {
    
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row < configurations.count else { return nil }
        
        let config = configurations[row]
        let identifier = tableColumn?.identifier
        
        let cellView = NSTableCellView()
        let textField = NSTextField()
        textField.isBordered = false
        textField.isEditable = false
        textField.backgroundColor = .clear
        
        switch identifier?.rawValue {
        case "network":
            textField.stringValue = config.networkName
        case "volume":
            // 修复音量显示问题：使用更精确的计算方法
            let volumeFloat = config.volumeLevel * 100
            let volumePercentage: Int
            
            // 如果音量非常接近0但不是0，至少显示1%
            if volumeFloat > 0 && volumeFloat < 0.5 {
                volumePercentage = 1
            } else {
                volumePercentage = Int(round(volumeFloat))
            }
            
            textField.stringValue = "\(volumePercentage)%"
        case "date":
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            formatter.timeStyle = .short
            textField.stringValue = formatter.string(from: config.updatedAt)
        default:
            textField.stringValue = ""
        }
        
        cellView.addSubview(textField)
        textField.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            textField.leadingAnchor.constraint(equalTo: cellView.leadingAnchor, constant: 2),
            textField.trailingAnchor.constraint(equalTo: cellView.trailingAnchor, constant: -2),
            textField.centerYAnchor.constraint(equalTo: cellView.centerYAnchor)
        ])
        
        return cellView
    }
    
    func tableViewSelectionDidChange(_ notification: Notification) {
        updateButtonStates()
    }
}
