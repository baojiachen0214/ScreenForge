# ScreenForge

**macOS 原生录屏软件** - 极致清晰，极致小巧

> 使用 Swift + SwiftUI + ScreenCaptureKit 构建的专业录屏工具

## ✨ 核心特性

### 🎯 极致体积控制
- **智能比特率控制** - 告别 OBS 等软件"超大文件"问题
- **HEVC/H.265 编码** - 相同质量下体积减少 50%+
- **自定义比特率** - 精确控制每 Mbps 的输出质量

### 🚀 原生性能
- **ScreenCaptureKit** - Apple 官方屏幕捕获 API，性能最优
- **硬件加速编码** - VideoToolbox 硬编码，CPU 占用极低
- **Swift 原生代码** - 无 Electron，启动快，内存占用小

### 🎛️ 专业配置
| 配置项 | 选项 |
|--------|------|
| 编码器 | H.264 / HEVC / ProRes 422 / ProRes 4444 |
| 质量预设 | 低(2Mbps) / 中(6Mbps) / 高(15Mbps) / 无损(50Mbps) |
| 帧率 | 30fps / 60fps / 120fps |
| 分辨率 | 原生 / 720p / 1080p / 4K |
| 音频 | 系统音频 + 麦克风混音 |

### 🖥️ 录制模式
1. **全屏录制** - 捕获整个显示器
2. **窗口录制** - 捕获单个应用窗口
3. **区域录制** - 自定义录制范围

## 📁 项目结构

```
ScreenForge/
├── ScreenForgeApp.swift      # 应用入口
├── PermissionManager.swift   # 权限管理
├── CaptureConfig.swift       # 录制配置模型
├── CaptureEngine.swift       # 核心录屏引擎 ⭐
├── MainView.swift            # 主界面
├── SettingsView.swift        # 设置面板
├── MenuBarView.swift         # 菜单栏控制
└── project.json              # 项目配置
```

## 🛠️ 系统要求

- **macOS 13.0+** (Ventura 或更新)
- **Apple Silicon / Intel** 均可
- **权限**: 屏幕录制 + 麦克风

## 📦 安装步骤

### 1. 创建 Xcode 项目
```bash
# 打开 Xcode
# File → New → Project → macOS → App
# 项目名称: ScreenForge
# 语言: Swift
# 界面: SwiftUI
```

### 2. 添加文件
将所有 `.swift` 文件拖入 Xcode 项目中

### 3. 配置权限
在 `Info.plist` 中添加:
```xml
<key>NSScreenCaptureUsageDescription</key>
<string>需要屏幕录制权限来录制屏幕内容</string>
<key>NSMicrophoneUsageDescription</key>
<string>需要麦克风权限来录制音频</string>
```

### 4. 启用沙盒权限
在 Signing & Capabilities 中启用:
- Screen Capture
- Audio Input
- Files and Folders (Downloads/Movies)

### 5. 构建运行
```bash
Cmd + R 运行
Cmd + B 构建
```

## 🎮 使用指南

### 快速开始
1. 首次运行授予**屏幕录制**和**麦克风**权限
2. 选择录制模式 (全屏/窗口/区域)
3. 配置编码器和质量
4. 点击红色按钮开始录制
5. 再次点击停止，文件自动保存到 Movies 文件夹

### 菜单栏控制
- 点击菜单栏图标快速开始/停止录制
- 实时显示录制时长
- 一键打开录制文件夹

## ⚙️ 高级配置

### 比特率计算公式
```
文件大小 (MB) = 比特率 (Mbps) × 时间 (秒) / 8

示例: 6Mbps × 60秒 / 8 = 45MB/分钟
```

### 推荐设置
| 场景 | 编码器 | 比特率 | 帧率 |
|------|--------|--------|------|
| 教学演示 | HEVC | 2Mbps | 30fps |
| 游戏录制 | H.264 | 15Mbps | 60fps |
| 专业剪辑 | ProRes 422 | 50Mbps | 60fps |

## 🔧 故障排除

### 权限问题
```
系统设置 → 隐私与安全 → 屏幕录制 → 勾选 ScreenForge
系统设置 → 隐私与安全 → 麦克风 → 勾选 ScreenForge
```

### 音频未录制
- 检查系统音频权限
- 确保未静音
- 重启应用后重试

### 文件过大
- 选择 HEVC 编码器
- 降低比特率到 2-6 Mbps
- 降低分辨率为 1080p

## 📝 技术细节

### 核心技术栈
- **ScreenCaptureKit** - 屏幕捕获 (macOS 12.3+)
- **AVFoundation** - 音视频处理
- **VideoToolbox** - 硬件编码
- **SwiftUI** - 用户界面

### 为什么比 OBS 小？
| 软件 | 典型 1 分钟文件大小 |
|------|-------------------|
| OBS (默认) | 300-500 MB |
| ScreenForge (中质量) | 45 MB |
| ScreenForge (低质量) | 15 MB |

**秘密**: 手动限制比特率，而非让编码器无限制填充数据

## 📄 许可证

MIT License - 自由使用，自由修改

## 🙏 致谢

- Apple ScreenCaptureKit 团队
- OBS Studio (设计理念参考)
- Swift 开源社区

---

**Made with ❤️ using Swift**
