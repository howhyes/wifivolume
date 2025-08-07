#!/bin/bash

# WiFi Volume Controller 构建和签名脚本
# 用于自动化构建、签名和公证流程

set -e  # 遇到错误时退出

# 配置变量
PROJECT_NAME="WiFiVolumeController"
SCHEME_NAME="WiFiVolumeController"
CONFIGURATION="Release"
ARCHIVE_PATH="./build/${PROJECT_NAME}.xcarchive"
APP_PATH="${ARCHIVE_PATH}/Products/Applications/${PROJECT_NAME}.app"
DMG_PATH="./build/${PROJECT_NAME}.dmg"

# 签名配置（需要根据实际情况修改）
DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAM_ID)"
DEVELOPER_ID_INSTALLER="Developer ID Installer: Your Name (TEAM_ID)"
APPLE_ID="your-apple-id@example.com"
APP_SPECIFIC_PASSWORD="your-app-specific-password"
TEAM_ID="YOUR_TEAM_ID"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 日志函数
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查必要工具
check_requirements() {
    log_info "检查构建环境..."
    
    if ! command -v xcodebuild &> /dev/null; then
        log_error "xcodebuild 未找到，请安装 Xcode"
        exit 1
    fi
    
    if ! command -v codesign &> /dev/null; then
        log_error "codesign 未找到"
        exit 1
    fi
    
    if ! command -v xcrun &> /dev/null; then
        log_error "xcrun 未找到"
        exit 1
    fi
    
    log_info "构建环境检查完成"
}

# 清理构建目录
clean_build() {
    log_info "清理构建目录..."
    rm -rf ./build
    mkdir -p ./build
    
    # 清理 Xcode 构建缓存
    xcodebuild clean -project "${PROJECT_NAME}.xcodeproj" -scheme "$SCHEME_NAME" -configuration "$CONFIGURATION"
    
    log_info "构建目录清理完成"
}

# 构建应用
build_app() {
    log_info "开始构建应用..."
    
    xcodebuild archive \
        -project "${PROJECT_NAME}.xcodeproj" \
        -scheme "$SCHEME_NAME" \
        -configuration "$CONFIGURATION" \
        -archivePath "$ARCHIVE_PATH" \
        CODE_SIGN_IDENTITY="$DEVELOPER_ID_APPLICATION" \
        DEVELOPMENT_TEAM="$TEAM_ID" \
        CODE_SIGN_STYLE=Manual \
        PROVISIONING_PROFILE_SPECIFIER="" \
        -allowProvisioningUpdates
    
    if [ $? -eq 0 ]; then
        log_info "应用构建成功"
    else
        log_error "应用构建失败"
        exit 1
    fi
}

# 签名应用
sign_app() {
    log_info "开始签名应用..."
    
    # 检查应用是否存在
    if [ ! -d "$APP_PATH" ]; then
        log_error "应用文件不存在: $APP_PATH"
        exit 1
    fi
    
    # 签名应用
    codesign --force --deep --sign "$DEVELOPER_ID_APPLICATION" \
        --options runtime \
        --entitlements "./Scripts/entitlements.plist" \
        "$APP_PATH"
    
    if [ $? -eq 0 ]; then
        log_info "应用签名成功"
    else
        log_error "应用签名失败"
        exit 1
    fi
    
    # 验证签名
    log_info "验证应用签名..."
    codesign --verify --deep --strict --verbose=2 "$APP_PATH"
    
    if [ $? -eq 0 ]; then
        log_info "应用签名验证成功"
    else
        log_error "应用签名验证失败"
        exit 1
    fi
}

# 创建 DMG
create_dmg() {
    log_info "创建 DMG 安装包..."
    
    # 创建临时目录
    TEMP_DMG_DIR="./build/dmg_temp"
    mkdir -p "$TEMP_DMG_DIR"
    
    # 复制应用到临时目录
    cp -R "$APP_PATH" "$TEMP_DMG_DIR/"
    
    # 创建 Applications 链接
    ln -s /Applications "$TEMP_DMG_DIR/Applications"
    
    # 创建 DMG
    hdiutil create -volname "$PROJECT_NAME" \
        -srcfolder "$TEMP_DMG_DIR" \
        -ov -format UDZO \
        "$DMG_PATH"
    
    # 清理临时目录
    rm -rf "$TEMP_DMG_DIR"
    
    if [ $? -eq 0 ]; then
        log_info "DMG 创建成功: $DMG_PATH"
    else
        log_error "DMG 创建失败"
        exit 1
    fi
}

