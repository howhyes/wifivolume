# WiFi Volume Controller 代码签名和公证指南

本指南将帮助您配置代码签名和公证，以便将 WiFi Volume Controller 分发给用户。

## 前提条件

### 1. Apple Developer Account
- 需要有效的 Apple Developer Program 账户
- 账户类型：个人或组织开发者账户（不支持企业账户的公证）

### 2. 开发环境
- macOS 10.15 或更高版本
- Xcode 12 或更高版本
- 命令行工具已安装

### 3. 证书要求
需要以下两个证书：
- **Developer ID Application**: 用于签名应用程序
- **Developer ID Installer**: 用于签名安装包（可选）

## 证书配置

### 1. 创建证书

1. 登录 [Apple Developer Portal](https://developer.apple.com)
2. 进入 "Certificates, Identifiers & Profiles"
3. 点击 "Certificates" → "+"
4. 选择 "Developer ID Application"
5. 按照指示创建并下载证书
6. 双击证书文件安装到钥匙串

### 2. 验证证书安装

```bash
# 查看已安装的代码签名证书
security find-identity -v -p codesigning

# 应该看到类似输出：
# 1) XXXXXXXXXX "Developer ID Application: Your Name (TEAM_ID)"
```

### 3. 获取团队 ID

在 Apple Developer Portal 的 "Membership" 页面可以找到您的 Team ID。

## App-Specific Password 配置

### 1. 生成应用专用密码

1. 登录 [Apple ID 账户页面](https://appleid.apple.com)
2. 在 "安全" 部分点击 "生成密码"
3. 输入标签（如 "WiFi Volume Controller Notarization"）
4. 保存生成的密码

### 2. 配置环境变量

创建 `.env` 文件或在终端中设置：

```bash
export DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAM_ID)"
export APPLE_ID="your-apple-id@example.com"
export APP_SPECIFIC_PASSWORD="your-app-specific-password"
export TEAM_ID="YOUR_TEAM_ID"
```

## 构建配置

### 1. 修改构建脚本

编辑 `Scripts/build_and_sign.sh` 文件，更新以下变量：

```bash
DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAM_ID)"
DEVELOPER_ID_INSTALLER="Developer ID Installer: Your Name (TEAM_ID)"
APPLE_ID="your-apple-id@example.com"
APP_SPECIFIC_PASSWORD="your-app-specific-password"
TEAM_ID="YOUR_TEAM_ID"
```

### 2. 更新应用信息

编辑 `Scripts/app_info.plist`，更新：

```xml
<key>CFBundleIdentifier</key>
<string>com.yourcompany.wifivolume</string>

<key>NSHumanReadableCopyright</key>
<string>Copyright © 2024 Your Company. All rights reserved.</string>
```

### 3. 配置权限文件

根据需要修改 `Scripts/entitlements.plist`。当前配置包括：
- 网络访问
- 音频设备访问
- 位置服务（WiFi 需要）
- 文件访问权限

## 构建和签名流程

### 1. 完整构建流程

```bash
# 执行完整的构建、签名和公证流程
./Scripts/build_and_sign.sh --all

# 或者跳过公证（用于测试）
./Scripts/build_and_sign.sh --all --skip-notarize
```

### 2. 分步执行

```bash
# 仅清理
./Scripts/build_and_sign.sh --clean

# 仅构建
./Scripts/build_and_sign.sh --build

# 仅签名
./Scripts/build_and_sign.sh --sign

# 仅创建 DMG
./Scripts/build_and_sign.sh --dmg

# 仅公证
./Scripts/build_and_sign.sh --notarize
```

### 3. 验证签名

```bash
# 验证所有签名和公证状态
./Scripts/verify_signature.sh --all

# 生成验证报告
./Scripts/verify_signature.sh --report
```

## 常见问题解决

### 1. 证书问题

**问题**: "No signing certificate found"
**解决**: 
- 确保证书已正确安装到钥匙串
- 检查证书是否过期
- 验证证书名称是否与脚本中的配置匹配

### 2. 公证问题

**问题**: "Notarization failed"
**解决**:
- 检查 Apple ID 和应用专用密码是否正确
- 确保应用已正确签名
- 检查网络连接
- 查看详细错误信息：`xcrun notarytool log --apple-id YOUR_APPLE_ID --password YOUR_PASSWORD SUBMISSION_ID`

### 3. Gatekeeper 问题

**问题**: "App can't be opened because it is from an unidentified developer"
**解决**:
- 确保应用已使用 Developer ID 证书签名
- 完成公证流程
- 验证签名：`codesign --verify --deep --strict YourApp.app`

### 4. 权限问题

**问题**: 应用无法访问 WiFi 或音频
**解决**:
- 检查 `entitlements.plist` 配置
- 确保应用信息中包含了必要的使用说明
- 考虑禁用沙盒（如果不需要 Mac App Store 分发）

## 分发准备

### 1. 测试签名的应用

在分发前，请在不同的 Mac 上测试：

```bash
# 在目标机器上验证
spctl --assess --type execute --verbose YourApp.app
spctl --assess --type open --context context:primary-signature --verbose YourApp.dmg
```

### 2. 创建安装说明

为用户创建安装和使用说明，包括：
- 系统要求
- 安装步骤
- 首次运行时的权限授予
- 故障排除指南

### 3. 备份证书

确保备份您的开发者证书和私钥：
- 从钥匙串导出证书（.p12 格式）
- 安全存储备份文件
- 记录证书过期日期

## 自动化建议

### 1. CI/CD 集成

可以将构建脚本集成到 CI/CD 流程中：

```yaml
# GitHub Actions 示例
- name: Build and Sign
  env:
    DEVELOPER_ID_APPLICATION: ${{ secrets.DEVELOPER_ID_APPLICATION }}
    APPLE_ID: ${{ secrets.APPLE_ID }}
    APP_SPECIFIC_PASSWORD: ${{ secrets.APP_SPECIFIC_PASSWORD }}
    TEAM_ID: ${{ secrets.TEAM_ID }}
  run: ./Scripts/build_and_sign.sh --all
```

### 2. 版本管理

建议使用语义化版本控制：
- 主版本号：重大更改
- 次版本号：新功能
- 修订号：错误修复

### 3. 发布检查清单

发布前检查：
- [ ] 代码已签名
- [ ] 应用已公证
- [ ] 在多台 Mac 上测试
- [ ] 更新版本号
- [ ] 更新变更日志
- [ ] 创建发布说明

## 安全注意事项

1. **保护私钥**: 永远不要将私钥提交到版本控制系统
2. **限制访问**: 只有必要的人员才能访问签名证书
3. **定期更新**: 定期更新证书和密码
4. **监控使用**: 监控证书的使用情况
5. **备份策略**: 制定证书备份和恢复策略

## 支持资源

- [Apple Code Signing Guide](https://developer.apple.com/library/archive/documentation/Security/Conceptual/CodeSigningGuide/)
- [Notarizing macOS Software](https://developer.apple.com/documentation/security/notarizing_macos_software_before_distribution)
- [Gatekeeper and Runtime Protection](https://developer.apple.com/documentation/security/hardened_runtime)
- [Troubleshooting Code Signing](https://developer.apple.com/library/archive/technotes/tn2206/_index.html)

如有问题，请参考 Apple 开发者文档或联系 Apple 开发者支持。