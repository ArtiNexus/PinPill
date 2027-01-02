#!/usr/bin/env python3
"""
PinPill M0 MCP Server (zero-dependency stdio JSON-RPC 2.0)
Designed for Codex (and any stdio MCP client) to fetch human-selected screen regions
with minimal vision token cost while keeping the universal clipboard completely independent.
"""

import base64
import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Any, Dict, List, Optional

ROOT_DIR = Path(__file__).resolve().parent.parent
CORE_BIN = str(ROOT_DIR / "bin" / "pinpill-core")
PROTOCOL_VERSION = "2024-11-05"
VERSION_FILE = ROOT_DIR / "VERSION"
SERVER_VERSION = (
    VERSION_FILE.read_text(encoding="utf-8").strip()
    if VERSION_FILE.exists()
    else "0.0.0-dev"
)


def cache_images_dir() -> Path:
    override = os.environ.get("PINPILL_CACHE_DIR", "").strip()
    root = Path(override).expanduser() if override else Path.home() / ".cache" / "pinpill"
    return (root / "images").resolve()


def safe_cache_image_path(raw_path: Any) -> Optional[Path]:
    if not isinstance(raw_path, str) or not raw_path.strip():
        return None
    try:
        candidate = Path(raw_path).expanduser().resolve(strict=True)
    except OSError:
        return None
    root = cache_images_dir()
    if not candidate.is_relative_to(root) or not candidate.is_file():
        return None
    return candidate


def run_core(args: List[str]) -> Dict[str, Any]:
    try:
        proc = subprocess.run(
            [CORE_BIN] + args,
            capture_output=True,
            text=True,
            timeout=120,
            check=False,
        )
    except FileNotFoundError:
        return {"error": f"pinpill-core binary not found at {CORE_BIN}"}
    except subprocess.TimeoutExpired:
        return {"error": "pinpill-core timed out"}

    out = (proc.stdout or "").strip()
    if not out:
        return {"error": (proc.stderr or "empty output from pinpill-core").strip()}
    try:
        return json.loads(out)
    except json.JSONDecodeError:
        return {"error": f"invalid json from core: {out[:200]}"}


def format_bundle_content(bundle: Dict[str, Any], include_image: bool) -> List[Dict[str, Any]]:
    ext = bundle.get("extraction", {})
    src = bundle.get("source", {})
    reg = bundle.get("region", {})

    summary = (
        f"[PinPill Capture `{bundle.get('id', '')}`]\n"
        f"- 来源应用: `{src.get('app', 'Unknown')}`"
        + (f" · `{src['windowTitle']}`" if src.get("windowTitle") else "")
        + f"\n- 提取模式: `{ext.get('mode')}` | OCR 置信度: `{ext.get('ocrConfidence')}`"
        + f"\n- 视觉 Token 估算: `{ext.get('estimatedVisionTokens')}` (原始 `{ext.get('rawEstimatedVisionTokens')}`, 已节省 `{ext.get('savedVisionTokens')}`)"
    )
    if ext.get("redactedCount", 0) > 0:
        summary += f"\n- 隐私脱敏: 已自动遮蔽 `{ext['redactedCount']}` 处疑似密钥文字（图片未脱敏）"

    ocr_text = ext.get("ocrText", "")
    if ocr_text:
        summary += f"\n\n### 提取文字 (本地 Vision OCR)\n```text\n{ocr_text}\n```"

    img_path = safe_cache_image_path(ext.get("imagePath"))
    if img_path:
        summary += f"\n\n图像缓存文件: `{img_path.name}` ({ext.get('imageSizeKb')} KB, {reg.get('compactWidthPx')}x{reg.get('compactHeightPx')})"

    content: List[Dict[str, Any]] = [{"type": "text", "text": summary}]

    if include_image and img_path:
        with open(img_path, "rb") as f:
            b64 = base64.b64encode(f.read()).decode("ascii")
        mime = "image/jpeg" if ext.get("imageFormat") == "jpeg" else "image/png"
        content.append({"type": "image", "data": b64, "mimeType": mime})

    return content


