#!/bin/bash

# WiFi Volume Controller 签名验证脚本
# 用于验证应用的代码签名和公证状态

set -e

# 配置变量
PROJECT_NAME="WiFiVolumeController"
APP_PATH="./build/${PROJECT_NAME}.xcarchive/Products/Applications/${PROJECT_NAME}.app"
DMG_PATH="./build/${PROJECT_NAME}.dmg"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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

log_section() {
    echo -e "${BLUE}[SECTION]${NC} $1"
}

# 验证应用签名
verify_app_signature() {
    log_section "验证应用签名"
    
    if [ ! -d "$APP_PATH" ]; then
        log_error "应用文件不存在: $APP_PATH"
        return 1
    fi
    
    log_info "检查应用签名..."
    codesign --verify --deep --strict --verbose=2 "$APP_PATH"
    
    if [ $? -eq 0 ]; then
        log_info "✓ 应用签名验证成功"
    else
        log_error "✗ 应用签名验证失败"
        return 1
    fi
    
    log_info "显示签名信息..."
    codesign --display --verbose=4 "$APP_PATH"
    
    log_info "检查签名权限..."
    codesign --display --entitlements - "$APP_PATH"
}

# 验证 DMG 签名
verify_dmg_signature() {
    log_section "验证 DMG 签名"
    
    if [ ! -f "$DMG_PATH" ]; then
        log_error "DMG 文件不存在: $DMG_PATH"
        return 1
    fi
    
    log_info "检查 DMG 签名..."
    codesign --verify --deep --strict --verbose=2 "$DMG_PATH"
    
    if [ $? -eq 0 ]; then
        log_info "✓ DMG 签名验证成功"
    else
        log_error "✗ DMG 签名验证失败"
        return 1
    fi
    
    log_info "显示 DMG 签名信息..."
    codesign --display --verbose=4 "$DMG_PATH"
}

# 验证公证状态
verify_notarization() {
    log_section "验证公证状态"
    
    if [ ! -f "$DMG_PATH" ]; then
        log_error "DMG 文件不存在: $DMG_PATH"
        return 1
    fi
    
    log_info "检查公证票据..."
    xcrun stapler validate "$DMG_PATH"
    
    if [ $? -eq 0 ]; then
        log_info "✓ 公证票据验证成功"
    else
        log_warning "⚠ 公证票据验证失败或不存在"
    fi
    
    log_info "检查公证信息..."
    spctl --assess --type open --context context:primary-signature --verbose "$DMG_PATH"
}

# 验证 Gatekeeper 兼容性
verify_gatekeeper() {
    log_section "验证 Gatekeeper 兼容性"
    
    if [ -d "$APP_PATH" ]; then
        log_info "检查应用的 Gatekeeper 状态..."
        spctl --assess --type execute --verbose "$APP_PATH"
        
        if [ $? -eq 0 ]; then
            log_info "✓ 应用通过 Gatekeeper 检查"
        else
            log_warning "⚠ 应用未通过 Gatekeeper 检查"
        fi
    fi
    
    if [ -f "$DMG_PATH" ]; then
        log_info "检查 DMG 的 Gatekeeper 状态..."
        spctl --assess --type open --context context:primary-signature --verbose "$DMG_PATH"
        
        if [ $? -eq 0 ]; then
            log_info "✓ DMG 通过 Gatekeeper 检查"
        else
            log_warning "⚠ DMG 未通过 Gatekeeper 检查"
        fi
    fi
}

# 检查证书有效性
check_certificate_validity() {
    log_section "检查证书有效性"
    
    log_info "列出可用的代码签名证书..."
    security find-identity -v -p codesigning
    
    log_info "检查证书链..."
    if [ -d "$APP_PATH" ]; then
        codesign --display --verbose=4 "$APP_PATH" 2>&1 | grep "Authority="
    fi
}

# 检查权限配置
check_entitlements() {
    log_section "检查权限配置"
    
    if [ ! -d "$APP_PATH" ]; then
        log_error "应用文件不存在: $APP_PATH"
        return 1
    fi
    
    log_info "显示应用权限..."
    codesign --display --entitlements - "$APP_PATH" | plutil -p -
    
    log_info "检查沙盒配置..."
    local sandbox_enabled=$(codesign --display --entitlements - "$APP_PATH" 2>/dev/null | grep -c "com.apple.security.app-sandbox")
    
    if [ "$sandbox_enabled" -gt 0 ]; then
        log_info "应用启用了沙盒"
    else
        log_info "应用未启用沙盒"
    fi
    
    log_info "检查硬化运行时..."
    local hardened_runtime=$(codesign --display --verbose "$APP_PATH" 2>&1 | grep -c "runtime")
    
    if [ "$hardened_runtime" -gt 0 ]; then
        log_info "应用启用了硬化运行时"
    else
        log_warning "应用未启用硬化运行时"
    fi
}

