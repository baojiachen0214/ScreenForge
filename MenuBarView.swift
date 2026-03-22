//
//  MenuBarView.swift
//  ScreenForge
//
//  菜单栏控制视图
//

import SwiftUI

@available(macOS 12.3, *)
struct MenuBarView: View {
    @StateObject private var engine = CaptureEngine()
    @State private var showMainWindow = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 标题
            HStack {
                Image(systemName: "record.circle")
                    .font(.title2)
                    .foregroundColor(.red)
                Text("ScreenForge")
                    .font(.headline)
            }
            .padding(.bottom, 4)
            
            Divider()
            
            // 录制状态
            HStack {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(statusText)
                    .font(.caption)
                Spacer()
            }
            
            // 录制时长
            if case .recording = engine.state {
                Text(formatDuration(engine.recordingDuration))
                    .font(.system(size: 24, weight: .light, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            }
            
            Divider()
            
            // 控制按钮
            VStack(spacing: 8) {
                switch engine.state {
                case .idle, .failed:
                    Button("开始录制") {
                        showMainWindow = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    
                case .recording:
                    Button("停止录制") {
                        stopRecording()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    
                    Button("暂停") {
                        // 预留：暂停功能
                    }
                    .disabled(true)
                    
                default:
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }
            
            Divider()
            
            // 快速设置
            Toggle("显示鼠标", isOn: .constant(true))
                .font(.caption)
            
            Toggle("系统音频", isOn: .constant(true))
                .font(.caption)
            
            Divider()
            
            // 菜单项
            Button("打开主窗口...") {
                showMainWindow = true
            }
            
            Button("打开录制文件夹") {
                openRecordingsFolder()
            }
            
            Divider()
            
            Button("退出") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding()
        .frame(width: 200)
        .sheet(isPresented: $showMainWindow) {
            MainWindowView()
        }
    }
    
    // MARK: - Computed Properties
    
    private var statusColor: Color {
        switch engine.state {
        case .idle: return .gray
        case .starting, .stopping: return .orange
        case .recording: return .red
        case .failed: return .red
        }
    }
    
    private var statusText: String {
        switch engine.state {
        case .idle: return "准备就绪"
        case .starting: return "启动中..."
        case .recording: return "正在录制"
        case .stopping: return "停止中..."
        case .failed: return "错误"
        }
    }
    
    // MARK: - Methods
    
    private func stopRecording() {
        Task {
            do {
                let url = try await engine.stopRecording()
                print("录制完成: \(url.path)")
            } catch {
                print("停止失败: \(error)")
            }
        }
    }
    
    private func openRecordingsFolder() {
        let path = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first!.path
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        let seconds = Int(duration) % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}

// MARK: - Main Window View (简化版)
struct MainWindowView: View {
    var body: some View {
        MainView()
            .frame(minWidth: 1000, minHeight: 700)
    }
}
