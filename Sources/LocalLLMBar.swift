// SPDX-License-Identifier: Apache-2.0
//
// LocalLLMBar - Lightweight native macOS menu bar controller & monitor for llama-server.

import AppKit
import Combine
import Darwin
import Foundation
import IOKit
import SwiftUI

enum AppLanguage: String, Sendable {
    case zh
    case en

    static func initial() -> AppLanguage {
        if let saved = UserDefaults.standard.string(forKey: "LocalLLMBar.language"),
           let lang = AppLanguage(rawValue: saved) {
            return lang
        }
        let sys = Locale.preferredLanguages.first ?? "en"
        return sys.hasPrefix("zh") ? .zh : .en
    }

    var toggled: AppLanguage { self == .zh ? .en : .zh }
    var switchButtonTitle: String { self == .zh ? "EN" : "中文" }
}

struct L10n {
    let lang: AppLanguage
    private func t(_ zh: String, _ en: String) -> String { lang == .zh ? zh : en }

    var stateStopped: String { t("已停止（未占内存）", "Stopped (0 RAM)") }
    var stateLoading: String { t("正在加载模型...", "Loading model...") }
    var stateReady: String { t("就绪待命", "Ready") }
    var stateGenerating: String { t("正在推理生成", "Generating...") }
    func stateError(_ msg: String) -> String { t("异常：\(msg)", "Error: \(msg)") }

    var barOff: String { t(" LLM 关", " LLM Off") }
    func barLoading(_ pct: Int) -> String { t(" 加载中 \(pct)%", " Load \(pct)%") }
    func barGenerating(_ pct: Int) -> String { t(" 推理中 · \(pct)%", " Gen · \(pct)%") }
    var barError: String { t(" LLM 异常", " LLM Err") }

    var btnStart: String { t("启动本地模型", "Start Model") }
    var btnStop: String { t("停止并释放内存", "Stop & Free RAM") }
    var secResources: String { t("资源占用", "Resources") }
    var lblSysRAM: String { t("整机内存", "System RAM") }
    var lblRSS: String { t("推理 RSS", "Server RSS") }
    var lblDiskRead: String { t("磁盘读", "Disk R") }
    var lblDiskWrite: String { t("写", "W") }

    var secTokenSpeed: String { t("Token 速度", "Token Speed") }
    var lblLiveGen: String { t("实时生成", "Live Gen") }
    var lblLastGen: String { t("最近生成", "Last Gen") }
    var lblPrefill: String { t("提示词预填充", "Prompt Prefill") }
    func lblLastTokens(_ n: Int) -> String { t("上轮 \(n) tok", "Last \(n) tok") }

    var secRunMode: String { t("运行模式", "Runtime Mode") }
    var btnCopyURL: String { t("复制接口", "Copy URL") }
    var btnEditConfig: String { t("编辑配置", "Config") }
    var btnViewLog: String { t("查看日志", "Logs") }
    var btnQuit: String { t("退出状态栏", "Quit") }

    func menuOpenClient(_ name: String) -> String { t("打开 \(name)", "Open \(name)") }
    var menuCopyURL: String { t("复制接口地址", "Copy Endpoint URL") }
    var menuEditConfig: String { t("编辑配置文件", "Edit Config File") }
    var menuReloadConfig: String { t("重载配置", "Reload Config") }
    var menuViewLog: String { t("查看运行日志", "View Server Log") }
    var menuSwitchLang: String { t("Switch to English", "切换到中文") }

    var tagFitOn: String { t("-fit on 自动显存", "-fit on Auto VRAM") }
    func tagCtx(_ k: Int) -> String { t("\(k)K 上下文", "\(k)K Context") }
    var tagJinja: String { t("--jinja 工具调用", "--jinja Tools") }
    var tagVision: String { t("Vision 看图", "Vision") }

    func toastLoading(_ name: String) -> String { t("正在加载 \(name)...", "Loading \(name)...") }
    var toastStopped: String { t("已停止服务并释放内存", "Stopped & freed memory") }
    func toastOpened(_ name: String) -> String { t("已打开 \(name)", "Opened \(name)") }
    func toastCopied(_ url: String) -> String { t("已复制接口地址 \(url)", "Copied \(url)") }
    var toastReloaded: String { t("已重新加载配置", "Config reloaded") }
    func toastLoRA(_ name: String, enabled: Bool) -> String {
        enabled
            ? t("已开启 \(name)，重启模型后生效", "Enabled \(name) (restart model to apply)")
            : t("已关闭 \(name)，重启模型后生效", "Disabled \(name) (restart model to apply)")
    }
    var errNoLlama: String { t("未找到 llama-server（请先 brew install llama.cpp）", "llama-server not found (run: brew install llama.cpp)") }
    var errNoModel: String { t("未找到模型文件，请检查 config.json", "Model file not found — check config.json") }
    func errLaunch(_ msg: String) -> String { t("启动失败: \(msg)", "Launch failed: \(msg)") }
}

