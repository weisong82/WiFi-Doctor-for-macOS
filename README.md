# 🛜 WiFi Doctor for macOS

macOS 无线网络诊断命令行工具，基于 Swift + CoreWLAN 框架。

## 功能

| 功能 | 说明 |
|------|------|
| 📡 当前连接 | SSID、BSSID、频道、频段、带宽、RSSI、信噪比、PHY模式、安全模式 |
| 🔍 AP 扫描 | 扫描周围所有 WiFi，显示信号强度、频道、安全类型 |
| 📊 频道分析 | 2.4GHz/5GHz 频道分布可视化，拥堵排名 |
| ✅ 频道推荐 | 推荐最佳频道（2.4G: 1/6/11，5G: 常用频道） |
| 📈 信号摘要 | 信号等级分布、安全分布、频段分布 |

## 编译

```bash
cd wifi-doctor
swiftc main.swift -framework CoreWLAN -framework Foundation -o wifi-doctor
```

或使用构建脚本：

```bash
./build.sh
```

## 使用

```bash
./wifi-doctor          # 完整诊断
./wifi-doctor -i       # 仅当前连接信息
./wifi-doctor -s       # 仅扫描 AP
./wifi-doctor -c       # 仅频道分析
./wifi-doctor -h       # 显示帮助
```

## ⚠️ 重要：定位权限

macOS 要求**授予定位权限**才能获取完整的 WiFi 信息：

1. **系统设置 → 隐私与安全性 → 定位服务** → 开启
2. 对运行此程序的终端应用（Terminal / iTerm2 等）授权定位
3. 首次运行时会弹出授权提示，请选择"允许"

**未授权定位的影响：**
- SSID / BSSID 将显示为空（隐藏SSID）
- 部分安全类型可能无法识别

## 系统要求

- macOS 12.0+
- Xcode Command Line Tools
- WiFi 网卡

## 技术栈

- **语言**: Swift 6.0
- **框架**: CoreWLAN（macOS 原生 WiFi 框架）
- **零依赖**: 纯原生实现，无需第三方库
