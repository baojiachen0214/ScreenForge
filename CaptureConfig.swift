//
//  CaptureConfig.swift
//  ScreenForge
//
//  录制配置模型
//

import Foundation
import ScreenCaptureKit

/// 录制模式
enum CaptureMode: String, CaseIterable, Identifiable {
    case fullScreen = "全屏"
    case selectedArea = "选定区域"
    case singleWindow = "单窗口"
    
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .fullScreen: return "display"
        case .selectedArea: return "crop"
        case .singleWindow: return "macwindow"
        }
    }
}

/// 视频编码格式
enum VideoCodec: String, CaseIterable, Identifiable {
    case h264 = "H.264"
    case hevc = "HEVC (H.265)"
    case proRes422 = "ProRes 422"
    case proRes4444 = "ProRes 4444"
    
    var id: String { rawValue }
    
    /// AVFoundation 编码器标识
    var avCodecKey: String {
        switch self {
        case .h264:
            return AVVideoCodecType.h264.rawValue
        case .hevc:
            return AVVideoCodecType.hevc.rawValue
        case .proRes422:
            return AVVideoCodecType.proRes422.rawValue
        case .proRes4444:
            return AVVideoCodecType.proRes4444.rawValue
        }
    }
    
    /// 文件扩展名
    var fileExtension: String {
        switch self {
        case .h264, .hevc:
            return "mp4"
        case .proRes422, .proRes4444:
            return "mov"
        }
    }
}

/// 视频质量预设
enum QualityPreset: String, CaseIterable, Identifiable {
    case low = "低 (适合演示)"
    case medium = "中 (推荐)"
    case high = "高 (高质量)"
    case lossless = "无损 (专业)"
    
    var id: String { rawValue }
    
    /// 比特率 (bps) - 这是控制文件大小的关键
    var bitrate: Int {
        switch self {
        case .low:
            return 2_000_000      // 2 Mbps
        case .medium:
            return 6_000_000      // 6 Mbps
        case .high:
            return 15_000_000     // 15 Mbps
        case .lossless:
            return 50_000_000     // 50 Mbps
        }
    }
    
    /// 推荐的帧率
    var frameRate: Int {
        switch self {
        case .low:
            return 30
        case .medium, .high, .lossless:
            return 60
        }
    }
}

/// 录制配置
struct CaptureConfig: Identifiable, Codable {
    let id: UUID
    var name: String
    var mode: CaptureMode
    var codec: VideoCodec
    var quality: QualityPreset
    var frameRate: Int
    var customBitrate: Int?  // 自定义比特率 (覆盖 quality 的设置)
    var resolution: Resolution
    var includeCursor: Bool
    var includeMicrophone: Bool
    var includeSystemAudio: Bool
    var outputPath: String
    
    init(
        id: UUID = UUID(),
        name: String = "默认配置",
        mode: CaptureMode = .fullScreen,
        codec: VideoCodec = .hevc,
        quality: QualityPreset = .medium,
        frameRate: Int = 60,
        customBitrate: Int? = nil,
        resolution: Resolution = .native,
        includeCursor: Bool = true,
        includeMicrophone: Bool = true,
        includeSystemAudio: Bool = true,
        outputPath: String? = nil
    ) {
        self.id = id
        self.name = name
        self.mode = mode
        self.codec = codec
        self.quality = quality
        self.frameRate = frameRate
        self.customBitrate = customBitrate
        self.resolution = resolution
        self.includeCursor = includeCursor
        self.includeMicrophone = includeMicrophone
        self.includeSystemAudio = includeSystemAudio
        self.outputPath = outputPath ?? FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first!.path
    }
    
    /// 计算实际比特率
    var effectiveBitrate: Int {
        customBitrate ?? quality.bitrate
    }
    
    /// 生成输出文件名
    func generateOutputFileName() -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let dateString = dateFormatter.string(from: Date())
        return "ScreenForge_\(dateString).\(codec.fileExtension)"
    }
}

/// 分辨率设置
enum Resolution: String, CaseIterable, Identifiable, Codable {
    case native = "原生"
    case p1080 = "1080p"
    case p720 = "720p"
    case p4K = "4K"
    
    var id: String { rawValue }
    
    /// 实际尺寸
    var size: CGSize? {
        switch self {
        case .native:
            return nil  // 使用屏幕原生分辨率
        case .p720:
            return CGSize(width: 1280, height: 720)
        case .p1080:
            return CGSize(width: 1920, height: 1080)
        case .p4K:
            return CGSize(width: 3840, height: 2160)
        }
    }
}
