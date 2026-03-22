//
//  CaptureEngine.swift
//  ScreenForge
//
//  核心录屏引擎 - 使用 ScreenCaptureKit + AVFoundation
//

import Foundation
import ScreenCaptureKit
import AVFoundation
import Combine

/// 录屏引擎状态
enum CaptureState {
    case idle           // 空闲
    case starting       // 启动中
    case recording      // 录制中
    case pausing        // 暂停中 (预留)
    case stopping       // 停止中
    case failed(Error)  // 失败
}

/// 录屏引擎 - 核心类
@available(macOS 12.3, *)
class CaptureEngine: NSObject, ObservableObject {
    
    // MARK: - Published Properties
    @Published var state: CaptureState = .idle
    @Published var recordingDuration: TimeInterval = 0
    @Published var currentFileSize: Int64 = 0
    @Published var isMuted: Bool = false
    
    // MARK: - Private Properties
    private var stream: SCStream?
    private var assetWriter: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioInput: AVAssetWriterInput?
    private var micInput: AVAssetWriterInput?
    
    private var startTime: Date?
    private var timer: Timer?
    private var currentOutputURL: URL?
    
    private var cancellables = Set<AnyCancellable>()
    
    // 音频引擎 (用于麦克风捕获)
    private var audioEngine: AVAudioEngine?
    
    // 当前配置
    private var currentConfig: CaptureConfig?
    
    // MARK: - Public Methods
    
    /// 开始录制
    func startRecording(config: CaptureConfig, window: SCWindow? = nil, display: SCDisplay? = nil, rect: CGRect? = nil) async throws {
        guard case .idle = state else {
            throw CaptureError.alreadyRecording
        }
        
        await MainActor.run {
            state = .starting
        }
        
        currentConfig = config
        
        // 1. 设置输出文件
        let outputURL = URL(fileURLWithPath: config.outputPath)
            .appendingPathComponent(config.generateOutputFileName())
        currentOutputURL = outputURL
        
        // 2. 创建 Asset Writer
        assetWriter = try AVAssetWriter(url: outputURL, fileType: config.codec.fileExtension == "mp4" ? .mp4 : .mov)
        
        // 3. 配置视频输入
        try setupVideoInput(config: config)
        
        // 4. 配置音频输入
        if config.includeSystemAudio {
            try setupAudioInput(config: config)
        }
        
        if config.includeMicrophone {
            try setupMicrophoneInput(config: config)
        }
        
        // 5. 配置屏幕捕获流
        let content = try await SCShareableContent.current
        
        let targetDisplay = display ?? content.displays.first!
        let filter: SCContentFilter
        
        switch config.mode {
        case .fullScreen:
            filter = SCContentFilter(display: targetDisplay, excludingWindows: [])
        case .singleWindow:
            if let window = window {
                filter = SCContentFilter(desktopIndependentWindow: window)
            } else {
                filter = SCContentFilter(display: targetDisplay, excludingWindows: [])
            }
        case .selectedArea:
            if let rect = rect {
                filter = SCContentFilter(display: targetDisplay, including: [rect])
            } else {
                filter = SCContentFilter(display: targetDisplay, excludingWindows: [])
            }
        }
        
        // 6. 配置流参数
        let streamConfig = SCStreamConfiguration()
        streamConfig.width = config.resolution.size?.width ?? targetDisplay.width
        streamConfig.height = config.resolution.size?.height ?? targetDisplay.height
        streamConfig.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(config.frameRate))
        streamConfig.queueDepth = 3
        streamConfig.showsCursor = config.includeCursor
        streamConfig.capturesAudio = config.includeSystemAudio
        streamConfig.sampleRate = 48000
        streamConfig.channelCount = 2
        
        // 7. 创建并启动流
        stream = SCStream(filter: filter, configuration: streamConfig, delegate: self)
        
        // 添加输出回调
        try stream?.addStreamOutput(self, type: .screen, sampleHandlerQueue: .global())
        if config.includeSystemAudio {
            try stream?.addStreamOutput(self, type: .audio, sampleHandlerQueue: .global())
        }
        
        // 启动 Asset Writer
        assetWriter?.startWriting()
        
        // 启动流
        try await stream?.startCapture()
        
