# The Neovim integration suite passes with Lorebin 0.22.0

- TYPE: note
- CREATED: 2026-12-27T00:27:17.198Z
- UPDATED: 2026-12-27T00:27:17.198Z
- FILES: tests/integration.lua, lua/lorebin/arguments.lua
- ASSESSES: jx3yb31j17v6
- SOURCE: m0yjg18s3abg
- CONTEXT: tool.lorebin=0.22.0
- CONTEXT: tool.neovim=0.13.0
- COMMAND: nvim --headless -u NONE -i NONE -n -l tests/integration.lua
- ACTION: {"id":"akmjddzryc5x","action":"create","statement":"e745a21c65d96cab46b162f64254d9e1679bc2d0c2b5169dfd7b0de726b45a38","created":{"at":"2026-12-27T00:27:17.198Z","actor":"akc"},"data":{"command":"nvim --headless -u NONE -i NONE -n -l tests/integration.lua"}}

The suite first failed on missing add flags. With the plugin updated for JSON version 4, test_matches_cli passed for commands, short aliases and the long options in command and view help. That comparison checks option names. The workflow tests also check how flags take values, including add --check passed with --claim and timeline --release HOLD. The run covered HTTP and Unix socket checkouts, draft publication and discard, and blocked removal of a replacement without a confirmation prompt.
