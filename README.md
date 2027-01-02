<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/pinpill-banner-dark.png">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/pinpill-banner-light.png">
    <img src="docs/assets/pinpill-banner-dark.png" alt="PinPill" width="760">
  </picture>
</h1>

PinPill 是一个 macOS 菜单栏小工具：按 `⌘⇧2` 定格当前屏幕，划选一块区域，在本地完成 OCR、文字脱敏和图片压缩，再把结果复制、暂存、收藏或交给已安装的 AI 工具。

它面向需要频繁阅读文章、代码、界面和报错的人：**只把真正需要的那一小块上下文交给下一步，而不是保存整张桌面截图。**

![PinPill 主面板](previews/01-main.png)

## 核心流程

1. 按 `⌘⇧2` 定格当前屏幕。
2. 拖动选择区域。
3. 选择去向：
   - **剪贴板**：复制 OCR 文本或压缩图。
   - **暂存箱**：临时收集同一任务的多条素材，打包后清空。
   - **收藏夹**：长期保存重要切片。
   - **AI 工具**：打开目标应用并粘贴；自动按回车默认关闭。
   - **Google 搜索**：把选中的 OCR 文本发送给 Google 搜索。

最近截图是自动滚动的本地缓存，最多保留 20 条；暂存箱和收藏夹位于 Application Support，不随最近缓存自动淘汰。

## 界面

![首次使用引导](previews/00-onboarding.png)

![设置](previews/02-settings.png)

![最近截图](previews/03-all-recent.png)

![暂存箱](previews/04-inbox.png)

![收藏夹](previews/06-favorites.png)

![原生通知](previews/toast-success.png)

![处理中提示](previews/toast-processing.png)

界面复核记录见 [docs/UI_UX_REVIEW.md](docs/UI_UX_REVIEW.md)，发布前检查项见
[docs/UX_ACCEPTANCE.md](docs/UX_ACCEPTANCE.md)。

## 权限

PinPill 使用两类 macOS 权限：

- **屏幕与系统音频录制**：截图和定格屏幕所必需。
- **辅助功能**：仅用于打开 AI 目标后粘贴、校验内容和可选的自动发送；手动复制不需要。

自动发送默认关闭。开启后，PinPill 仍要求目标应用正确、具备新对话证据、粘贴内容验证通过，才会按回车；任一条件无法确认时会停在“请核对后发送”。

## 本地数据与隐私

- 最近截图缓存：`~/.cache/pinpill/`
- 暂存箱：`~/Library/Application Support/PinPill/Inbox/`
- 收藏夹：`~/Library/Application Support/PinPill/Saved/`
- 操作日志：`~/Library/Logs/PinPill.log`

应用创建的目录使用 `0700`，数据文件使用 `0600`。缓存写入采用原子写入和文件锁。

隐私边界：

- 没有遥测，不会自动上传截图或 OCR。
- OCR、文字脱敏、图片压缩均在本地完成。
- 脱敏只作用于能识别的 OCR 密钥文本；**截图图片本身不会自动打码**。
- “纯文字”表示不把图片发送给 AI，但本地仍会保存一个小尺寸界面缩略图。
- Google 搜索会把 OCR 文本发送给 Google。
- MCP 客户端获得授权后可以读取最新捕获，或触发一次新的交互式划选。

完整安全说明见 [SECURITY.md](SECURITY.md)。

## 安装

从 GitHub Releases 下载：

- `PinPill-<version>-x86_64.dmg`
- 或 `PinPill-<version>-x86_64.zip`

当前 `0.6.1` 仅发布 Intel x86_64 版本。Universal（Apple Silicon + Intel）
包暂停构建，待 arm64 真机和发布流程验证后再开放。

当前免费发布使用 ad-hoc 签名，没有 Apple Developer ID 公证。首次打开时 macOS 可能要求你在系统设置中确认。请只从本仓库 Releases 下载并核对 `SHA256SUMS.txt`。

## 从源码构建

要求：

- macOS 14+
- Xcode Command Line Tools
- Python 3（MCP server 与部分测试）

```bash
./scripts/check.sh
./build_app.sh
```

生成发布包：

```bash
./scripts/package_release.sh
```

产物写入 `dist/`，包括 DMG、ZIP 和 SHA-256。

## CLI

```bash
./bin/pinpill-core capture --mode auto --clipboard-format markdown
./bin/pinpill-core latest
./bin/pinpill-core list 5
./bin/pinpill-core copy <capture-id> --format text
./bin/pinpill-core clear
```

独立剪贴板入口：

```bash
./bin/pinpill-clip auto markdown
./bin/pinpill-clip text text
./bin/pinpill-clip hybrid markdown
```

## MCP Server

`mcp/pinpill_mcp.py` 是零第三方依赖的 stdio MCP server，调用当前仓库构建出的 `bin/pinpill-core`。

通用配置示例：

```json
{
  "mcpServers": {
    "pinpill": {
      "command": "python3",
      "args": ["/absolute/path/to/pinpill/mcp/pinpill_mcp.py"]
    }
  }
}
```

提供 4 个工具：

- `get_latest_capture`
- `list_recent_captures`
- `capture_region`
- `copy_capture_to_clipboard`

MCP 返回的图像只允许来自 PinPill 自己的缓存图片目录；外部路径会被忽略。

## 测试

```bash
./tests/run_tests.sh
python3 -m unittest discover -s tests -p "test_*.py"
./scripts/check.sh
```

`scripts/check.sh` 会运行共享核心测试、MCP 测试、构建、签名校验和隔离 CLI 冒烟测试。当前 GitHub Actions 使用 Intel x86_64 构建。

## 项目结构

```text
src/                原生 macOS 应用与共享核心
mcp/                stdio MCP server
bin/pinpill-clip    独立剪贴板入口
tests/              Swift 与 Python 测试
resources/          PinPill Logo 与应用图标
previews/           合成数据生成的原生界面截图
scripts/            检查与发布脚本
tools/              预览图生成工具
docs/               UI/UX 复核与验收清单
```

## 已知限制

- 当前主要面向 macOS 14+ 和中文界面。
- 没有 Developer ID 时无法消除 Gatekeeper 首次确认。
- 自动按回车默认关闭，并且只对明确支持的目标开放。
- “打包发给 AI”目前导出 Markdown 与本地图像路径；普通网页 AI 不会自动把路径变成图片附件。
- MCP 的 `capture_region` 使用系统 `screencapture`，与 GUI 的 ScreenCaptureKit 划选流程不同。

## 许可证

MIT，见 [LICENSE](LICENSE)。第三方名称与运行时应用图标的说明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
