#!/bin/bash

echo "=== WiFi Volume Controller Project Structure Verification ==="
echo

# Check if all required files exist
required_files=(
    "WiFiVolumeController.xcodeproj/project.pbxproj"
    "WiFiVolumeController/AppDelegate.swift"
    "WiFiVolumeController/Info.plist"
    "WiFiVolumeController/WiFiVolumeController.entitlements"
    "WiFiVolumeController/Models/DataModels.swift"
    "WiFiVolumeController/Services/WiFiMonitorService.swift"
    "WiFiVolumeController/Services/VolumeControlService.swift"
    "WiFiVolumeController/Services/ConfigurationManager.swift"
    "WiFiVolumeController/Services/NotificationService.swift"
    "WiFiVolumeController/Controllers/VolumeAdjustmentController.swift"
    "WiFiVolumeController/UI/MenuBarManager.swift"
    "WiFiVolumeController/UI/ConfigurationWindowController.swift"
    "WiFiVolumeController/UI/Base.lproj/MainMenu.xib"
    "WiFiVolumeController/Utils/Logger.swift"
    "WiFiVolumeController/Resources/Assets.xcassets/Contents.json"
)

echo "Checking required files:"
all_files_exist=true
for file in "${required_files[@]}"; do
    if [ -f "$file" ]; then
        echo "✓ $file"
    else
        echo "✗ $file (MISSING)"
        all_files_exist=false
    fi
done

echo
echo "Checking directory structure:"
required_dirs=(
    "WiFiVolumeController/Models"
    "WiFiVolumeController/Services"
    "WiFiVolumeController/Controllers"
    "WiFiVolumeController/UI"
    "WiFiVolumeController/Utils"
    "WiFiVolumeController/Resources"
)

for dir in "${required_dirs[@]}"; do
    if [ -d "$dir" ]; then
        echo "✓ $dir/"
    else
        echo "✗ $dir/ (MISSING)"
        all_files_exist=false
    fi
done

echo
echo "Checking framework dependencies in project.pbxproj:"
frameworks=("CoreWLAN" "CoreAudio" "AudioToolbox" "UserNotifications")
for framework in "${frameworks[@]}"; do
    if grep -q "$framework.framework" WiFiVolumeController.xcodeproj/project.pbxproj; then
        echo "✓ $framework.framework"
    else
        echo "✗ $framework.framework (NOT CONFIGURED)"
        all_files_exist=false
    fi
done

echo
echo "Checking entitlements:"
entitlements=("com.apple.security.app-sandbox" "com.apple.security.personal-information.location" "com.apple.security.device.audio-output")
for entitlement in "${entitlements[@]}"; do
    if grep -q "$entitlement" WiFiVolumeController/WiFiVolumeController.entitlements; then
        echo "✓ $entitlement"
    else
        echo "✗ $entitlement (MISSING)"
        all_files_exist=false
    fi
done

echo
if [ "$all_files_exist" = true ]; then
    echo "🎉 Project structure verification PASSED!"
    echo "All required files, directories, frameworks, and entitlements are in place."
else
    echo "❌ Project structure verification FAILED!"
    echo "Some required components are missing."
fi

echo
echo "=== Summary ==="
echo "Project Name: WiFi Volume Controller"
echo "Target Platform: macOS 11.0+"
echo "Language: Swift 5.0"
echo "Architecture: Menu Bar Application"
echo "Key Features: WiFi monitoring, Volume control, Configuration management"