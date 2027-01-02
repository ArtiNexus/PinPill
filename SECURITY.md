# Security Policy

## Supported Versions

PinPill is pre-1.0. Security fixes are applied to the latest `main` branch.

## Reporting a Vulnerability

Do not open a public issue for a vulnerability or a privacy leak involving screenshots, OCR text, clipboard data, or local paths.

Use GitHub's **Report a vulnerability** private security advisory flow for this repository. Include:

- affected version or commit;
- steps to reproduce;
- impact;
- any suggested mitigation.

## Security Model and Limits

- PinPill does not include telemetry or automatic cloud uploads.
- Screen capture, OCR, secret redaction, image compression, and cache management run locally.
- The redaction pass applies only to recognized OCR text. Image pixels are not redacted.
- The "text-only" mode does not send an image to an AI client, but it still stores a small local UI thumbnail.
- Auto-send is disabled by default. When enabled, PinPill requires a supported target, new-chat evidence, and verified pasted content before pressing Return.
- To restore the user's clipboard after an AI handoff, PinPill temporarily
  snapshots general pasteboard contents in memory. It does not log or transmit
  that snapshot, and restores it only if the clipboard was not changed by the
  user in the meantime. The snapshot may include sensitive clipboard data; use
  auto-send with an appropriately cleared clipboard when handling secrets.
- The Google search route sends the selected OCR text to Google when the user chooses that target.
- MCP clients that receive access to PinPill can request the latest capture and can trigger a new interactive capture.
- Release builds without Developer ID notarization require macOS Gatekeeper confirmation on first launch.

Please do not include real credentials, private screenshots, personal file paths, or clipboard contents in reports or test fixtures.
