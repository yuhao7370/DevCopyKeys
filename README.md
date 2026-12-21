# DevCopyKeys

一个 macOS 菜单栏工具，让你用 **Ctrl+C** 复制、用 **Ctrl+V** 粘贴。终端里有选区时复制，没选区时保留原生中断。

**[下载最新通用版](https://github.com/yuhao7370/DevCopyKeys/releases/latest/download/DevCopyKeys-macOS-universal.zip)** · [SHA-256 校验文件](https://github.com/yuhao7370/DevCopyKeys/releases/latest/download/DevCopyKeys-macOS-universal.zip.sha256) · [所有版本](https://github.com/yuhao7370/DevCopyKeys/releases)

通用版面向 macOS 12 及以上版本，同时包含 Intel 和 Apple Silicon 两种架构。解压后将 `DevCopyKeys.app` 拖入“应用程序”。应用使用临时签名，未经 Apple 公证。若系统阻止启动，可按下文从源码构建。

| 场景 | Ctrl+C | Ctrl+V |
| --- | --- | --- |
| 普通应用 | 发送 ⌘C | 发送 ⌘V |
| 终端，有选中文本 | 发送 ⌘C | 发送 ⌘V |
| 终端，无选区 | 发送原生 Ctrl+C | 发送 ⌘V |
| VS Code | 交给编辑器的按键绑定 | 交给编辑器的按键绑定 |

只注册这两个组合键。原来的 ⌘C、⌘V、Ctrl+A、Ctrl+E 等按键不变。菜单栏的键盘图标可以查看状态、暂停、恢复或退出。

## 构建与安装

在装有 Xcode 或 Command Line Tools 的 Mac 上执行。使用系统的 AppKit、ApplicationServices 和 Carbon 框架，无需额外的包管理器。

```bash
git clone https://github.com/yuhao7370/DevCopyKeys.git
cd DevCopyKeys
make check
make install
open /Applications/DevCopyKeys.app --args --request-access
```

在「系统设置 → 隐私与安全性 → 辅助功能」里允许 DevCopyKeys。若列表里没有它，点「+」选择“应用程序”中的 DevCopyKeys。授权前不会接管快捷键。

只想编译时执行 `make check`。它会按本机架构编译到 `build/DevCopyKeys.app`，进行本地临时签名，并检查签名和配置文件。构建产物未经过 Apple 公证。

## 登录启动与卸载

| 命令 | 作用 |
| --- | --- |
| `make login` | 安装当前用户的 LaunchAgent，下次登录时启动 |
| `make disable-login` | 取消登录启动，保留当前运行的应用 |
| `make uninstall` | 从菜单栏退出后执行。移除登录项，把应用移到备份目录 |

备份保存在 `~/Library/Application Support/DevCopyKeys/Backups/`。安装不会覆盖已有的同名应用。升级时先退出应用，执行 `make uninstall`，再重新构建安装。如需自动启动，请重新执行 `make login`。更新后 macOS 可能要求重新授权辅助功能。

## VS Code

VS Code 和 VS Code Insiders 位于前台时，DevCopyKeys 会释放这两个组合键。编辑器可以直接判断集成终端是否有选区。

1. 在 VS Code 命令面板中运行 `Preferences: Open Keyboard Shortcuts (JSON)`。
2. 将 [keybindings.json](extras/vscode/keybindings.json) 中的五条规则合并到现有数组末尾。已有配置时保留原规则，不要嵌套数组。
3. 保存后在集成终端中分别试一下有选区和无选区的 Ctrl+C。

这些规则由 VS Code 保存。暂停或卸载菜单栏工具不会移除它们，如需还原请单独删除这五条规则。

## 终端兼容性与验证

已在 macOS Tahoe 26.7.4（Intel，Xcode 26.6）上的 Apple 终端验证选区复制、无选区中断和粘贴。代码还识别 iTerm2、Ghostty、kitty、Alacritty、WezTerm，但这些终端尚未逐一实测。

**注意**  终端如果不提供辅助功能选区范围，或查询超时，工具会按无选区处理，Ctrl+C 可能中断命令。第一次使用时可以用下面的命令确认行为。

```bash
echo 'DevCopyKeys check'
sleep 60
```

选中输出文字，按 Ctrl+C，确认命令继续运行。取消选区后再按 Ctrl+C，确认回到提示符。将刚才的文字粘贴到文本编辑器中检查结果。

## 实现与隐私

[主程序](src/DevCopyKeys.m) 通过 Carbon 注册两个快捷键，使用辅助功能 API 查询前台终端选区的长度，再向前台应用发送对应按键。程序不读取选中文字或剪贴板内容，不记录按键，也不发起网络请求。它只在当前 Mac 图形会话中生效。

## 发布通用版

在仓库根目录运行 `RELEASE_TAG=v1.0.0 make release` 可在本地打包，不会上传。Xcode 需要支持编译 x86_64 和 arm64。产物位于 `build/`。

推送新标签时，[GitHub Actions](https://github.com/yuhao7370/DevCopyKeys/actions/workflows/release.yml) 会从该标签构建通用版。工作流在压缩前和解压后各验证一次架构和签名，随后将 ZIP 和校验文件发布到 GitHub Releases。普通分支推送不发布。

例如，先将要发布的提交推到 GitHub，再为该提交创建并推送新标签。

```bash
git tag -a v1.0.1 -m "DevCopyKeys v1.0.1"
git push origin v1.0.1
```

推荐使用 `v主版本.次版本.修订号`。例如 `v1.0.1` 会写入应用版本号 `1.0.1`，`v1.0.1-rc.1` 会发布为预发布版。其他名称的标签也会触发构建，无法提取版本号时保留源码中的版本。工作流使用仓库自带的 `GITHUB_TOKEN`，无需单独配置发布令牌。