struct AppConfig: Codable, Sendable {
    var llamaServerBin: String?
    var modelPath: String
    var modelAlias: String
    var modelDisplay: String
    var mmprojPath: String?
    var loraPath: String?
    var loraLabel: String?
    var host: String
    var port: Int
    var contextSize: Int
    var kvCacheType: String
    var fitTargetMiB: Int
    var flashAttention: Bool
    var enableJinja: Bool
    var clientAppName: String
    var logPath: String?

    static func expandTilde(_ path: String) -> String {
        (path as NSString).expandingTildeInPath
    }

    static var configURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/local-llm-bar/config.json")
    }

    static func defaultTemplate() -> AppConfig {
        AppConfig(
            llamaServerBin: nil,
            modelPath: "~/models/your-model.gguf",
            modelAlias: "local-llm",
            modelDisplay: "Local GGUF Model",
            mmprojPath: nil,
            loraPath: nil,
            loraLabel: "LoRA",
            host: "127.0.0.1",
            port: 1234,
            contextSize: 32768,
            kvCacheType: "q4_0",
            fitTargetMiB: 2048,
            flashAttention: true,
            enableJinja: true,
            clientAppName: "OpenCode",
            logPath: "~/.local/share/local-llm/llama-server.log"
        )
    }

    static func loadOrCreate() -> AppConfig {
        let url = configURL
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(AppConfig.self, from: data) {
            return decoded
        }
        let template = defaultTemplate()
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(template) {
            try? data.write(to: url)
        }
        return template
    }

    func resolvedLlamaServerBin() -> String? {
        if let custom = llamaServerBin, !custom.isEmpty {
            let expanded = Self.expandTilde(custom)
            if FileManager.default.isExecutableFile(atPath: expanded) {
                return expanded
            }
        }
        let candidates = [
            "/opt/homebrew/bin/llama-server",
            "/usr/local/bin/llama-server",
            "/usr/bin/llama-server",
        ]
        for c in candidates where FileManager.default.isExecutableFile(atPath: c) {
            return c
        }
        return nil
    }

    var resolvedModelPath: String { Self.expandTilde(modelPath) }
    var resolvedMMProjPath: String? {
        guard let p = mmprojPath, !p.isEmpty else { return nil }
        return Self.expandTilde(p)
    }
    var resolvedLoRAPath: String? {
        guard let p = loraPath, !p.isEmpty else { return nil }
        return Self.expandTilde(p)
    }
    var resolvedLogPath: String {
        Self.expandTilde(logPath ?? "~/.local/share/local-llm/llama-server.log")
    }
    var baseURL: String { "http://\(host):\(port)" }
    var endpointV1: String { "\(baseURL)/v1" }
}

enum ServerState: Equatable {
    case stopped
    case loading
    case ready
    case generating
    case error(String)

    func label(_ l10n: L10n) -> String {
        switch self {
        case .stopped: return l10n.stateStopped
        case .loading: return l10n.stateLoading
        case .ready: return l10n.stateReady
        case .generating: return l10n.stateGenerating
        case .error(let msg): return l10n.stateError(msg)
        }
    }

    var dotColor: Color {
        switch self {
        case .stopped: return .secondary
        case .loading: return .orange
        case .ready: return .green
        case .generating: return .blue
        case .error: return .red
        }
    }
}

struct Snapshot: Sendable {
    var state: ServerState = .stopped
    var sysUsedGB: Double = 0
    var sysTotalGB: Double = 24
    var sysRatio: Double = 0
    var procRSSGB: Double = 0
    var procCPU: Double = 0
    var procCount: Int = 0
    var diskReadMBs: Double = 0
    var diskWriteMBs: Double = 0
    var genTokPerSec: Double?
    var promptTokPerSec: Double?
    var lastGenTokens: Int?
    var lastPromptTokens: Int?
    var liveGenTokPerSec: Double?
    var activeCtxTokens: Int?
}

