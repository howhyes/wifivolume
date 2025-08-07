#!/bin/bash

# WiFi Volume Controller DMG 创建脚本
# 用于创建美观的 DMG 安装包

set -e

# 配置变量
PROJECT_NAME="WiFi Volume Controller"
APP_NAME="WiFiVolumeController"
VERSION="1.0.0"
DMG_NAME="${APP_NAME}-v${VERSION}"
APP_PATH="./build/${APP_NAME}.xcarchive/Products/Applications/${APP_NAME}.app"
BUILD_DIR="./build"
DMG_DIR="${BUILD_DIR}/dmg"
TEMP_DMG="${BUILD_DIR}/${DMG_NAME}-temp.dmg"
FINAL_DMG="${BUILD_DIR}/${DMG_NAME}.dmg"

# DMG 配置
DMG_WINDOW_WIDTH=600
DMG_WINDOW_HEIGHT=400
DMG_ICON_SIZE=128
DMG_TEXT_SIZE=16

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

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

# 检查必要文件
check_requirements() {
    log_section "检查必要文件"
    
    if [ ! -d "$APP_PATH" ]; then
        log_error "应用文件不存在: $APP_PATH"
        log_info "请先构建应用程序"
        exit 1
    fi
    
    if ! command -v hdiutil &> /dev/null; then
        log_error "hdiutil 命令未找到"
        exit 1
    fi
    
    log_info "必要文件检查完成"
}

# 清理和准备目录
prepare_directories() {
    log_section "准备目录结构"
    
    # 清理旧文件
    rm -rf "$DMG_DIR"
    rm -f "$TEMP_DMG"
    rm -f "$FINAL_DMG"
    
    # 创建目录
    mkdir -p "$DMG_DIR"
    
    log_info "目录准备完成"
}

# 复制应用和创建链接
setup_dmg_contents() {
    log_section "设置 DMG 内容"
    
    # 复制应用
    log_info "复制应用到 DMG 目录..."
    cp -R "$APP_PATH" "$DMG_DIR/"
    
    # 创建 Applications 链接
    log_info "创建 Applications 链接..."
    ln -s /Applications "$DMG_DIR/Applications"
    
    # 复制文档文件
    log_info "复制文档文件..."
    cp README.md "$DMG_DIR/README.txt"
    cp INSTALL.md "$DMG_DIR/安装指南.txt"
    
    # 创建许可证文件（如果存在）
    if [ -f "LICENSE" ]; then
        cp LICENSE "$DMG_DIR/LICENSE.txt"
    fi
    
    log_info "DMG 内容设置完成"
}

# 创建应用图标（如果不存在）
create_app_icon() {
    log_section "处理应用图标"
    
    local icon_path="$DMG_DIR/${APP_NAME}.app/Contents/Resources/AppIcon.icns"
    
    if [ ! -f "$icon_path" ]; then
        log_warning "应用图标不存在，创建默认图标"
        
        # 创建简单的图标（需要 iconutil）
        if command -v iconutil &> /dev/null; then
            create_default_icon "$icon_path"
        else
            log_warning "iconutil 不可用，跳过图标创建"
        fi
    else
        log_info "使用现有应用图标"
    fi
}

# 创建默认图标
create_default_icon() {
    local output_path="$1"
    local iconset_dir="${BUILD_DIR}/AppIcon.iconset"
    
    mkdir -p "$iconset_dir"
    
    # 创建不同尺寸的图标（这里使用简单的方法，实际应用中应该使用专业图标）
    local sizes=(16 32 64 128 256 512 1024)
    
    for size in "${sizes[@]}"; do
        # 这里应该使用实际的图标文件，现在只是创建占位符
        log_info "创建 ${size}x${size} 图标..."
        
        # 使用 sips 创建简单的彩色图标（如果可用）
        if command -v sips &> /dev/null; then
            sips -s format png -s pixelsW $size -s pixelsH $size /System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericApplicationIcon.icns --out "${iconset_dir}/icon_${size}x${size}.png" 2>/dev/null || true
        fi
    done
    
    # 生成 icns 文件
    if [ -d "$iconset_dir" ] && [ "$(ls -A $iconset_dir)" ]; then
        iconutil -c icns "$iconset_dir" -o "$output_path"
        rm -rf "$iconset_dir"
        log_info "默认图标创建完成"
    fi
}

# 创建临时 DMG
create_temp_dmg() {
    log_section "创建临时 DMG"
    
    # 计算所需大小
    local size=$(du -sm "$DMG_DIR" | cut -f1)
    local dmg_size=$((size + 50))  # 添加 50MB 缓冲
    
    log_info "创建 ${dmg_size}MB 的临时 DMG..."
    
    hdiutil create -srcfolder "$DMG_DIR" \
                   -volname "$PROJECT_NAME" \
                   -fs HFS+ \
                   -fsargs "-c c=64,a=16,e=16" \
                   -format UDRW \
                   -size ${dmg_size}m \
                   "$TEMP_DMG"
    
    log_info "临时 DMG 创建完成"
}