# 签名 DMG
sign_dmg() {
    log_info "签名 DMG..."
    
    codesign --force --sign "$DEVELOPER_ID_APPLICATION" "$DMG_PATH"
    
    if [ $? -eq 0 ]; then
        log_info "DMG 签名成功"
    else
        log_error "DMG 签名失败"
        exit 1
    fi
}

# 公证应用
notarize_app() {
    log_info "开始公证流程..."
    
    # 上传到 Apple 进行公证
    log_info "上传应用进行公证..."
    xcrun notarytool submit "$DMG_PATH" \
        --apple-id "$APPLE_ID" \
        --password "$APP_SPECIFIC_PASSWORD" \
        --team-id "$TEAM_ID" \
        --wait
    
    if [ $? -eq 0 ]; then
        log_info "公证成功"
        
        # 装订公证票据
        log_info "装订公证票据..."
        xcrun stapler staple "$DMG_PATH"
        
        if [ $? -eq 0 ]; then
            log_info "公证票据装订成功"
        else
            log_error "公证票据装订失败"
            exit 1
        fi
    else
        log_error "公证失败"
        exit 1
    fi
}

# 验证最终产品
verify_final_product() {
    log_info "验证最终产品..."
    
    # 验证 DMG 签名
    codesign --verify --deep --strict --verbose=2 "$DMG_PATH"
    
    # 验证公证状态
    xcrun stapler validate "$DMG_PATH"
    
    # 检查 Gatekeeper
    spctl --assess --type open --context context:primary-signature --verbose "$DMG_PATH"
    
    if [ $? -eq 0 ]; then
        log_info "最终产品验证成功"
    else
        log_error "最终产品验证失败"
        exit 1
    fi
}

# 显示帮助信息
show_help() {
    echo "WiFi Volume Controller 构建和签名脚本"
    echo ""
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  -h, --help          显示此帮助信息"
    echo "  -c, --clean         仅清理构建目录"
    echo "  -b, --build         仅构建应用"
    echo "  -s, --sign          仅签名应用"
    echo "  -d, --dmg           仅创建 DMG"
    echo "  -n, --notarize      仅公证应用"
    echo "  -a, --all           执行完整流程（默认）"
    echo "  --skip-notarize     跳过公证步骤"
    echo ""
    echo "环境变量:"
    echo "  DEVELOPER_ID_APPLICATION    开发者 ID 应用证书"
    echo "  APPLE_ID                   Apple ID"
    echo "  APP_SPECIFIC_PASSWORD      应用专用密码"
    echo "  TEAM_ID                    团队 ID"
}

# 主函数
main() {
    local skip_notarize=false
    local action="all"
    
    # 解析命令行参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -c|--clean)
                action="clean"
                shift
                ;;
            -b|--build)
                action="build"
                shift
                ;;
            -s|--sign)
                action="sign"
                shift
                ;;
            -d|--dmg)
                action="dmg"
                shift
                ;;
            -n|--notarize)
                action="notarize"
                shift
                ;;
            -a|--all)
                action="all"
                shift
                ;;
            --skip-notarize)
                skip_notarize=true
                shift
                ;;
            *)
                log_error "未知选项: $1"
                show_help
                exit 1
                ;;
        esac
    done
    
    # 检查环境变量
    if [ "$action" != "clean" ] && [ "$action" != "help" ]; then
        if [ -z "$DEVELOPER_ID_APPLICATION" ] || [ -z "$APPLE_ID" ] || [ -z "$TEAM_ID" ]; then
            log_warning "请设置必要的环境变量或修改脚本中的配置"
        fi
    fi
    
    # 执行相应操作
    case $action in
        clean)
            clean_build
            ;;
        build)
            check_requirements
            build_app
            ;;
        sign)
            sign_app
            ;;
        dmg)
            create_dmg
            sign_dmg
            ;;
        notarize)
            notarize_app
            ;;
        all)
            check_requirements
            clean_build
            build_app
            sign_app
            create_dmg
            sign_dmg
            
            if [ "$skip_notarize" = false ]; then
                notarize_app
            else
                log_warning "跳过公证步骤"
            fi
            
            verify_final_product
            
            log_info "构建流程完成！"
            log_info "输出文件: $DMG_PATH"
            ;;
    esac
}

# 运行主函数
main "$@"