@MainActor
final class LLMMonitor: ObservableObject {
    @Published var config: AppConfig
    @Published var snap = Snapshot()
    @Published var uptimeSeconds: Int = 0
    @Published var toastMessage: String?
    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "LocalLLMBar.language")
            updateStatusBar()
        }
    }
    @Published var enableLoRA: Bool = true {
        didSet {
            UserDefaults.standard.set(enableLoRA, forKey: "LocalLLMBar.enableLoRA")
            if snap.procCount > 0 {
                let name = config.loraLabel ?? "LoRA"
                showToast(l10n.toastLoRA(name, enabled: enableLoRA))
            }
        }
    }

    var l10n: L10n { L10n(lang: language) }

    var hasConfiguredLoRA: Bool {
        guard let p = config.resolvedLoRAPath else { return false }
        return FileManager.default.fileExists(atPath: p)
    }

    var hasConfiguredVision: Bool {
        guard let p = config.resolvedMMProjPath else { return false }
        return FileManager.default.fileExists(atPath: p)
    }

    var activeRunModeTags: [String] {
        var tags = [
            l10n.tagFitOn,
            "\(config.kvCacheType) KV Cache",
            l10n.tagCtx(config.contextSize / 1024),
        ]
        if config.flashAttention { tags.append("Flash Attention") }
        if config.enableJinja { tags.append(l10n.tagJinja) }
        if hasConfiguredVision { tags.append(l10n.tagVision) }
        if enableLoRA && hasConfiguredLoRA {
            tags.append(config.loraLabel ?? "LoRA")
        }
        return tags
    }

    private var serverProcess: Process?
    private var logHandle: FileHandle?
    private var startedByUs = false
    private var startDate: Date?
    private var timer: Timer?
    private var isPolling = false
    private let bgQueue = DispatchQueue(label: "io.github.localllmbar.monitor", qos: .utility)
    private var lastDiskSample: (read: UInt64, write: UInt64, time: TimeInterval)?

    var onStatusBarUpdate: ((String, String) -> Void)?

    init() {
        self.config = AppConfig.loadOrCreate()
        self.language = AppLanguage.initial()
        if UserDefaults.standard.object(forKey: "LocalLLMBar.enableLoRA") != nil {
            self.enableLoRA = UserDefaults.standard.bool(forKey: "LocalLLMBar.enableLoRA")
        } else {
            self.enableLoRA = true
        }
    }

    func toggleLanguage() {
        language = language.toggled
    }

    func reloadConfig() {
        self.config = AppConfig.loadOrCreate()
        showToast(l10n.toastReloaded)
        pollOnce()
    }

    func openConfigFile() {
        let url = AppConfig.configURL
        if !FileManager.default.fileExists(atPath: url.path) {
            _ = AppConfig.loadOrCreate()
        }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        proc.arguments = [url.path]
        try? proc.run()
    }

    func startPolling() {
        pollOnce()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.pollOnce()
            }
        }
    }

    func startServer() {
        guard snap.state == .stopped || isErrorState else { return }
        config = AppConfig.loadOrCreate()

        guard let bin = config.resolvedLlamaServerBin() else {
            snap.state = .error(l10n.errNoLlama)
            return
        }
        let mPath = config.resolvedModelPath
        guard FileManager.default.fileExists(atPath: mPath) else {
            snap.state = .error(l10n.errNoModel)
            return
        }

        let logPath = config.resolvedLogPath
        let logURL = URL(fileURLWithPath: logPath)
        try? FileManager.default.createDirectory(at: logURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: logPath, contents: nil)
        let fh = try? FileHandle(forWritingTo: logURL)
        self.logHandle = fh

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: bin)
        var args = [
            "-m", mPath,
            "-a", config.modelAlias,
            "--host", config.host,
            "--port", String(config.port),
            "-fit", "on",
            "-fitt", String(config.fitTargetMiB),
            "-c", String(config.contextSize),
            "-ctk", config.kvCacheType,
            "-ctv", config.kvCacheType,
            "-np", "1",
        ]
        if config.enableJinja { args.append("--jinja") }
        if config.flashAttention { args.append(contentsOf: ["-fa", "on"]) }
        if let mmpPath = config.resolvedMMProjPath, FileManager.default.fileExists(atPath: mmpPath) {
            args.append(contentsOf: ["--mmproj", mmpPath])
        }
        if enableLoRA, let lPath = config.resolvedLoRAPath, FileManager.default.fileExists(atPath: lPath) {
            args.append(contentsOf: ["--lora", lPath])
        }
        proc.arguments = args

        if let fh {
            proc.standardOutput = fh
            proc.standardError = fh
        }
        proc.terminationHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.serverProcess = nil
                self?.startedByUs = false
                self?.startDate = nil
                self?.uptimeSeconds = 0
                try? self?.logHandle?.close()
                self?.logHandle = nil
                self?.pollOnce()
            }
        }

        do {
            try proc.run()
            self.serverProcess = proc
            self.startedByUs = true
            self.startDate = Date()
            self.uptimeSeconds = 0
            self.snap.state = .loading
            self.updateStatusBar()
            showToast(l10n.toastLoading(config.modelDisplay))
        } catch {
            snap.state = .error(l10n.errLaunch(error.localizedDescription))
        }
    }

    func stopServer() {
        if let proc = serverProcess, proc.isRunning {
            proc.terminate()
        }
        let killProc = Process()
        killProc.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        killProc.arguments = ["-TERM", "-x", "llama-server"]
        try? killProc.run()

        serverProcess = nil
        startedByUs = false
        startDate = nil
        uptimeSeconds = 0
        try? logHandle?.close()
        logHandle = nil
        snap.state = .stopped
        snap.liveGenTokPerSec = nil
        updateStatusBar()
        showToast(l10n.toastStopped)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            self?.pollOnce()
        }
    }

    func openClientApp() {
        let appName = config.clientAppName
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        proc.arguments = ["-a", appName]
        try? proc.run()
        showToast(l10n.toastOpened(appName))
    }

    func copyEndpoint() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(config.endpointV1, forType: .string)
        showToast(l10n.toastCopied(config.endpointV1))
    }

    func openLog() {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        proc.arguments = [config.resolvedLogPath]
        try? proc.run()
    }

    func cleanupBeforeQuit() {
        if startedByUs {
            stopServer()
        }
    }

    private var isErrorState: Bool {
        if case .error = snap.state { return true }
        return false
    }

    private func showToast(_ msg: String) {
        toastMessage = msg
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            if self?.toastMessage == msg {
                self?.toastMessage = nil
            }
        }
    }

    private func pollOnce() {
        if isPolling { return }
        isPolling = true
        let logFile = self.config.resolvedLogPath
        let baseURL = self.config.baseURL
        let hasManagedProc = (self.serverProcess?.isRunning == true)
        let prevDisk = self.lastDiskSample

        bgQueue.async { [weak self] in
            let (next, curDisk) = Self.collectSnapshot(
                baseURL: baseURL,
                logPath: logFile,
                hasManagedProc: hasManagedProc,
                prevDisk: prevDisk
            )
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isPolling = false
                self.lastDiskSample = curDisk
                self.snap = next
                if let start = self.startDate, next.procCount > 0 {
                    self.uptimeSeconds = Int(Date().timeIntervalSince(start))
                } else if next.procCount > 0 && self.startDate == nil {
                    self.startDate = Date()
                    self.uptimeSeconds = 0
                } else if next.procCount == 0 {
                    self.startDate = nil
                    self.uptimeSeconds = 0
                }
                self.updateStatusBar()
            }
        }
    }

    private var lastStatusSymbol: String = ""
    private var lastStatusTitle: String = ""

    func updateStatusBar() {
        let pct = Int(round(snap.sysRatio * 100))
        let symbol: String
        let title: String
        switch snap.state {
        case .stopped:
            symbol = "cpu"
            title = l10n.barOff
        case .loading:
            symbol = "hourglass"
            title = l10n.barLoading(pct)
        case .ready:
            symbol = "bolt.circle.fill"
            if let tps = snap.genTokPerSec {
                title = String(format: " LLM %.0ft/s · %d%%", tps, pct)
            } else {
                title = " LLM · \(pct)%"
            }
        case .generating:
            symbol = "bolt.fill"
            let tps = snap.liveGenTokPerSec ?? snap.genTokPerSec ?? 0
            if tps > 0 {
                title = String(format: " %.1ft/s · %d%%", tps, pct)
            } else {
                title = l10n.barGenerating(pct)
            }
        case .error:
            symbol = "exclamationmark.triangle.fill"
            title = l10n.barError
        }
        guard symbol != lastStatusSymbol || title != lastStatusTitle else { return }
        lastStatusSymbol = symbol
        lastStatusTitle = title
        onStatusBarUpdate?(symbol, title)
    }

    nonisolated private static func collectSnapshot(
        baseURL: String,
        logPath: String,
        hasManagedProc: Bool,
        prevDisk: (read: UInt64, write: UInt64, time: TimeInterval)?
    ) -> (Snapshot, (read: UInt64, write: UInt64, time: TimeInterval)?) {
        var s = Snapshot()

        let (usedB, totalB) = readSystemMemory()
        s.sysUsedGB = usedB / 1_073_741_824.0
        s.sysTotalGB = totalB / 1_073_741_824.0
        s.sysRatio = totalB > 0 ? (usedB / totalB) : 0

        let now = Date().timeIntervalSinceReferenceDate
        let (curR, curW) = readDiskIOBytes()
        var nextDisk: (read: UInt64, write: UInt64, time: TimeInterval)? = nil
        if curR > 0 || curW > 0 {
            nextDisk = (curR, curW, now)
            if let prev = prevDisk {
                let dt = max(now - prev.time, 0.1)
                let dR = curR >= prev.read ? Double(curR - prev.read) : 0
                let dW = curW >= prev.write ? Double(curW - prev.write) : 0
                s.diskReadMBs = dR / dt / 1_048_576.0
                s.diskWriteMBs = dW / dt / 1_048_576.0
            }
        }

        let (count, rssB, cpu) = readLlamaProcStats()
        s.procCount = count
        s.procRSSGB = rssB / 1_073_741_824.0
        s.procCPU = cpu

        let health = fetchJSON("\(baseURL)/health", timeout: 0.8) as? [String: Any]
        let status = health?["status"] as? String

        var processing = false
        if status == "ok" {
            if let slots = fetchJSON("\(baseURL)/slots", timeout: 0.8) as? [[String: Any]] {
                for slot in slots {
                    if let busy = slot["is_processing"] as? Bool, busy {
                        processing = true
                    }
                    if let nCtx = slot["n_ctx"] as? Int {
                        s.activeCtxTokens = nCtx
                    }
                }
            }
        }

        if status == "ok" {
            s.state = processing ? .generating : .ready
        } else if status == "loading model" || count > 0 || hasManagedProc {
            s.state = .loading
        } else {
            s.state = .stopped
        }

        let timings = parseLogTimings(logPath: logPath)
        s.promptTokPerSec = timings.promptTPS
        s.genTokPerSec = timings.genTPS
        s.lastPromptTokens = timings.promptN
        s.lastGenTokens = timings.genN
        s.liveGenTokPerSec = processing ? timings.liveTPS : nil

        return (s, nextDisk)
    }

    nonisolated private static func readDiskIOBytes() -> (UInt64, UInt64) {
        var iterator: io_iterator_t = 0
        guard let matching = IOServiceMatching("IOBlockStorageDriver") else { return (0, 0) }
        let kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator)
        guard kr == KERN_SUCCESS else { return (0, 0) }
        defer { IOObjectRelease(iterator) }

        var totalRead: UInt64 = 0
        var totalWrite: UInt64 = 0
        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }
            var propsRef: Unmanaged<CFMutableDictionary>?
            if IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
               let dict = propsRef?.takeRetainedValue() as? [String: Any],
               let stats = dict["Statistics"] as? [String: Any] {
                if let r = stats["Bytes (Read)"] as? UInt64 { totalRead &+= r }
                else if let r = stats["Bytes (Read)"] as? Int64, r > 0 { totalRead &+= UInt64(r) }
                if let w = stats["Bytes (Write)"] as? UInt64 { totalWrite &+= w }
                else if let w = stats["Bytes (Write)"] as? Int64, w > 0 { totalWrite &+= UInt64(w) }
            }
        }
        return (totalRead, totalWrite)
    }

    nonisolated private static func readSystemMemory() -> (Double, Double) {
        let total = Double(ProcessInfo.processInfo.physicalMemory)
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return (0, total) }
        let usedPages = Double(stats.active_count) + Double(stats.wire_count) + Double(stats.compressor_page_count)
        return (usedPages * Double(pageSize), total)
    }

    nonisolated private static func readLlamaProcStats() -> (Int, Double, Double) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/ps")
        proc.arguments = ["-axo", "rss=,%cpu=,comm="]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            guard let text = String(data: data, encoding: .utf8) else { return (0, 0, 0) }
            var count = 0
            var rssKB = 0.0
            var cpu = 0.0
            for line in text.split(separator: "\n") {
                let parts = line.split(maxSplits: 2, omittingEmptySubsequences: true, whereSeparator: { $0.isWhitespace })
                guard parts.count >= 3 else { continue }
                let comm = String(parts[2])
                if comm == "llama-server" || comm.hasSuffix("/llama-server") {
                    count += 1
                    rssKB += Double(parts[0]) ?? 0
                    cpu += Double(parts[1]) ?? 0
                }
            }
            return (count, rssKB * 1024.0, cpu)
        } catch {
            return (0, 0, 0)
        }
    }

    nonisolated private static func fetchJSON(_ urlString: String, timeout: TimeInterval) -> Any? {
        guard let url = URL(string: urlString) else { return nil }
        let cfg = URLSessionConfiguration.ephemeral
        cfg.connectionProxyDictionary = [:]
        cfg.timeoutIntervalForRequest = timeout
        cfg.timeoutIntervalForResource = timeout
        let session = URLSession(configuration: cfg)
        defer { session.invalidateAndCancel() }

        var result: Any?
        let sem = DispatchSemaphore(value: 0)
        let task = session.dataTask(with: url) { data, _, _ in
            if let data {
                result = try? JSONSerialization.jsonObject(with: data)
            }
            sem.signal()
        }
        task.resume()
        _ = sem.wait(timeout: .now() + timeout + 0.2)
        return result
    }

    nonisolated private static func parseLogTimings(logPath: String) -> (promptTPS: Double?, genTPS: Double?, promptN: Int?, genN: Int?, liveTPS: Double?) {
        guard let fh = FileHandle(forReadingAtPath: logPath) else {
            return (nil, nil, nil, nil, nil)
        }
        defer { try? fh.close() }
        let fileSize = fh.seekToEndOfFile()
        let readBytes: UInt64 = min(fileSize, 32768)
        fh.seek(toFileOffset: fileSize - readBytes)
        let data = fh.readData(ofLength: Int(readBytes))
        guard let text = String(data: data, encoding: .utf8) else {
            return (nil, nil, nil, nil, nil)
        }

        var promptTPS: Double?
        var genTPS: Double?
        var promptN: Int?
        var genN: Int?
        var liveTPS: Double?

        for line in text.split(separator: "\n").reversed() {
            let s = String(line)
            if liveTPS == nil, s.contains("tg_3s =") {
                if let val = firstDoubleMatch(in: s, pattern: #"tg_3s\s*=\s*([0-9.]+)\s*t/s"#) {
                    liveTPS = val
                }
            }
            if genTPS == nil, s.contains("eval time ="), !s.contains("prompt eval time") {
                if let m = twoMatches(in: s, pattern: #"eval time\s*=\s*[0-9.]+\s*ms\s*/\s*(\d+)\s*tokens.*,\s*([0-9.]+)\s*tokens per second"#) {
                    genN = Int(m.0)
                    genTPS = Double(m.1)
                }
            }
            if promptTPS == nil, s.contains("prompt eval time =") {
                if let m = twoMatches(in: s, pattern: #"prompt eval time\s*=\s*[0-9.]+\s*ms\s*/\s*(\d+)\s*tokens.*,\s*([0-9.]+)\s*tokens per second"#) {
                    promptN = Int(m.0)
                    promptTPS = Double(m.1)
                }
            }
            if promptTPS != nil && genTPS != nil && liveTPS != nil {
                break
            }
        }
        return (promptTPS, genTPS, promptN, genN, liveTPS)
    }

    nonisolated private static func firstDoubleMatch(in text: String, pattern: String) -> Double? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let match = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges >= 2,
              let r = Range(match.range(at: 1), in: text) else { return nil }
        return Double(text[r])
    }

    nonisolated private static func twoMatches(in text: String, pattern: String) -> (String, String)? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let match = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges >= 3,
              let r1 = Range(match.range(at: 1), in: text),
              let r2 = Range(match.range(at: 2), in: text) else { return nil }
        return (String(text[r1]), String(text[r2]))
    }
}