TOOLS: List[Dict[str, Any]] = [
    {
        "name": "get_latest_capture",
        "description": (
            "获取用户最近一次通过 PinPill 划选的屏幕区域上下文（来源 App/窗口、本地 Vision OCR、Token 节省统计）。"
            "默认按智能模式决定是否附带压缩图像，以最大限度节省视觉 Token。"
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "include_image": {
                    "type": "boolean",
                    "description": "是否强制附带图像内容（默认 false：仅在 hybrid/hd 模式下自动附带）。",
                }
            },
            "additionalProperties": False,
        },
    },
    {
        "name": "list_recent_captures",
        "description": "列出最近缓存的划选记录摘要（不含图像数据，零视觉 Token），方便用户引用历史某一次划选。",
        "inputSchema": {
            "type": "object",
            "properties": {
                "limit": {
                    "type": "integer",
                    "minimum": 1,
                    "maximum": 20,
                    "default": 5,
                    "description": "返回记录条数上限（默认 5）。",
                }
            },
            "additionalProperties": False,
        },
    },
    {
        "name": "capture_region",
        "description": "触发一次交互式 macOS 区域划选，完成后自动执行本地 OCR + 敏感脱敏 + 智能压图，并写入滚动缓存（可选同步到通用剪贴板）。",
        "inputSchema": {
            "type": "object",
            "properties": {
                "mode": {
                    "type": "string",
                    "enum": ["auto", "text", "hybrid", "hd"],
                    "default": "auto",
                    "description": "提取模式：auto（默认智能降维）、text（0 视觉 Token）、hybrid（压缩混合包）、hd（高清）。",
                },
                "copy_to_clipboard": {
                    "type": "boolean",
                    "default": True,
                    "description": "是否同步写入 macOS 通用剪贴板。",
                },
                "clipboard_format": {
                    "type": "string",
                    "enum": ["markdown", "text", "image"],
                    "default": "markdown",
                },
            },
            "additionalProperties": False,
        },
    },
    {
        "name": "copy_capture_to_clipboard",
        "description": "将指定 id（默认最新一条）的划选结果以 markdown / text / image 格式独立复制到 macOS 通用剪贴板。",
        "inputSchema": {
            "type": "object",
            "properties": {
                "id": {"type": "string", "description": "可选，划选记录 ID；留空表示最新一条。"},
                "format": {
                    "type": "string",
                    "enum": ["markdown", "text", "image"],
                    "default": "markdown",
                },
            },
            "additionalProperties": False,
        },
    },
]


def tool_error(message: str) -> Dict[str, Any]:
    return {"content": [{"type": "text", "text": f"Error: {message}"}], "isError": True}


def bool_argument(arguments: Dict[str, Any], name: str, default: bool) -> bool:
    value = arguments.get(name, default)
    if not isinstance(value, bool):
        raise ValueError(f"{name} must be a boolean")
    return value


def enum_argument(arguments: Dict[str, Any], name: str, default: str, allowed: set) -> str:
    value = arguments.get(name, default)
    if not isinstance(value, str) or value not in allowed:
        raise ValueError(f"{name} must be one of: {', '.join(sorted(allowed))}")
    return value


def int_argument(arguments: Dict[str, Any], name: str, default: int, minimum: int, maximum: int) -> int:
    value = arguments.get(name, default)
    if isinstance(value, bool) or not isinstance(value, int) or value < minimum or value > maximum:
        raise ValueError(f"{name} must be an integer between {minimum} and {maximum}")
    return value


