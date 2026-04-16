import Foundation
import CoreWLAN

// MARK: - 数据模型

struct WiFiAP {
    let ssid: String
    let bssid: String
    let channel: Int
    let band: String
    let rssi: Int
    let noise: Int
    let snr: Int
    let security: String
    let channelWidth: String
}

// MARK: - 颜色输出

struct Color {
    static let reset = "\u{001B}[0m"
    static let bold = "\u{001B}[1m"
    static let dim = "\u{001B}[2m"
    static let red = "\u{001B}[31m"
    static let green = "\u{001B}[32m"
    static let yellow = "\u{001B}[33m"
    static let blue = "\u{001B}[34m"
    static let magenta = "\u{001B}[35m"
    static let cyan = "\u{001B}[36m"
    static let white = "\u{001B}[37m"
}

// MARK: - WiFi 扫描器

class WiFiScanner {
    private let client = CWWiFiClient.shared()
    private var interfaces: [CWInterface] = []

    func initialize() -> Bool {
        guard let ifaces = client.interfaces(), !ifaces.isEmpty else {
            print("\(Color.red)❌ 未检测到 WiFi 接口，请确认 WiFi 已开启\(Color.reset)")
            return false
        }
        interfaces = ifaces
        return true
    }

    // 当前连接信息
    func showCurrentConnection() {
        print("\n\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")
        print("\(Color.bold)  📡 当前 WiFi 连接信息\(Color.reset)")
        print("\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")

        for iface in interfaces {
            let name = iface.interfaceName ?? "未知"
            print("\n  \(Color.cyan)接口:\(Color.reset) \(name)")

            if let ssid = iface.ssid() {
                print("  \(Color.cyan)SSID:\(Color.reset) \(ssid)")
            } else {
                print("  \(Color.yellow)SSID: 未连接\(Color.reset)")
            }

            if let bssid = iface.bssid() {
                print("  \(Color.cyan)BSSID:\(Color.reset) \(bssid)")
            }

            if let channel = iface.wlanChannel() {
                print("  \(Color.cyan)频道:\(Color.reset) \(channel.channelNumber)")
                print("  \(Color.cyan)频段:\(Color.reset) \(channelBandName(channel.channelBand))")
                print("  \(Color.cyan)带宽:\(Color.reset) \(channelWidthName(channel.channelWidth))")
            }

            let rssi = iface.rssiValue()
            let noise = iface.noiseMeasurement()
            print("  \(Color.cyan)RSSI:\(Color.reset) \(rssi) dBm")
            print("  \(Color.cyan)噪声:\(Color.reset) \(noise) dBm")
            let snr = rssi - noise
            print("  \(Color.cyan)信噪比:\(Color.reset) \(snr) dB  \(snrLabel(snr))")

            let phyMode = iface.activePHYMode()
            print("  \(Color.cyan)PHY 模式:\(Color.reset) \(phyModeName(phyMode))")

            print("  \(Color.cyan)传输速率:\(Color.reset) \(String(format: "%.1f", iface.transmitRate())) Mbps")

            let security = iface.security()
            print("  \(Color.cyan)安全模式:\(Color.reset) \(securityName(security))")

            if let countryCode = iface.countryCode() {
                print("  \(Color.cyan)国家代码:\(Color.reset) \(countryCode)")
            }
        }
    }