struct PopoverView: View {
    @ObservedObject var monitor: LLMMonitor

    private var l: L10n { monitor.l10n }

    private var isRunning: Bool {
        switch monitor.snap.state {
        case .loading, .ready, .generating: return true
        default: return false
        }
    }

    private var uptimeText: String {
        let s = monitor.uptimeSeconds
        return String(format: "%02d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }

    private var memColor: Color {
        if monitor.snap.sysRatio >= 0.88 { return .red }
        if monitor.snap.sysRatio >= 0.75 { return .orange }
        return .green
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Circle()
                    .fill(monitor.snap.state.dotColor)
                    .frame(width: 10, height: 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text(monitor.config.modelDisplay)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                    Text(monitor.snap.state.label(l))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                if isRunning {
                    Text(uptimeText)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.06))
                        .cornerRadius(4)
                }
            }

            HStack(spacing: 8) {
                if isRunning {
                    Button(action: { monitor.stopServer() }) {
                        Label(l.btnStop, systemImage: "stop.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.large)
                } else {
                    Button(action: { monitor.startServer() }) {
                        Label(l.btnStart, systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .controlSize(.large)
                }

                Button(action: { monitor.openClientApp() }) {
                    Label(monitor.config.clientAppName, systemImage: "macwindow")
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text(l.secResources)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(l.lblSysRAM)
                            .font(.system(size: 12))
                        Spacer()
                        Text(String(format: "%.2f / %.0f GB (%d%%)",
                                    monitor.snap.sysUsedGB,
                                    monitor.snap.sysTotalGB,
                                    Int(round(monitor.snap.sysRatio * 100))))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(memColor)
                    }
                    ProgressView(value: min(max(monitor.snap.sysRatio, 0), 1))
                        .tint(memColor)
                }

                HStack {
                    Label(String(format: "%@: %.2f GB", l.lblRSS, monitor.snap.procRSSGB), systemImage: "memorychip")
                        .font(.system(size: 11, design: .monospaced))
                    Spacer()
                    Label(String(format: "CPU: %.1f%%", monitor.snap.procCPU), systemImage: "cpu")
                        .font(.system(size: 11, design: .monospaced))
                }
                .foregroundColor(.secondary)

                HStack {
                    Label(String(format: "%@: %.1f MB/s", l.lblDiskRead, monitor.snap.diskReadMBs), systemImage: "internaldrive")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(monitor.snap.diskReadMBs > 100 ? .orange : .secondary)
                    Spacer()
                    Label(String(format: "%@: %.1f MB/s", l.lblDiskWrite, monitor.snap.diskWriteMBs), systemImage: "arrow.down.doc")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(monitor.snap.diskWriteMBs > 100 ? .orange : .secondary)
                }
            }
            .padding(10)
            .background(Color.primary.opacity(0.04))
            .cornerRadius(8)

            VStack(alignment: .leading, spacing: 8) {
                Text(l.secTokenSpeed)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(monitor.snap.liveGenTokPerSec != nil ? l.lblLiveGen : l.lblLastGen)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        if let tps = monitor.snap.liveGenTokPerSec ?? monitor.snap.genTokPerSec {
                            Text(String(format: "%.1f tok/s", tps))
                                .font(.system(size: 15, weight: .bold, design: .monospaced))
                                .foregroundColor(.blue)
                        } else {
                            Text("-- tok/s")
                                .font(.system(size: 15, weight: .bold, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        if let n = monitor.snap.lastGenTokens {
                            Text(l.lblLastTokens(n))
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Divider().frame(height: 36)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(l.lblPrefill)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        if let tps = monitor.snap.promptTokPerSec {
                            Text(String(format: "%.1f tok/s", tps))
                                .font(.system(size: 15, weight: .bold, design: .monospaced))
                                .foregroundColor(.purple)
                        } else {
                            Text("-- tok/s")
                                .font(.system(size: 15, weight: .bold, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        if let n = monitor.snap.lastPromptTokens {
                            Text(l.lblLastTokens(n))
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(10)
            .background(Color.primary.opacity(0.04))
            .cornerRadius(8)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(l.secRunMode)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                    if monitor.hasConfiguredLoRA {
                        Toggle(monitor.config.loraLabel ?? "LoRA", isOn: $monitor.enableLoRA)
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                            .font(.system(size: 11))
                    }
                }

                Text(monitor.activeRunModeTags.joined(separator: " · "))
                    .font(.system(size: 11))
                    .foregroundColor(.primary.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Text(monitor.config.endpointV1)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(l.btnCopyURL) { monitor.copyEndpoint() }
                        .buttonStyle(.borderless)
                        .font(.system(size: 11))
                }
            }
            .padding(10)
            .background(Color.primary.opacity(0.04))
            .cornerRadius(8)

            if let toast = monitor.toastMessage {
                Text(toast)
                    .font(.system(size: 11))
                    .foregroundColor(.accentColor)
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            HStack(spacing: 12) {
                Button(l.btnEditConfig) { monitor.openConfigFile() }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Button(l.btnViewLog) { monitor.openLog() }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Button(monitor.language.switchButtonTitle) { monitor.toggleLanguage() }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                Spacer()
                Button(l.btnQuit) {
                    monitor.cleanupBeforeQuit()
                    NSApp.terminate(nil)
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
                .foregroundColor(.red.opacity(0.85))
            }
        }
        .padding(14)
        .frame(width: 356)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }
}

final class StatusPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var panel: StatusPanel!
    private var hostingController: NSHostingController<PopoverView>!
    private var globalClickMonitor: Any?
    private let monitor = LLMMonitor()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
            button.title = monitor.l10n.barOff
            button.image = NSImage(systemSymbolName: "cpu", accessibilityDescription: "Local LLM")
            button.imagePosition = .imageLeading
            button.sendAction(on: [.leftMouseDown, .rightMouseDown])
            button.action = #selector(handleStatusClick(_:))
            button.target = self
        }

        hostingController = NSHostingController(rootView: PopoverView(monitor: monitor))
        let fitting = hostingController.sizeThatFits(in: NSSize(width: 356, height: 640))
        let contentSize = NSSize(width: 356, height: max(fitting.height, 430))

        panel = StatusPanel(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.moveToActiveSpace, .transient, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isMovable = false
        panel.contentViewController = hostingController

        monitor.onStatusBarUpdate = { [weak self] symbolName, title in
            guard let button = self?.statusItem.button else { return }
            button.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Local LLM")
            button.title = title
        }
        monitor.startPolling()
    }

    func applicationWillTerminate(_ notification: Notification) {
        removeClickMonitor()
        monitor.cleanupBeforeQuit()
    }

    @objc private func handleStatusClick(_ sender: AnyObject?) {
        let event = NSApp.currentEvent
        let isRightClick = event?.type == .rightMouseDown
            || (event?.type == .leftMouseDown && event?.modifierFlags.contains(.control) == true)

        if isRightClick {
            closePanel()
            showContextMenu()
            return
        }

        if panel.isVisible {
            closePanel()
        } else {
            openPanel()
        }
    }

    private func showContextMenu() {
        let l = monitor.l10n
        let menu = NSMenu()
        let statusLine = NSMenuItem(
            title: "\(monitor.config.modelDisplay) · \(monitor.snap.state.label(l))",
            action: nil,
            keyEquivalent: ""
        )
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        menu.addItem(.separator())

        let isRunning: Bool
        switch monitor.snap.state {
        case .loading, .ready, .generating: isRunning = true
        default: isRunning = false
        }

        if isRunning {
            let stopItem = NSMenuItem(title: l.btnStop, action: #selector(menuStopServer), keyEquivalent: "")
            stopItem.target = self
            menu.addItem(stopItem)
        } else {
            let startItem = NSMenuItem(title: l.btnStart, action: #selector(menuStartServer), keyEquivalent: "")
            startItem.target = self
            menu.addItem(startItem)
        }

        let clientItem = NSMenuItem(title: l.menuOpenClient(monitor.config.clientAppName), action: #selector(menuOpenClient), keyEquivalent: "")
        clientItem.target = self
        menu.addItem(clientItem)

        let copyItem = NSMenuItem(title: l.menuCopyURL, action: #selector(menuCopyEndpoint), keyEquivalent: "")
        copyItem.target = self
        menu.addItem(copyItem)

        let cfgItem = NSMenuItem(title: l.menuEditConfig, action: #selector(menuOpenConfig), keyEquivalent: "")
        cfgItem.target = self
        menu.addItem(cfgItem)

        let reloadItem = NSMenuItem(title: l.menuReloadConfig, action: #selector(menuReloadConfig), keyEquivalent: "")
        reloadItem.target = self
        menu.addItem(reloadItem)

        let logItem = NSMenuItem(title: l.menuViewLog, action: #selector(menuOpenLog), keyEquivalent: "")
        logItem.target = self
        menu.addItem(logItem)

        let langItem = NSMenuItem(title: l.menuSwitchLang, action: #selector(menuSwitchLang), keyEquivalent: "")
        langItem.target = self
        menu.addItem(langItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: l.btnQuit, action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuStartServer() { monitor.startServer() }
    @objc private func menuStopServer() { monitor.stopServer() }
    @objc private func menuOpenClient() { monitor.openClientApp() }
    @objc private func menuCopyEndpoint() { monitor.copyEndpoint() }
    @objc private func menuOpenConfig() { monitor.openConfigFile() }
    @objc private func menuReloadConfig() { monitor.reloadConfig() }
    @objc private func menuOpenLog() { monitor.openLog() }
    @objc private func menuSwitchLang() { monitor.toggleLanguage() }
    @objc private func menuQuit() {
        monitor.cleanupBeforeQuit()
        NSApp.terminate(nil)
    }

    private func openPanel() {
        guard let button = statusItem.button, let btnWindow = button.window else { return }
        let btnRect = btnWindow.frame
        let screenFrame = (btnWindow.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let fitting = hostingController.sizeThatFits(in: NSSize(width: 356, height: 640))
        let panelW: CGFloat = 356
        let panelH: CGFloat = max(fitting.height, 430)

        var x = btnRect.midX - panelW / 2
        x = max(screenFrame.minX + 8, min(x, screenFrame.maxX - panelW - 8))
        let y = btnRect.minY - panelH - 6

        panel.setFrame(NSRect(x: round(x), y: round(y), width: panelW, height: panelH), display: true)
        panel.orderFrontRegardless()

        removeClickMonitor()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let clickPt = NSEvent.mouseLocation
                if let btnFrame = self.statusItem.button?.window?.frame, btnFrame.contains(clickPt) {
                    return
                }
                if self.panel.frame.contains(clickPt) {
                    return
                }
                self.closePanel()
            }
        }
    }

    private func closePanel() {
        panel.orderOut(nil)
        removeClickMonitor()
    }

    private func removeClickMonitor() {
        if let m = globalClickMonitor {
            NSEvent.removeMonitor(m)
            globalClickMonitor = nil
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
