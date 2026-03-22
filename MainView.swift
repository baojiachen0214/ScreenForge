//
//  MainView.swift
//  ScreenForge
//
//  主界面 - 录制控制面板
//

import SwiftUI
import ScreenCaptureKit

@available(macOS 12.3, *)
struct MainView: View {
    @StateObject private var engine = CaptureEngine()
    @StateObject private var permissionManager = PermissionManager.shared
    
    @State private var config = CaptureConfig()
    @State private var selectedWindow: SCWindow?
    @State private var selectedDisplay: SCDisplay?
    @State private var captureRect: CGRect = .zero
    
    @State private var availableWindows: [SCWindow] = []
    @State private var availableDisplays: [SCDisplay] = []
    
    @State private var showPermissionAlert = false
    @State private var showSettings = false
    @State private var showSavePanel = false
    
    var body: some View {
        NavigationView {
            // 侧边栏 - 配置选项
            sidebar
                .frame(minWidth: 280, maxWidth: 350)
            
            // 主内容区 - 预览和控制
            mainContent
                .frame(minWidth: 500)
        }
        .navigationTitle("ScreenForge")
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button(action: { showSettings.toggle() }) {
                    Image(systemName: "gear")
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(config: $config)
        }
        .alert("需要权限", isPresented: $showPermissionAlert) {
            Button("去设置") {
                permissionManager.openSystemPreferences()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("请在系统设置中授予屏幕录制和麦克风权限")
        }
        .task {
            await loadAvailableContent()
        }
    }
    
    // MARK: - Sidebar
    private var sidebar: some View {
        List {
            // 录制模式选择
            Section("录制模式") {
                Picker("模式", selection: $config.mode) {
                    ForEach(CaptureMode.allCases) { mode in
                        Label(mode.rawValue, systemImage: mode.icon)
                            .tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: config.mode) { _ in
                    Task {
                        await loadAvailableContent()
                    }
                }
                
                // 根据模式显示不同的选择器
                switch config.mode {
                case .fullScreen:
                    displaySelector
                case .singleWindow:
                    windowSelector
                case .selectedArea:
                    areaSelector
                }
            }
            
            // 视频设置
            Section("视频设置") {
                Picker("编码器", selection: $config.codec) {
                    ForEach(VideoCodec.allCases) { codec in
                        Text(codec.rawValue).tag(codec)
                    }
                }
                
                Picker("质量", selection: $config.quality) {
                    ForEach(QualityPreset.allCases) { quality in
                        Text(quality.rawValue).tag(quality)
                    }
                }
                
                HStack {
                    Text("帧率")
                    Spacer()
                    Picker("", selection: $config.frameRate) {
                        Text("30 fps").tag(30)
                        Text("60 fps").tag(60)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 150)
                }
                
                Picker("分辨率", selection: $config.resolution) {
                    ForEach(Resolution.allCases) { res in
                        Text(res.rawValue).tag(res)
                    }
                }
            }
            
            // 音频设置
            Section("音频设置") {
                Toggle("系统音频", isOn: $config.includeSystemAudio)
                Toggle("麦克风", isOn: $config.includeMicrophone)
            }
            
            // 其他选项
            Section("选项") {
                Toggle("显示鼠标", isOn: $config.includeCursor)
            }
            
            // 输出路径
            Section("输出路径") {
                HStack {
                    Text(config.outputPath)
                        .font(.caption)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("更改") {
                        showSavePanel = true
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .listStyle(.sidebar)
    }
    
    // MARK: - Display Selector (全屏模式)
    private var displaySelector: some View {
        Group {
            if availableDisplays.count > 1 {
                Picker("显示器", selection: $selectedDisplay) {
                    ForEach(availableDisplays, id: \.displayID) { display in
                        Text("显示器 \(display.displayID)")
                            .tag(display as SCDisplay?)
                    }
                }
            }
        }
    }
    
    // MARK: - Window Selector (窗口模式)
    private var windowSelector: some View {
        Group {
            Picker("选择窗口", selection: $selectedWindow) {
                Text("请选择窗口...").tag(nil as SCWindow?)
                ForEach(availableWindows.filter { !$0.isOnScreen }, id: \.windowID) { window in
                    Text(window.title ?? "未知窗口 \(window.windowID)")
                        .tag(window as SCWindow?)
                }
            }
            
            if selectedWindow == nil {
                Text("请点击选择要录制的窗口")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    // MARK: - Area Selector (区域模式)
    private var areaSelector: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("区域: \(Int(captureRect.width)) × \(Int(captureRect.height))")
                .font(.caption)
            
            Button("选择区域") {
                // 这里应该显示一个区域选择器
                // 为简化，暂时使用固定区域
                captureRect = CGRect(x: 100, y: 100, width: 800, height: 600)
            }
            .buttonStyle(.bordered)
        }
    }
    
    // MARK: - Main Content
    private var mainContent: some View {
        VStack(spacing: 20) {
            Spacer()
            
            // 录制状态显示
            statusView
            
            Spacer()
            
            // 录制控制按钮
            controlButtons
            
            // 信息栏
            infoBar
        }
        .padding()
    }
    
    // MARK: - Status View
    private var statusView: some View {
        VStack(spacing: 16) {
            // 状态图标
            ZStack {
                Circle()
                    .fill(statusColor.opacity(0.2))
                    .frame(width: 120, height: 120)
                
                Image(systemName: statusIcon)
                    .font(.system(size: 50))
                    .foregroundColor(statusColor)
            }
            
            // 状态文字
            Text(statusText)
                .font(.title2)
                .fontWeight(.semibold)
            
            // 录制时长
            if case .recording = engine.state {
                Text(formatDuration(engine.recordingDuration))
                    .font(.system(size: 48, weight: .light, design: .monospaced))
                    .foregroundColor(.primary)
            }
        }
    }
    
    // MARK: - Control Buttons
    private var controlButtons: some View {
        HStack(spacing: 20) {
            switch engine.state {
            case .idle, .failed:
                Button(action: startRecording) {
                    HStack {
                        Image(systemName: "record.circle.fill")
                        Text("开始录制")
                    }
                    .font(.title3)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(!canStartRecording)
                
            case .starting:
                ProgressView()
                    .scaleEffect(1.5)
                
            case .recording:
                Button(action: stopRecording) {
                    HStack {
                        Image(systemName: "stop.circle.fill")
                        Text("停止录制")
                    }
                    .font(.title3)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                
            case .stopping:
                ProgressView()
                    .scaleEffect(1.5)
            }
        }
    }
    
    // MARK: - Info Bar
    private var infoBar: some View {
        HStack(spacing: 20) {
            if case .recording = engine.state {
                InfoItem(icon: "doc.fill", title: "文件大小", value: formatFileSize(engine.currentFileSize))
                Divider()
            }
            
            InfoItem(icon: "video.fill", title: "编码器", value: config.codec.rawValue)
            Divider()
            InfoItem(icon: "gauge.with.dots.needle.67percent", title: "比特率", value: "\(config.effectiveBitrate / 1_000_000) Mbps")
        }
        .padding()
        .background(Color(.controlBackgroundColor))
        .cornerRadius(8)
    }
    
    // MARK: - Computed Properties
    private var canStartRecording: Bool {
        permissionManager.screenPermissionGranted &&
        (config.mode != .singleWindow || selectedWindow != nil)
    }
    
    private var statusColor: Color {
        switch engine.state {
        case .idle: return .gray
        case .starting, .stopping: return .orange
        case .recording: return .red
        case .failed: return .red
        }
    }
    
    private var statusIcon: String {
        switch engine.state {
        case .idle: return "record.circle"
        case .starting: return "hourglass"
        case .recording: return "record.circle.fill"
        case .stopping: return "stop.circle"
        case .failed: return "exclamationmark.triangle"
        }
    }
    
    private var statusText: String {
        switch engine.state {
        case .idle: return "准备就绪"
        case .starting: return "正在启动..."
        case .recording: return "正在录制"
        case .stopping: return "正在停止..."
        case .failed(let error): return "错误: \(error.localizedDescription)"
        }
    }
    
    // MARK: - Methods
    private func startRecording() {
        guard permissionManager.checkScreenPermission() else {
            showPermissionAlert = true
            return
        }
        
        Task {
            do {
                try await engine.startRecording(
                    config: config,
                    window: selectedWindow,
                    display: selectedDisplay,
                    rect: captureRect
                )
            } catch {
                print("启动录制失败: \(error)")
            }
        }
    }
    
    private func stopRecording() {
        Task {
            do {
                let url = try await engine.stopRecording()
                print("录制完成: \(url.path)")
                
                // 显示保存成功的通知
                await MainActor.run {
                    NSWorkspace.shared.selectFile(url.path, inFileViewerRootedAtPath: "")
                }
            } catch {
                print("停止录制失败: \(error)")
            }
        }
    }
    
    private func loadAvailableContent() async {
        do {
            let content = try await SCShareableContent.current
            await MainActor.run {
                availableWindows = content.windows
                availableDisplays = content.displays
                if selectedDisplay == nil {
                    selectedDisplay = content.displays.first
                }
            }
        } catch {
            print("获取可分享内容失败: \(error)")
        }
    }
    
    // MARK: - Formatters
    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        let seconds = Int(duration) % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
    
    private func formatFileSize(_ size: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }
}

// MARK: - Info Item
struct InfoItem: View {
    let icon: String
    let title: String
    let value: String
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .foregroundColor(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.caption)
                    .fontWeight(.medium)
            }
        }
    }
}

// MARK: - SCWindow Extension
extension SCWindow {
    var isOnScreen: Bool {
        // 简化的判断，实际可能需要更多逻辑
        return false
    }
}
