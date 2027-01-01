# PinPill

PinPill 是一个 macOS 菜单栏小工具：按 `⌘⇧2` 定格屏幕，划选一个区域，然后在本机完成 OCR、脱敏和图片压缩，再把结果复制、暂存、收藏或发送到已安装的 AI 工具。

> 当前状态：公开开源前的安全与发布整理阶段。功能仍在 hardening，安装包和接口可能继续调整。

## 数据位置

- 最近截图缓存：`~/.cache/pinpill/`，滚动保留最近 20 条。
- 暂存箱：`~/Library/Application Support/PinPill/Inbox/`。
- 收藏夹：`~/Library/Application Support/PinPill/Saved/`。

应用创建的目录使用 `0700`，数据文件使用 `0600`。

## 构建

要求 macOS 14+、Xcode Command Line Tools 和 Swift。

```bash
./scripts/check.sh
./build_app.sh
```

构建通用架构：

```bash
PINPILL_UNIVERSAL=1 ./build_app.sh
```

当前构建未使用 Developer ID 公证时，首次启动可能需要在 macOS 中手动确认。

## CLI 与 MCP

```bash
./bin/pinpill-core latest
./bin/pinpill-core list 5
```

MCP Server 位于 `mcp/pinpill_mcp.py`，通过 stdio 与客户端通信，并调用当前仓库构建出的 `bin/pinpill-core`。

## 测试

```bash
./tests/run_tests.sh
python3 -m unittest discover -s tests -p "test_*.py"
./scripts/check.sh
```

## 许可证

MIT，见 [LICENSE](LICENSE)。
