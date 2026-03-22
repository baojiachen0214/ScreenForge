//
//  PermissionManager.swift
//  ScreenForge
//
//  权限管理 - 屏幕录制、麦克风、系统音频
//

import Foundation
import ScreenCaptureKit
import AVFoundation

/// 应用权限管理器
class PermissionManager: ObservableObject {
    static let shared = PermissionManager()
    
    @Published var screenPermissionGranted = false
    @Published var microphonePermissionGranted = false
    @Published var systemAudioPermissionGranted = false
    
    private init() {}
    
    /// 请求所有必要权限
    func requestAllPermissions() {
        requestScreenPermission()
        requestMicrophonePermission()
        // 系统音频权限在录制时通过 CGPreflightScreenCaptureAccess 检查
    }
    
    /// 请求屏幕录制权限
    func requestScreenPermission() {
        if #available(macOS 12.3, *) {
            Task {
                do {
                    // 尝试获取可分享内容来触发权限请求
                    _ = try await SCShareableContent.current
                    await MainActor.run {
                        self.screenPermissionGranted = true
                    }
                } catch {
                    await MainActor.run {
                        self.screenPermissionGranted = false
                    }
                    print("屏幕录制权限未授予: \(error)")
                }
            }
        }
    }
    
    /// 请求麦克风权限
    func requestMicrophonePermission() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            microphonePermissionGranted = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.microphonePermissionGranted = granted
                }
            }
        case .denied, .restricted:
            microphonePermissionGranted = false
        @unknown default:
            microphonePermissionGranted = false
        }
    }
    
    /// 检查屏幕录制权限状态
    func checkScreenPermission() -> Bool {
        return CGPreflightScreenCaptureAccess()
    }
    
    /// 打开系统设置中的权限页面
    func openSystemPreferences() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
        NSWorkspace.shared.open(url)
    }
}
