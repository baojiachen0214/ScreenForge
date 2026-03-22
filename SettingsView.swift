//
//  SettingsView.swift
//  ScreenForge
//
//  设置面板 - 高级配置选项
//

import SwiftUI

struct SettingsView: View {
    @Binding var config: CaptureConfig
    @Environment(\.dismiss) private var dismiss
    
    @State private var customBitrate: String = ""
    @State private var showAdvanced: Bool = false
    
    var body: some View {
        NavigationView {
            Form {
                // 基本设置
                Section("输出设置") {
                    HStack {
                        Text("输出文件夹")
                        Spacer()
                        Text(config.outputPath)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    
                    Button("选择文件夹") {
                        selectOutputFolder()
                    }
                }
                
                // 视频编码设置
                Section("视频编码") {
                    Picker("编码器", selection: $config.codec) {
                        ForEach(VideoCodec.allCases) { codec in
                            Text(codec.rawValue).tag(codec)
                        }
                    }
                    
                    Picker("预设质量", selection: $config.quality) {
                        ForEach(QualityPreset.allCases) { quality in
                            Text(quality.rawValue).tag(quality)
                        }
                    }
                    
                    HStack {
                        Text("实际比特率")
                        Spacer()
                        Text("\(config.effectiveBitrate / 1_000_000) Mbps")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    // 自定义比特率
                    Toggle("自定义比特率", isOn: .init(
                        get: { config.customBitrate != nil },
                        set: { enabled in
                            if enabled {
                                customBitrate = String(config.quality.bitrate / 1_000_000)
                                config.customBitrate = config.quality.bitrate
                            } else {
                                config.customBitrate = nil
                            }
                        }
                    ))
                    
                    if config.customBitrate != nil {
                        HStack {
                            TextField("比特率 (Mbps)", text: $customBitrate)
                                .textFieldStyle(.roundedBorder)
                                .onChange(of: customBitrate) { newValue in
                                    if let value = Double(newValue) {
                                        config.customBitrate = Int(value * 1_000_000)
                                    }
                                }
                            Text("Mbps")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                // 帧率和分辨率
                Section("帧率与分辨率") {
                    Picker("帧率", selection: $config.frameRate) {
                        Text("30 fps").tag(30)
                        Text("60 fps").tag(60)
                        Text("120 fps").tag(120)
                    }
                    .pickerStyle(.segmented)
                    
                    Picker("分辨率", selection: $config.resolution) {
                        ForEach(Resolution.allCases) { res in
                            Text(res.rawValue).tag(res)
                        }
                    }
                }
                
                // 音频设置
                Section("音频") {
                    Toggle("录制系统音频", isOn: $config.includeSystemAudio)
                    Toggle("录制麦克风", isOn: $config.includeMicrophone)
                    
                    if config.includeMicrophone {
                        Text("麦克风音量可以在系统偏好设置中调整")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                // 高级选项
                Section("高级选项") {
                    Toggle("显示鼠标指针", isOn: $config.includeCursor)
                    
                    Toggle("显示高级选项", isOn: $showAdvanced)
                    
                    if showAdvanced {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("关键帧间隔")
                                .font(.caption)
                            Text("建议保持默认值 (2秒)")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            
                            Text("色彩空间")
                                .font(.caption)
                            Text("自动检测显示器色彩空间")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                
                // 存储估算
                Section("存储估算") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("1分钟视频约占用")
                            Spacer()
                            Text(estimateFileSize(minutes: 1))
                                .fontWeight(.medium)
                        }
                        
                        HStack {
                            Text("10分钟视频约占用")
                            Spacer()
                            Text(estimateFileSize(minutes: 10))
                                .fontWeight(.medium)
                        }
                        
                        Text("实际大小取决于画面复杂度")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("录制设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
        .frame(minWidth: 500, minHeight: 600)
    }
    
    // MARK: - Methods
    
    private func selectOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        
        if panel.runModal() == .OK, let url = panel.url {
            config.outputPath = url.path
        }
    }
    
    private func estimateFileSize(minutes: Int) -> String {
        let bytesPerSecond = Double(config.effectiveBitrate) / 8
        let audioBytesPerSecond = (config.includeSystemAudio ? 128_000 : 0) / 8
        let totalBytes = Int((bytesPerSecond + Double(audioBytesPerSecond)) * Double(minutes) * 60)
        
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(totalBytes))
    }
}

// MARK: - Preview
struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView(config: .constant(CaptureConfig()))
    }
}