        // 开始计时
        await MainActor.run {
            state = .recording
            startTime = Date()
            startTimer()
        }
    }
    
    /// 停止录制
    func stopRecording() async throws -> URL {
        guard case .recording = state else {
            throw CaptureError.notRecording
        }
        
        await MainActor.run {
            state = .stopping
            stopTimer()
        }
        
        // 停止流
        try await stream?.stopCapture()
        stream = nil
        
        // 完成写入
        assetWriter?.finishWriting { [weak self] in
            guard let self = self else { return }
            if let error = self.assetWriter?.error {
                DispatchQueue.main.async {
                    self.state = .failed(error)
                }
            }
        }
        
        // 等待写入完成
        while assetWriter?.status == .writing {
            try await Task.sleep(nanoseconds: 100_000_000) // 100ms
        }
        
        await MainActor.run {
            state = .idle
        }
        
        guard let url = currentOutputURL else {
            throw CaptureError.noOutputFile
        }
        
        return url
    }
    
    // MARK: - Private Methods
    
    private func setupVideoInput(config: CaptureConfig) throws {
        // 视频设置 - 关键：设置比特率控制文件大小
        var videoSettings: [String: Any] = [
            AVVideoCodecKey: config.codec.avCodecKey,
            AVVideoWidthKey: config.resolution.size?.width ?? 1920,
            AVVideoHeightKey: config.resolution.size?.height ?? 1080
        ]
        
        // 压缩设置 - 控制比特率
        let compressionProperties: [String: Any] = [
            AVVideoAverageBitRateKey: config.effectiveBitrate,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            AVVideoMaxKeyFrameIntervalKey: config.frameRate * 2, // 每2秒一个关键帧
            AVVideoAllowFrameReorderingKey: false
        ]
        
        videoSettings[AVVideoCompressionPropertiesKey] = compressionProperties
        
        videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoInput?.expectsMediaDataInRealTime = true
        
        if let videoInput = videoInput, assetWriter?.canAdd(videoInput) == true {
            assetWriter?.add(videoInput)
        }
    }
    
    private func setupAudioInput(config: CaptureConfig) throws {
        let audioSettings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 48000,
            AVNumberOfChannelsKey: 2,
            AVEncoderBitRateKey: 128000 // 128kbps AAC
        ]
        
        audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
        audioInput?.expectsMediaDataInRealTime = true
        
        if let audioInput = audioInput, assetWriter?.canAdd(audioInput) == true {
            assetWriter?.add(audioInput)
        }
    }
    
    private func setupMicrophoneInput(config: CaptureConfig) throws {
        let audioSettings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 48000,
            AVNumberOfChannelsKey: 1, // 单声道
            AVEncoderBitRateKey: 96000 // 96kbps
        ]
        
        micInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
        micInput?.expectsMediaDataInRealTime = true
        
        if let micInput = micInput, assetWriter?.canAdd(micInput) == true {
            assetWriter?.add(micInput)
        }
        
        // 设置麦克风录制
        setupMicrophoneCapture()
    }
    
    private func setupMicrophoneCapture() {
        audioEngine = AVAudioEngine()
        
        let inputNode = audioEngine?.inputNode
        let format = inputNode?.outputFormat(forBus: 0)
        
        inputNode?.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self = self,
                  self.state == .recording,
                  !self.isMuted else { return }
            
            // 转换并写入麦克风音频
            if let micInput = self.micInput, micInput.isReadyForMoreMediaData {
                // 这里需要将 AVAudioPCMBuffer 转换为 CMSampleBuffer
                // 为简化，实际实现需要音频格式转换
            }
        }
        
        try? audioEngine?.start()
    }
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, let startTime = self.startTime else { return }
            self.recordingDuration = Date().timeIntervalSince(startTime)
            
            // 更新文件大小
            if let url = self.currentOutputURL {
                self.currentFileSize = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
            }
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

// MARK: - SCStreamDelegate
@available(macOS 12.3, *)
extension CaptureEngine: SCStreamDelegate {
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async {
            self.state = .failed(error)
        }
    }
}

// MARK: - SCStreamOutput
@available(macOS 12.3, *)
extension CaptureEngine: SCStreamOutput {
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of outputType: SCStreamOutputType) {
        guard state == .recording else { return }
        
        switch outputType {
        case .screen:
            // 视频帧
            if let videoInput = videoInput, videoInput.isReadyForMoreMediaData {
                if assetWriter?.status == .writing {
                    if assetWriter?.startSession(atSourceTime: CMSampleBufferGetPresentationTimeStamp(sampleBuffer)) == true {
                        videoInput.append(sampleBuffer)
                    }
                }
            }
        case .audio:
            // 系统音频
            if let audioInput = audioInput, audioInput.isReadyForMoreMediaData {
                if assetWriter?.status == .writing {
                    audioInput.append(sampleBuffer)
                }
            }
        @unknown default:
            break
        }
    }
}

// MARK: - Errors
enum CaptureError: LocalizedError {
    case alreadyRecording
    case notRecording
    case noOutputFile
    case permissionDenied
    case invalidConfiguration
    
    var errorDescription: String? {
        switch self {
        case .alreadyRecording:
            return "正在录制中"
        case .notRecording:
            return "当前没有录制"
        case .noOutputFile:
            return "无法生成输出文件"
        case .permissionDenied:
            return "权限被拒绝"
        case .invalidConfiguration:
            return "配置无效"
        }
    }
}
