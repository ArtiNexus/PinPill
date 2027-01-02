# Contributing

## Development

Requirements:

- macOS 14 or newer
- Xcode Command Line Tools
- Python 3

Run the full local gate before opening a pull request:

```bash
./scripts/check.sh
python3 -m unittest discover -s tests -p "test_*.py"
```

Release packaging:

```bash
./scripts/package_release.sh
```

Current public releases are Intel x86_64 only. Universal packaging is paused
until the arm64 build and release path are validated. See
[docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md) before tagging a release.

## Privacy Rules for Contributions

Never commit:

- real screenshots from your desktop;
- OCR text containing private information;
- clipboard contents;
- absolute home-directory paths;
- credentials, tokens, signing certificates, or keychain passwords;
- third-party app icon files unless their redistribution license is documented.

Use synthetic fixtures and the scripts in `tools/` to regenerate documentation screenshots.

## Pull Requests

- Keep one concern per change.
- Add or update tests for storage, redaction, auto-send, and MCP path handling changes.
- Describe any user-visible permission, privacy, or data-retention impact.
- Preserve the existing visual language unless the change explicitly targets UI design.