# 生成验证报告
generate_report() {
    log_section "生成验证报告"
    
    local report_file="./build/signature_verification_report.txt"
    
    {
        echo "WiFi Volume Controller 签名验证报告"
        echo "生成时间: $(date)"
        echo "========================================"
        echo ""
        
        echo "1. 应用信息"
        echo "----------"
        if [ -d "$APP_PATH" ]; then
            echo "应用路径: $APP_PATH"
            echo "应用版本: $(defaults read "$APP_PATH/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo "未知")"
            echo "Bundle ID: $(defaults read "$APP_PATH/Contents/Info.plist" CFBundleIdentifier 2>/dev/null || echo "未知")"
        else
            echo "应用文件不存在"
        fi
        echo ""
        
        echo "2. 签名状态"
        echo "----------"
        if [ -d "$APP_PATH" ]; then
            codesign --verify --deep --strict "$APP_PATH" >/dev/null 2>&1
            if [ $? -eq 0 ]; then
                echo "应用签名: ✓ 有效"
            else
                echo "应用签名: ✗ 无效"
            fi
        fi
        
        if [ -f "$DMG_PATH" ]; then
            codesign --verify --deep --strict "$DMG_PATH" >/dev/null 2>&1
            if [ $? -eq 0 ]; then
                echo "DMG 签名: ✓ 有效"
            else
                echo "DMG 签名: ✗ 无效"
            fi
        fi
        echo ""
        
        echo "3. 公证状态"
        echo "----------"
        if [ -f "$DMG_PATH" ]; then
            xcrun stapler validate "$DMG_PATH" >/dev/null 2>&1
            if [ $? -eq 0 ]; then
                echo "公证状态: ✓ 已公证"
            else
                echo "公证状态: ⚠ 未公证或验证失败"
            fi
        fi
        echo ""
        
        echo "4. Gatekeeper 兼容性"
        echo "-------------------"
        if [ -d "$APP_PATH" ]; then
            spctl --assess --type execute "$APP_PATH" >/dev/null 2>&1
            if [ $? -eq 0 ]; then
                echo "应用 Gatekeeper: ✓ 通过"
            else
                echo "应用 Gatekeeper: ⚠ 未通过"
            fi
        fi
        
        if [ -f "$DMG_PATH" ]; then
            spctl --assess --type open --context context:primary-signature "$DMG_PATH" >/dev/null 2>&1
            if [ $? -eq 0 ]; then
                echo "DMG Gatekeeper: ✓ 通过"
            else
                echo "DMG Gatekeeper: ⚠ 未通过"
            fi
        fi
        
    } > "$report_file"
    
    log_info "验证报告已生成: $report_file"
    
    # 显示报告内容
    cat "$report_file"
}

# 显示帮助信息
show_help() {
    echo "WiFi Volume Controller 签名验证脚本"
    echo ""
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  -h, --help          显示此帮助信息"
    echo "  -a, --app           仅验证应用签名"
    echo "  -d, --dmg           仅验证 DMG 签名"
    echo "  -n, --notarization  仅验证公证状态"
    echo "  -g, --gatekeeper    仅验证 Gatekeeper 兼容性"
    echo "  -c, --certificate   仅检查证书有效性"
    echo "  -e, --entitlements  仅检查权限配置"
    echo "  -r, --report        生成验证报告"
    echo "  --all               执行所有验证（默认）"
}

# 主函数
main() {
    local action="all"
    
    # 解析命令行参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -a|--app)
                action="app"
                shift
                ;;
            -d|--dmg)
                action="dmg"
                shift
                ;;
            -n|--notarization)
                action="notarization"
                shift
                ;;
            -g|--gatekeeper)
                action="gatekeeper"
                shift
                ;;
            -c|--certificate)
                action="certificate"
                shift
                ;;
            -e|--entitlements)
                action="entitlements"
                shift
                ;;
            -r|--report)
                action="report"
                shift
                ;;
            --all)
                action="all"
                shift
                ;;
            *)
                log_error "未知选项: $1"
                show_help
                exit 1
                ;;
        esac
    done
    
    # 执行相应操作
    case $action in
        app)
            verify_app_signature
            ;;
        dmg)
            verify_dmg_signature
            ;;
        notarization)
            verify_notarization
            ;;
        gatekeeper)
            verify_gatekeeper
            ;;
        certificate)
            check_certificate_validity
            ;;
        entitlements)
            check_entitlements
            ;;
        report)
            generate_report
            ;;
        all)
            verify_app_signature
            echo ""
            verify_dmg_signature
            echo ""
            verify_notarization
            echo ""
            verify_gatekeeper
            echo ""
            check_certificate_validity
            echo ""
            check_entitlements
            echo ""
            generate_report
            ;;
    esac
    
    log_info "验证完成！"
}

# 运行主函数
main "$@"