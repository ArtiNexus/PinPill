# Release checklist

Use this checklist for every public PinPill release.

1. Confirm scope and review all changes since the previous tag.
2. Run `scripts/check.sh` and the Python MCP tests.
3. Verify `VERSION` follows semantic versioning and is not already tagged.
4. Verify README/architecture claims match the artifacts being shipped.
5. Verify third-party licenses and `THIRD_PARTY_NOTICES.md` are current.
6. Commit all release changes.
7. Create the version tag locally.
8. Add a clean temporary worktree at that tag.
9. In the clean worktree, run `scripts/package_release.sh`.
10. Verify the artifact architecture with `lipo -info`.
11. Verify `CFBundleShortVersionString` equals `VERSION`.
12. Verify `CFBundleVersion` equals `git rev-list --count <tag>`.
13. Verify `codesign --verify --deep --strict`.
14. Verify `dist/SHA256SUMS.txt`.
15. Push `main` and the tag, create the GitHub Release, and upload the clean
    worktree artifacts plus checksums.
16. Confirm the tag-triggered GitHub Actions test and package jobs succeed.

Do not build a public asset from an unrelated dirty worktree, and do not
silently overwrite an already-published release asset. If a release needs a
correction, publish the next patch version.
