#!/usr/bin/env python3
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
MCP_FILE = ROOT / "mcp" / "pinpill_mcp.py"

spec = importlib.util.spec_from_file_location("pinpill_mcp", MCP_FILE)
pinpill_mcp = importlib.util.module_from_spec(spec)
assert spec.loader is not None
spec.loader.exec_module(pinpill_mcp)


class McpToolValidationTests(unittest.TestCase):
    def test_invalid_limit_is_rejected_without_calling_core(self):
        with mock.patch.object(pinpill_mcp, "run_core") as run_core:
            result = pinpill_mcp.handle_tool_call("list_recent_captures", {"limit": 999})
        self.assertTrue(result["isError"])
        run_core.assert_not_called()

    def test_boolean_is_not_accepted_as_integer_limit(self):
        result = pinpill_mcp.handle_tool_call("list_recent_captures", {"limit": True})
        self.assertTrue(result["isError"])

    def test_invalid_capture_mode_is_rejected(self):
        result = pinpill_mcp.handle_tool_call("capture_region", {"mode": "raw"})
        self.assertTrue(result["isError"])

    def test_invalid_copy_id_is_rejected(self):
        result = pinpill_mcp.handle_tool_call("copy_capture_to_clipboard", {"id": "  "})
        self.assertTrue(result["isError"])

    def test_valid_list_call_uses_shared_core_contract(self):
        sample = [
            {
                "id": "cap_demo",
                "source": {"app": "Finder"},
                "extraction": {
                    "mode": "text_only",
                    "ocrText": "demo text",
                    "savedVisionTokens": 123,
                },
            }
        ]
        with mock.patch.object(pinpill_mcp, "run_core", return_value=sample) as run_core:
            result = pinpill_mcp.handle_tool_call("list_recent_captures", {"limit": 3})
        self.assertNotIn("isError", result)
        self.assertIn("cap_demo", result["content"][0]["text"])
        run_core.assert_called_once_with(["list", "3"])

    def test_unknown_tool_returns_structured_error(self):
        result = pinpill_mcp.handle_tool_call("not_a_tool", {})
        self.assertTrue(result["isError"])
        self.assertIn("Unknown tool", result["content"][0]["text"])

    def test_non_object_arguments_return_structured_error(self):
        result = pinpill_mcp.handle_tool_call("list_recent_captures", ["not", "an", "object"])
        self.assertTrue(result["isError"])
        self.assertIn("arguments must be an object", result["content"][0]["text"])

    def test_invalid_latest_core_response_returns_structured_error(self):
        with mock.patch.object(pinpill_mcp, "run_core", return_value=["unexpected"]):
            result = pinpill_mcp.handle_tool_call("get_latest_capture", {})
        self.assertTrue(result["isError"])
        self.assertIn("invalid response", result["content"][0]["text"])

    def test_image_path_outside_cache_is_never_read(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            outside = tmp_path / "outside-secret.txt"
            outside.write_bytes(b"secret")
            bundle = {
                "id": "cap_demo",
                "source": {"app": "Demo"},
                "region": {},
                "extraction": {
                    "mode": "hybrid",
                    "ocrText": "synthetic",
                    "imagePath": str(outside),
                    "imageFormat": "jpeg",
                },
            }
            with mock.patch.dict(
                os.environ,
                {"PINPILL_CACHE_DIR": str(tmp_path / "cache")},
                clear=False,
            ):
                content = pinpill_mcp.format_bundle_content(bundle, include_image=True)
        self.assertEqual(len(content), 1)
        self.assertNotIn("outside-secret.txt", content[0]["text"])

    def test_cache_image_path_is_sanitized_to_basename(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            images = tmp_path / "cache" / "images"
            images.mkdir(parents=True)
            image = images / "cap_demo.jpg"
            image.write_bytes(b"image")
            bundle = {
                "id": "cap_demo",
                "source": {"app": "Demo"},
                "region": {"compactWidthPx": 100, "compactHeightPx": 50},
                "extraction": {
                    "mode": "hybrid",
                    "ocrText": "synthetic",
                    "imagePath": str(image),
                    "imageFormat": "jpeg",
                },
            }
            with mock.patch.dict(
                os.environ,
                {"PINPILL_CACHE_DIR": str(tmp_path / "cache")},
                clear=False,
            ):
                content = pinpill_mcp.format_bundle_content(bundle, include_image=True)
        self.assertEqual(len(content), 2)
        self.assertIn("cap_demo.jpg", content[0]["text"])
        self.assertNotIn(str(tmp_path), content[0]["text"])


class McpProtocolTests(unittest.TestCase):
    def test_initialize_and_tools_list(self):
        proc = subprocess.Popen(
            [sys.executable, str(MCP_FILE)],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        try:
            requests = [
                {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
                {"jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": {}},
                {"jsonrpc": "2.0", "id": 3, "method": "ping", "params": {}},
            ]
            payload = "".join(json.dumps(item) + "\n" for item in requests)
            stdout, stderr = proc.communicate(payload, timeout=5)
        finally:
            if proc.poll() is None:
                proc.kill()
        self.assertEqual(proc.returncode, 0, stderr)
        responses = [json.loads(line) for line in stdout.splitlines() if line.strip()]
        self.assertEqual([item["id"] for item in responses], [1, 2, 3])
        self.assertEqual(responses[0]["result"]["serverInfo"]["name"], "pinpill")
        self.assertGreaterEqual(len(responses[1]["result"]["tools"]), 4)
        self.assertEqual(responses[2]["result"], {})

    def test_invalid_params_do_not_crash_server(self):
        proc = subprocess.Popen(
            [sys.executable, str(MCP_FILE)],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        try:
            requests = [
                {"jsonrpc": "2.0", "id": 1, "method": "ping", "params": ["bad"]},
                {"jsonrpc": "2.0", "id": 2, "method": "ping", "params": {}},
            ]
            payload = "".join(json.dumps(item) + "\n" for item in requests)
            stdout, stderr = proc.communicate(payload, timeout=5)
        finally:
            if proc.poll() is None:
                proc.kill()
        self.assertEqual(proc.returncode, 0, stderr)
        responses = [json.loads(line) for line in stdout.splitlines() if line.strip()]
        self.assertEqual(len(responses), 2)
        self.assertEqual(responses[0]["error"]["code"], -32602)
        self.assertEqual(responses[1]["result"], {})


if __name__ == "__main__":
    unittest.main()
