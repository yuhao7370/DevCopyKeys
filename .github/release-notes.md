**macOS 12 及以上 · Intel 和 Apple Silicon 通用版**

下载 `DevCopyKeys-macOS-universal.zip`。同一个应用包含 `x86_64` 和 `arm64`，不必分别下载。

1. 将 ZIP 和同名的 `.sha256` 文件下载到同一目录，在该目录运行 `shasum -a 256 -c DevCopyKeys-macOS-universal.zip.sha256`。
2. 退出旧版，解压 ZIP，将 `DevCopyKeys.app` 拖入“应用程序”并打开。
3. 在“系统设置 → 隐私与安全性 → 辅助功能”中允许 DevCopyKeys。更新后可能需要重新授权。

此构建使用临时签名，未经 Apple 公证。若系统阻止启动，可参考 [README](https://github.com/yuhao7370/DevCopyKeys#构建与安装) 从源码构建。VS Code 集成终端请另行合并仓库中的 [快捷键配置](https://github.com/yuhao7370/DevCopyKeys/blob/main/extras/vscode/keybindings.json)。