def handle_tool_call(name: str, arguments: Dict[str, Any]) -> Dict[str, Any]:
    try:
        if not isinstance(arguments, dict):
            return tool_error("arguments must be an object")

        if name == "get_latest_capture":
            data = run_core(["latest"])
            if "error" in data:
                return tool_error(data["error"])
            if not isinstance(data, dict):
                return tool_error("invalid response from pinpill-core")
            mode = data.get("extraction", {}).get("mode", "text_only")
            include_default = mode != "text_only"
            inc = bool_argument(arguments, "include_image", include_default)
            return {"content": format_bundle_content(data, include_image=inc)}

        if name == "list_recent_captures":
            limit = int_argument(arguments, "limit", 5, 1, 20)
            data = run_core(["list", str(limit)])
            if isinstance(data, dict) and "error" in data:
                return tool_error(data["error"])
            lines = []
            for item in data if isinstance(data, list) else []:
                ext = item.get("extraction", {})
                src = item.get("source", {})
                preview = (ext.get("ocrText", "").replace("\n", " "))[:80]
                lines.append(
                    f"- `{item.get('id')}` | {src.get('app')} | mode=`{ext.get('mode')}` | 省 `{ext.get('savedVisionTokens')}` tok | {preview}"
                )
            text = "\n".join(lines) if lines else "暂无划选缓存记录。"
            return {"content": [{"type": "text", "text": text}]}

        if name == "capture_region":
            mode = enum_argument(arguments, "mode", "auto", {"auto", "text", "hybrid", "hd"})
            copy_to_clipboard = bool_argument(arguments, "copy_to_clipboard", True)
            clipboard_format = enum_argument(
                arguments, "clipboard_format", "markdown", {"markdown", "text", "image"}
            )
            cmd = ["capture", "--mode", mode]
            if not copy_to_clipboard:
                cmd.append("--no-clipboard")
            else:
                cmd.extend(["--clipboard-format", clipboard_format])
            data = run_core(cmd)
            if "error" in data:
                return tool_error(data["error"])
            mode = data.get("extraction", {}).get("mode", "text_only")
            return {"content": format_bundle_content(data, include_image=(mode != "text_only"))}

        if name == "copy_capture_to_clipboard":
            capture_id = arguments.get("id")
            if capture_id is not None and (not isinstance(capture_id, str) or not capture_id.strip()):
                raise ValueError("id must be a non-empty string when provided")
            clipboard_format = enum_argument(
                arguments, "format", "markdown", {"markdown", "text", "image"}
            )
            cmd = ["copy"]
            if capture_id:
                cmd.append(capture_id)
            cmd.extend(["--format", clipboard_format])
            data = run_core(cmd)
            if "error" in data:
                return tool_error(data["error"])
            return {"content": [{"type": "text", "text": json.dumps(data, ensure_ascii=False)}]}

        return tool_error(f"Unknown tool: {name}")
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        return tool_error(str(exc))


def send_msg(msg: Dict[str, Any]) -> None:
    sys.stdout.write(json.dumps(msg, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def main() -> None:
    for raw in sys.stdin:
        line = raw.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError:
            continue
        if not isinstance(req, dict):
            continue

        req_id = req.get("id")
        method = req.get("method", "")
        params = req.get("params") or {}

        # Notifications have no id
        if req_id is None:
            continue
        if not isinstance(method, str) or not isinstance(params, dict):
            send_msg(
                {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "error": {"code": -32602, "message": "Invalid params"},
                }
            )
            continue

        if method == "initialize":
            send_msg(
                {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "result": {
                        "protocolVersion": PROTOCOL_VERSION,
                        "capabilities": {"tools": {}},
                        "serverInfo": {"name": "pinpill", "version": SERVER_VERSION},
                    },
                }
            )
        elif method == "tools/list":
            send_msg({"jsonrpc": "2.0", "id": req_id, "result": {"tools": TOOLS}})
        elif method == "tools/call":
            result = handle_tool_call(params.get("name", ""), params.get("arguments") or {})
            send_msg({"jsonrpc": "2.0", "id": req_id, "result": result})
        elif method == "ping":
            send_msg({"jsonrpc": "2.0", "id": req_id, "result": {}})
        else:
            send_msg(
                {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "error": {"code": -32601, "message": f"Method not found: {method}"},
                }
            )


if __name__ == "__main__":
    main()
