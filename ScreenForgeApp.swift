//
//  ScreenForgeApp.swift
//  ScreenForge
//
//  macOS 原生录屏软件 - Swift + SwiftUI + ScreenCaptureKit
//

import SwiftUI

@main
struct ScreenForgeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            MainView()
                .frame(minWidth: 800, minHeight: 600)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1000, height: 700)
        
        // 菜单栏
        MenuBarExtra("ScreenForge", systemImage: "record.circle") {
            MenuBarView()
        }
    }
}

// MARK: - App Delegate
class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // 请求必要的权限
        PermissionManager.shared.requestAllPermissions()
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false // 保持后台运行
    }
}
