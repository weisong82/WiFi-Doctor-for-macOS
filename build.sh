#!/bin/bash
# WiFi Doctor 编译脚本
cd "$(dirname "$0")"
echo "🔨 正在编译 WiFi Doctor..."
swiftc main.swift \
    -framework CoreWLAN \
    -framework Foundation \
    -o wifi-doctor

if [ $? -eq 0 ]; then
    echo "✅ 编译成功！"
    echo ""
    echo "运行方式："
    echo "  ./wifi-doctor          完整诊断"
    echo "  ./wifi-doctor -s        仅扫描 AP"
    echo "  ./wifi-doctor -c        仅频道分析"
    echo "  ./wifi-doctor -i        仅当前连接信息"
    echo ""
    echo "⚠️  注意: macOS 要求授予定位权限才能扫描 WiFi"
    echo "   系统偏好设置 → 隐私与安全性 → 定位服务 → 对终端/App 授权"
    echo ""
    read -p "是否立即运行？[Y/n] " choice
    case "$choice" in
        n|N) exit 0 ;;
        *) ./wifi-doctor ;;
    esac
else
    echo "❌ 编译失败"
    exit 1
fi
