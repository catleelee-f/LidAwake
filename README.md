# LidAwake

LidAwake 是一个轻量的 macOS 菜单栏应用，用来通过图形界面切换 Mac 合盖不休眠相关设置。

它本质上是把常用的 `pmset` 命令做成了一个简单、安全、可视化的控制面板。

## 功能

- 原生 AppKit 菜单栏应用。
- 自定义 macOS 应用图标。
- 查看当前 `pmset -g` 和 `pmset -g custom` 状态。
- 开启或关闭全局禁用系统睡眠。
- 开启或恢复“仅插电时不睡眠”。
- 一键恢复默认设置。
- 修改系统电源设置时使用 macOS 管理员授权弹窗。
- 不保存、不读取、不记录管理员密码。
- 关闭控制面板窗口后，菜单栏进程继续保留。

## 对应命令

全局禁用系统睡眠：

```bash
sudo pmset -a disablesleep 1
```

恢复全局睡眠：

```bash
sudo pmset -a disablesleep 0
```

查看当前状态：

```bash
pmset -g
```

仅插电时不睡眠：

```bash
sudo pmset -c sleep 0
```

恢复插电睡眠为 10 分钟：

```bash
sudo pmset -c sleep 10
```

## 使用场景

这个工具适合这些情况：

- MacBook 外接显示器使用。
- 合盖后仍希望保持远程连接。
- 需要让 Mac 继续运行下载、同步、脚本或后台任务。
- Mac mini、长期运行设备、家庭服务器等常驻场景。

## 安装

从 Release 下载 DMG 后：

1. 打开 `LidAwake-1.0.0.dmg`。
2. 将 `LidAwake.app` 拖入 `Applications`。
3. 第一次打开如果 macOS 提示无法验证开发者，请在 Finder 中右键应用，选择“打开”。

当前应用是本地 ad-hoc 签名，尚未做 Apple Developer ID 签名和 notarization。

## 使用方法

打开应用后，菜单栏会出现 LidAwake 图标。

控制面板里有两个核心开关：

- `全局禁用系统睡眠`：对应 `sudo pmset -a disablesleep 1`。
- `仅插电时不睡眠`：对应 `sudo pmset -c sleep 0`。

点击红色关闭按钮只会隐藏控制面板，不会退出应用。  
如果要真正退出，请点击菜单栏图标里的“退出”。

## 注意事项

`disablesleep 1` 是比较强的系统设置，会直接禁用系统睡眠。它适合外接显示器、远程连接、Mac mini 或长期运行场景。

如果只是想在插电时不自动睡眠，优先使用：

```bash
sudo pmset -c sleep 0
```

恢复默认时，应用会执行：

```bash
sudo pmset -a disablesleep 0
sudo pmset -c sleep 10
```

## 系统要求

- macOS 12 或更高版本。
- 当前构建脚本默认面向 Apple Silicon：`arm64-apple-macos12.0`。
- 构建源码需要 Xcode Command Line Tools 或 Xcode。

## 从源码构建

```bash
./scripts/build.sh
```

构建后的应用位置：

```text
build/LidAwake.app
```

## 打包 DMG

```bash
./scripts/package-dmg.sh
```

生成的 DMG 位置：

```text
dist/LidAwake-1.0.0.dmg
```

## 项目结构

```text
Sources/LidAwake.swift       应用源码
Resources/AppIcon.icns       macOS 应用图标
Resources/AppIcon.png        图标 PNG 源文件
scripts/build.sh             构建 .app
scripts/package-dmg.sh       打包 DMG
```

## 许可证

MIT