# 自定义 DMG 外观
customize_dmg_appearance() {
    log_section "自定义 DMG 外观"
    
    # 挂载临时 DMG
    log_info "挂载临时 DMG..."
    local mount_point=$(hdiutil attach -readwrite -noverify -noautoopen "$TEMP_DMG" | grep -E '^/dev/' | sed 1q | awk '{print $3}')
    
    if [ -z "$mount_point" ]; then
        log_error "无法挂载临时 DMG"
        return 1
    fi
    
    log_info "DMG 挂载点: $mount_point"
    
    # 设置窗口属性
    log_info "配置 Finder 窗口属性..."
    
    # 创建 AppleScript 来设置窗口外观
    cat > "${BUILD_DIR}/dmg_setup.applescript" << EOF
tell application "Finder"
    tell disk "$PROJECT_NAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {100, 100, $((100 + DMG_WINDOW_WIDTH)), $((100 + DMG_WINDOW_HEIGHT))}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to $DMG_ICON_SIZE
        set text size of viewOptions to $DMG_TEXT_SIZE
        
        -- 设置图标位置
        set position of item "${APP_NAME}.app" of container window to {150, 200}
        set position of item "Applications" of container window to {450, 200}
        
        -- 如果有文档文件，设置其位置
        try
            set position of item "README.txt" of container window to {300, 350}
        end try
        
        -- 设置背景（如果有背景图片）
        try
            set background picture of viewOptions to file ".background:background.png"
        end try
        
        -- 更新窗口
        update without registering applications
        delay 2
        close
    end tell
end tell
EOF
    
    # 执行 AppleScript
    osascript "${BUILD_DIR}/dmg_setup.applescript" || log_warning "AppleScript 执行失败，使用默认外观"
    
    # 清理
    rm -f "${BUILD_DIR}/dmg_setup.applescript"
    
    # 同步并卸载
    log_info "同步并卸载 DMG..."
    sync
    hdiutil detach "$mount_point"
    
    log_info "DMG 外观自定义完成"
}

# 创建最终 DMG
create_final_dmg() {
    log_section "创建最终 DMG"
    
    log_info "压缩并创建最终 DMG..."
    
    hdiutil convert "$TEMP_DMG" \
                    -format UDZO \
                    -imagekey zlib-level=9 \
                    -o "$FINAL_DMG"
    
    # 清理临时文件
    rm -f "$TEMP_DMG"
    rm -rf "$DMG_DIR"
    
    log_info "最终 DMG 创建完成: $FINAL_DMG"
}

# 验证 DMG
verify_dmg() {
    log_section "验证 DMG"
    
    log_info "验证 DMG 完整性..."
    hdiutil verify "$FINAL_DMG"
    
    if [ $? -eq 0 ]; then
        log_info "✓ DMG 验证成功"
    else
        log_error "✗ DMG 验证失败"
        return 1
    fi
    
    # 显示 DMG 信息
    log_info "DMG 信息:"
    hdiutil imageinfo "$FINAL_DMG" | grep -E "(Format|Size|Checksum)"
    
    # 显示文件大小
    local file_size=$(ls -lh "$FINAL_DMG" | awk '{print $5}')
    log_info "文件大小: $file_size"
}

# 显示帮助信息
show_help() {
    echo "WiFi Volume Controller DMG 创建脚本"
    echo ""
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  -h, --help          显示此帮助信息"
    echo "  -v, --version VER   设置版本号（默认: $VERSION）"
    echo "  -n, --name NAME     设置 DMG 名称（默认: $DMG_NAME）"
    echo "  -s, --size SIZE     设置图标大小（默认: $DMG_ICON_SIZE）"
    echo "  --no-customize      跳过外观自定义"
    echo "  --clean             仅清理构建文件"
    echo ""
    echo "示例:"
    echo "  $0                  # 创建默认 DMG"
    echo "  $0 -v 1.1.0         # 创建版本 1.1.0 的 DMG"
    echo "  $0 --no-customize   # 创建不自定义外观的 DMG"
}

# 主函数
main() {
    local customize=true
    local clean_only=false
    
    # 解析命令行参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -v|--version)
                VERSION="$2"
                DMG_NAME="${APP_NAME}-v${VERSION}"
                TEMP_DMG="${BUILD_DIR}/${DMG_NAME}-temp.dmg"
                FINAL_DMG="${BUILD_DIR}/${DMG_NAME}.dmg"
                shift 2
                ;;
            -n|--name)
                DMG_NAME="$2"
                TEMP_DMG="${BUILD_DIR}/${DMG_NAME}-temp.dmg"
                FINAL_DMG="${BUILD_DIR}/${DMG_NAME}.dmg"
                shift 2
                ;;
            -s|--size)
                DMG_ICON_SIZE="$2"
                shift 2
                ;;
            --no-customize)
                customize=false
                shift
                ;;
            --clean)
                clean_only=true
                shift
                ;;
            *)
                log_error "未知选项: $1"
                show_help
                exit 1
                ;;
        esac
    done
    
    # 如果只是清理
    if [ "$clean_only" = true ]; then
        log_info "清理构建文件..."
        rm -rf "$DMG_DIR"
        rm -f "$TEMP_DMG"
        rm -f "$FINAL_DMG"
        log_info "清理完成"
        exit 0
    fi
    
    # 执行 DMG 创建流程
    log_info "开始创建 DMG: $DMG_NAME"
    
    check_requirements
    prepare_directories
    setup_dmg_contents
    create_app_icon
    create_temp_dmg
    
    if [ "$customize" = true ]; then
        customize_dmg_appearance
    else
        log_info "跳过外观自定义"
    fi
    
    create_final_dmg
    verify_dmg
    
    log_info "DMG 创建完成！"
    log_info "输出文件: $FINAL_DMG"
    
    # 显示下一步操作建议
    echo ""
    log_info "下一步操作:"
    echo "  1. 测试 DMG: open '$FINAL_DMG'"
    echo "  2. 签名 DMG: codesign --sign 'Developer ID Application' '$FINAL_DMG'"
    echo "  3. 公证 DMG: xcrun notarytool submit '$FINAL_DMG' ..."
    echo "  4. 分发 DMG: 上传到发布平台"
}

# 运行主函数
main "$@"