    // 扫描周围 AP
    func scanNetworks() -> [WiFiAP] {
        print("\n\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")
        print("\(Color.bold)  🔍 正在扫描周围 WiFi 网络...\(Color.reset)")
        print("\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")

        var allAPs: [WiFiAP] = []

        for iface in interfaces {
            do {
                let networks = try iface.scanForNetworks(withSSID: nil)
                for network in networks {
                    let channel = network.wlanChannel
                    let channelNum = channel?.channelNumber ?? 0
                    let band = channelBandName(channel?.channelBand ?? .band2GHz)
                    let width = channelWidthName(channel?.channelWidth ?? .width20MHz)
                    let rssi = network.rssiValue
                    let noise = network.noiseMeasurement
                    let snr = rssi - noise

                    // 通过 KVC 获取 securityType（SDK 头文件未暴露但运行时存在）
                    let sec: CWSecurity = {
                        let selector = NSSelectorFromString("securityType")
                        if network.responds(to: selector),
                           let val = network.value(forKey: "securityType"),
                           let rawVal = (val as? NSNumber)?.intValue,
                           let s = CWSecurity(rawValue: rawVal) {
                            return s
                        }
                        return .unknown
                    }()

                    let ap = WiFiAP(
                        ssid: network.ssid ?? "(隐藏SSID)",
                        bssid: network.bssid ?? "未知",
                        channel: channelNum,
                        band: band,
                        rssi: rssi,
                        noise: noise,
                        snr: snr,
                        security: securityName(sec),
                        channelWidth: width
                    )
                    allAPs.append(ap)
                }
            } catch {
                print("  \(Color.red)扫描失败: \(error.localizedDescription)\(Color.reset)")
            }
        }

        allAPs.sort { $0.rssi > $1.rssi }
        return allAPs
    }

    // 展示扫描结果
    func displayAPs(_ aps: [WiFiAP]) {
        print("\n\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")
        print("\(Color.bold)  📋 扫描结果 — 共发现 \(aps.count) 个 AP\(Color.reset)")
        print("\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")

        // 表头
        let headerSSID = "SSID".padding(toLength: 24, withPad: " ", startingAt: 0)
        let headerBSSID = "BSSID".padding(toLength: 18, withPad: " ", startingAt: 0)
        let headerCH = "CH".padding(toLength: 5, withPad: " ", startingAt: 0)
        let headerBand = "频段".padding(toLength: 6, withPad: " ", startingAt: 0)
        let headerWidth = "带宽".padding(toLength: 6, withPad: " ", startingAt: 0)
        let headerRSSI = "RSSI".padding(toLength: 8, withPad: " ", startingAt: 0)
        let headerSNR = "SNR".padding(toLength: 6, withPad: " ", startingAt: 0)
        let headerSec = "安全".padding(toLength: 12, withPad: " ", startingAt: 0)
        print("\n  \(Color.bold)\(headerSSID)\(headerBSSID)\(headerCH)\(headerBand)\(headerWidth)\(headerRSSI)\(headerSNR)  信号  \(headerSec)\(Color.reset)")
        print("  \(String(repeating: "─", count: 105))")

        for ap in aps {
            let rssiColor = rssiColorValue(ap.rssi)
            let signalBar = signalBars(ap.rssi)

            let ssidDisplay = ap.ssid.count > 22 ? String(ap.ssid.prefix(22)) + ".." : ap.ssid
            let ssidPadded = ssidDisplay.padding(toLength: 24, withPad: " ", startingAt: 0)
            let bssidPadded = ap.bssid.padding(toLength: 18, withPad: " ", startingAt: 0)
            let chPadded = String(ap.channel).padding(toLength: 5, withPad: " ", startingAt: 0)
            let bandPadded = ap.band.padding(toLength: 6, withPad: " ", startingAt: 0)
            let widthPadded = ap.channelWidth.padding(toLength: 6, withPad: " ", startingAt: 0)
            let rssiPadded = "\(ap.rssi)dBm".padding(toLength: 8, withPad: " ", startingAt: 0)
            let snrPadded = "\(ap.snr)dB".padding(toLength: 6, withPad: " ", startingAt: 0)
            let secPadded = ap.security.padding(toLength: 12, withPad: " ", startingAt: 0)

            print("  \(ssidPadded)\(bssidPadded)\(chPadded)\(bandPadded)\(widthPadded)\(rssiColor)\(rssiPadded)\(snrPadded)\(Color.reset) \(signalBar)  \(secPadded)")
        }
    }

