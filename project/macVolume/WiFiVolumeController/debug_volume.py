#!/usr/bin/env python3
"""
音量控制诊断脚本
用于检测当前音频设备和音量控制支持情况
"""

import subprocess
import json

def run_command(cmd):
    """运行shell命令并返回结果"""
    try:
        result = subprocess.run(cmd, shell=True, capture_output=True, text=True)
        return result.stdout.strip(), result.stderr.strip(), result.returncode
    except Exception as e:
        return "", str(e), 1

def check_audio_devices():
    """检查音频设备"""
    print("=== 音频设备检测 ===")
    
    # 检查系统默认输出设备
    stdout, stderr, code = run_command("system_profiler SPAudioDataType | grep -A 10 "Default Output Device"")
    if code == 0:
        print("默认输出设备:")
        print(stdout)
    else:
        print("无法获取默认输出设备信息")
    
    # 检查音频设备列表
    stdout, stderr, code = run_command("system_profiler SPAudioDataType | grep -A 5 "Devices:"")
    if code == 0:
        print("音频设备列表:")
        print(stdout)

def check_volume_control():
    """检查音量控制支持"""
    print("\n=== 音量控制检测 ===")
    
    # 检查当前音量
    stdout, stderr, code = run_command("osascript -e 'output volume of (get volume settings)'")
    if code == 0:
        print(f"当前系统音量: {stdout}%")
    else:
        print("无法获取系统音量")
    
    # 检查音频设备能力
    stdout, stderr, code = run_command("system_profiler SPAudioDataType | grep -i "volume\|control"")
    if code == 0:
        print("音量控制支持:")
        print(stdout)

def check_audio_services():
    """检查音频服务状态"""
    print("\n=== 音频服务状态 ===")
    
    # 检查CoreAudio服务
    stdout, stderr, code = run_command("pgrep coreaudiod")
    if code == 0:
        print("CoreAudio服务运行正常")
    else:
        print("CoreAudio服务可能未运行")
    
    # 检查音频硬件
    stdout, stderr, code = run_command("system_profiler SPAudioDataType")
    if code == 0:
        lines = stdout.split('\n')
        for line in lines[:20]:  # 显示前20行
            if line.strip():
                print(line)

def check_airpods_and_special_devices():
    """检查AirPods等特殊设备"""
    print("\n=== 特殊设备检测 ===")
    
    # 检查连接的蓝牙音频设备
    stdout, stderr, code = run_command("system_profiler SPBluetoothDataType | grep -A 10 -i "audio\|headphone\|airpods"")
    if code == 0 and stdout.strip():
        print("蓝牙音频设备:")
        print(stdout)
    
    # 检查USB音频设备
    stdout, stderr, code = run_command("system_profiler SPUSBDataType | grep -A 5 -i "audio\|sound\|headphone"")
    if code == 0 and stdout.strip():
        print("USB音频设备:")
        print(stdout)

if __name__ == "__main__":
    print("WiFi音量控制器 - 音频诊断工具")
    print("=" * 50)
    
    check_audio_devices()
    check_volume_control()
    check_audio_services()
    check_airpods_and_special_devices()
    
    print("\n" + "=" * 50)
    print("诊断完成")
    print("\n常见问题解决:")
    print("1. 如果显示'当前设备不支持音量控制'，可能是:")
    print("   - 连接了AirPods等蓝牙设备")
    print("   - 使用了外接显示器音频")
    print("   - 音频驱动问题")
    print("\n2. 解决方案:")
    print("   - 尝试切换到内置扬声器")
    print("   - 检查系统偏好设置 > 声音 > 输出")
    print("   - 重启CoreAudio服务: sudo killall coreaudiod")