    // 频道分布分析
    func channelAnalysis(_ aps: [WiFiAP]) {
        print("\n\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")
        print("\(Color.bold)  📊 频道分布分析\(Color.reset)")
        print("\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")

        let aps24 = aps.filter { $0.band == "2.4G" }
        let aps5 = aps.filter { $0.band == "5G" }

        if !aps24.isEmpty {
            print("\n  \(Color.cyan)── 2.4GHz 频道分布 ──\(Color.reset)")
            let ch24Counts = Dictionary(grouping: aps24, by: { $0.channel })
                .mapValues { $0.count }
            let maxCount24 = ch24Counts.values.max() ?? 1
            let scale24 = max(1, Double(maxCount24) / 20.0)
            for ch in 1...14 {
                let count = ch24Counts[ch] ?? 0
                let barLen = Int(Double(count) / scale24)
                let bar = String(repeating: "▓", count: max(barLen, count > 0 ? 1 : 0))
                let barColor = count == 0 ? Color.dim : count <= 2 ? Color.green : count <= 5 ? Color.yellow : Color.red
                let chPadded = String(format: "%3d", ch)
                let countStr = count > 0 ? "(\(count))" : ""
                print("  CH\(chPadded) \(barColor)\(bar)\(Color.reset) \(countStr)")
            }
        }

        if !aps5.isEmpty {
            print("\n  \(Color.cyan)── 5GHz 频道分布 ──\(Color.reset)")
            let ch5Counts = Dictionary(grouping: aps5, by: { $0.channel })
                .mapValues { $0.count }
            let ch5All = [36, 40, 44, 48, 52, 56, 60, 64, 100, 104, 108, 112, 116, 120, 124, 128, 132, 136, 140, 144, 149, 153, 157, 161, 165]
            let activeChannels = ch5All.filter { (ch5Counts[$0] ?? 0) > 0 }
            if !activeChannels.isEmpty {
                let maxCount5 = ch5Counts.values.max() ?? 1
                let scale5 = max(1, Double(maxCount5) / 20.0)
                for ch in activeChannels.sorted() {
                    let count = ch5Counts[ch] ?? 0
                    let barLen = Int(Double(count) / scale5)
                    let bar = String(repeating: "▓", count: max(barLen, 1))
                    let barColor = count <= 2 ? Color.green : count <= 5 ? Color.yellow : Color.red
                    let chPadded = String(format: "%3d", ch)
                    print("  CH\(chPadded) \(barColor)\(bar)\(Color.reset) (\(count))")
                }
            }
        }

        // 频道拥堵排名
        print("\n  \(Color.cyan)── 频道拥堵排名 ──\(Color.reset)")
        let channelCounts = Dictionary(grouping: aps, by: { $0.channel })
            .mapValues { $0.count }
            .sorted { $0.value > $1.value }

        let hCh = "频道".padding(toLength: 8, withPad: " ", startingAt: 0)
        let hCount = "AP数".padding(toLength: 8, withPad: " ", startingAt: 0)
        let hCong = "拥堵度".padding(toLength: 8, withPad: " ", startingAt: 0)
        print("  \(Color.bold)\(hCh)\(hCount)\(hCong)可视化\(Color.reset)")
        print("  \(String(repeating: "─", count: 55))")

        for (ch, count) in channelCounts.prefix(15) {
            let congestionLevel = count <= 2 ? "🟢 低" : count <= 5 ? "🟡 中" : "🔴 高"
            let bar = String(repeating: "█", count: min(count, 30))
            let barColor = count <= 2 ? Color.green : count <= 5 ? Color.yellow : Color.red
            let chPadded = String(ch).padding(toLength: 8, withPad: " ", startingAt: 0)
            let countPadded = String(count).padding(toLength: 8, withPad: " ", startingAt: 0)
            print("  \(chPadded)\(countPadded)\(congestionLevel)   \(barColor)\(bar)\(Color.reset)")
        }

        // 推荐频道
        recommendChannels(aps)
    }

    private func recommendChannels(_ aps: [WiFiAP]) {
        print("\n  \(Color.cyan)── 推荐频道 ──\(Color.reset)")

        let aps24 = aps.filter { $0.band == "2.4G" }
        let aps5 = aps.filter { $0.band == "5G" }

        // 2.4GHz 推荐不重叠频道 1, 6, 11
        let ch24Counts = Dictionary(grouping: aps24, by: { $0.channel })
            .mapValues { $0.count }
        let nonOverlap24 = [1, 6, 11]
        let best24 = nonOverlap24.min(by: { (ch24Counts[$0] ?? 0) < (ch24Counts[$1] ?? 0) })!

        print("\n  2.4GHz 不重叠频道（1/6/11）对比:")
        for ch in nonOverlap24 {
            let count = ch24Counts[ch] ?? 0
            let marker = ch == best24 ? " ✅ 推荐" : ""
            let congestion = count == 0 ? "\(Color.green)空闲\(Color.reset)" : "\(Color.yellow)\(count)个AP\(Color.reset)"
            print("    频道 \(ch): \(congestion)\(marker)")
        }

        // 5GHz 推荐
        let ch5Counts = Dictionary(grouping: aps5, by: { $0.channel })
            .mapValues { $0.count }
        let preferred5 = [36, 40, 44, 48, 149, 153, 157, 161]
        let best5 = preferred5.min(by: { (ch5Counts[$0] ?? 0) < (ch5Counts[$1] ?? 0) })

        if let best = best5 {
            print("\n  5GHz 常用频道对比:")
            for ch in preferred5 {
                let count = ch5Counts[ch] ?? 0
                let marker = ch == best ? " ✅ 推荐" : ""
                let congestion = count == 0 ? "\(Color.green)空闲\(Color.reset)" : "\(Color.yellow)\(count)个AP\(Color.reset)"
                print("    频道 \(ch): \(congestion)\(marker)")
            }
        } else {
            print("\n  5GHz: 未检测到 5GHz AP")
        }
    }

    // 信号质量摘要
    func signalQualitySummary(_ aps: [WiFiAP]) {
        print("\n\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")
        print("\(Color.bold)  📈 信号质量摘要\(Color.reset)")
        print("\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")

        let excellent = aps.filter { $0.rssi >= -50 }.count
        let good = aps.filter { $0.rssi >= -60 && $0.rssi < -50 }.count
        let fair = aps.filter { $0.rssi >= -70 && $0.rssi < -60 }.count
        let weak = aps.filter { $0.rssi < -70 }.count

        let total = aps.count
        if total == 0 { return }

        print("\n  信号等级分布:")
        print("  🟢 优秀 (≥-50dBm):  \(excellent) 个  \(String(repeating: "█", count: Int(Double(excellent)/Double(total)*30)))")
        print("  🟡 良好 (-50~-60):  \(good) 个  \(String(repeating: "█", count: Int(Double(good)/Double(total)*30)))")
        print("  🟠 一般 (-60~-70):  \(fair) 个  \(String(repeating: "█", count: Int(Double(fair)/Double(total)*30)))")
        print("  🔴 较弱 (<-70dBm):  \(weak) 个  \(String(repeating: "█", count: Int(Double(weak)/Double(total)*30)))")

        let openCount = aps.filter { $0.security == "OPEN" }.count
        let wepCount = aps.filter { $0.security == "WEP" }.count
        let secureCount = total - openCount - wepCount

        print("\n  安全分布:")
        print("  🔒 加密:     \(secureCount) 个")
        print("  🔓 开放:     \(openCount) 个")
        if wepCount > 0 {
            print("  ⚠️  WEP(不安全): \(wepCount) 个")
        }

        let band24 = aps.filter { $0.band == "2.4G" }.count
        let band5 = aps.filter { $0.band == "5G" }.count

        print("\n  频段分布:")
        print("  2.4GHz: \(band24) 个")
        print("  5GHz:   \(band5) 个")
    }
}

// MARK: - 辅助函数

func channelBandName(_ band: CWChannelBand) -> String {
    switch band {
    case .band2GHz: return "2.4G"
    case .band5GHz: return "5G"
    case .band6GHz: return "6G"
    case .bandUnknown: return "未知"
    default: return "未知"
    }
}

func channelWidthName(_ width: CWChannelWidth) -> String {
    switch width {
    case .width20MHz: return "20M"
    case .width40MHz: return "40M"
    case .width80MHz: return "80M"
    case .width160MHz: return "160M"
    case .widthUnknown: return "未知"
    default: return "未知"
    }
}

func securityName(_ security: CWSecurity) -> String {
    switch security {
    case .none: return "OPEN"
    case .WEP: return "WEP"
    case .wpaPersonal: return "WPA"
    case .wpaPersonalMixed: return "WPA-Mix"
    case .wpa2Personal: return "WPA2"
    case .personal: return "WPA2/3"
    case .dynamicWEP: return "D-WEP"
    case .wpaEnterprise: return "WPA-E"
    case .wpaEnterpriseMixed: return "WPA-E-Mix"
    case .wpa2Enterprise: return "WPA2-E"
    case .enterprise: return "WPA2/3-E"
    case .wpa3Personal: return "WPA3"
    case .wpa3Enterprise: return "WPA3-E"
    case .wpa3Transition: return "WPA3-T"
    case .OWE: return "OWE"
    case .oweTransition: return "OWE-T"
    case .unknown: return "未知"
    default: return "Sec(\(security.rawValue))"
    }
}

func phyModeName(_ mode: CWPHYMode) -> String {
    switch mode {
    case .mode11a: return "802.11a"
    case .mode11b: return "802.11b"
    case .mode11g: return "802.11g"
    case .mode11n: return "802.11n"
    case .mode11ac: return "802.11ac"
    case .mode11ax: return "802.11ax"
    case .modeNone: return "未连接"
    default: return "未知"
    }
}

func rssiColorValue(_ rssi: Int) -> String {
    if rssi >= -50 { return Color.green }
    if rssi >= -60 { return Color.cyan }
    if rssi >= -70 { return Color.yellow }
    return Color.red
}

func snrLabel(_ snr: Int) -> String {
    if snr >= 40 { return "🟢 优秀" }
    if snr >= 25 { return "🟡 良好" }
    if snr >= 15 { return "🟠 一般" }
    return "🔴 较差"
}

func signalBars(_ rssi: Int) -> String {
    if rssi >= -50 { return "████" }
    if rssi >= -60 { return "███░" }
    if rssi >= -70 { return "██░░" }
    return "█░░░"
}

// MARK: - 主程序

func printBanner() {
    print("\(Color.bold)\(Color.cyan)")
    print("  ╔═══════════════════════════════════════════════════╗")
    print("  ║          🛜  WiFi Doctor for macOS                ║")
    print("  ║          无线网络诊断工具 v1.0                     ║")
    print("  ╚═══════════════════════════════════════════════════╝")
    print("\(Color.reset)")
    print("  时间: \(DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .medium))")
}

func printHelp() {
    print("")
    print("  \(Color.bold)用法:\(Color.reset)")
    print("    wifi-doctor          运行完整诊断")
    print("    wifi-doctor -s        仅扫描 AP")
    print("    wifi-doctor -c        仅频道分析")
    print("    wifi-doctor -i        仅当前连接信息")
    print("    wifi-doctor -h        显示帮助")
    print("")
}

// MARK: - 入口

let scanner = WiFiScanner()

let args = CommandLine.arguments.dropFirst()
var mode = "full"

if args.contains("-h") || args.contains("--help") {
    printBanner()
    printHelp()
    exit(0)
}
if args.contains("-s") || args.contains("--scan") { mode = "scan" }
if args.contains("-c") || args.contains("--channel") { mode = "channel" }
if args.contains("-i") || args.contains("--info") { mode = "info" }

printBanner()

guard scanner.initialize() else {
    exit(1)
}

if mode == "info" || mode == "full" {
    scanner.showCurrentConnection()
}

var aps: [WiFiAP] = []

if mode == "scan" || mode == "full" {
    aps = scanner.scanNetworks()
    if aps.isEmpty {
        print("\n  \(Color.yellow)⚠️ 未扫描到任何 WiFi 网络\(Color.reset)")
        print("  提示: 请确认 WiFi 已开启，且已授予定位权限")
    } else {
        scanner.displayAPs(aps)
    }
}

if mode == "channel" || mode == "full" {
    if aps.isEmpty {
        aps = scanner.scanNetworks()
    }
    if !aps.isEmpty {
        scanner.channelAnalysis(aps)
    }
}

if mode == "full" && !aps.isEmpty {
    scanner.signalQualitySummary(aps)
}

print("\n\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)")
print("  \(Color.green)✅ 诊断完成\(Color.reset)")
print("\(Color.bold)═══════════════════════════════════════════════════════\(Color.reset)\n")
