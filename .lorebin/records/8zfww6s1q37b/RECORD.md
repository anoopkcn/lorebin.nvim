# The Neovim integration suite passes with Lorebin 0.22.2 except completion --line

- TYPE: note
- CREATED: 2026-12-28T00:15:14.941Z
- UPDATED: 2026-12-28T00:15:14.941Z
- FILES: tests/integration.lua, lua/lorebin/arguments.lua
- SOURCE: s97yb7v0zez9
- SOURCE: v2mmw2tqmf34
- CONTEXT: tool.lorebin=0.22.2
- CONTEXT: tool.neovim=0.13.0
- COMMAND: nvim --headless -u NONE -i NONE -n -l tests/integration.lua
- CLAIM: c-2f0b34ry2jm7
- PRODUCER: akc
- RUN: c-2f0b34ry2jm7
- EVENT: 8zfww6s1q37b
- CHECK: passed
- SOURCE: 47mvs612dn2h@c4c87f0a098b59135eb80ba8d9353eaf3fcd420eaa5f2f2f25af513f430decc1
- ACTION: {"id":"8zfww6s1q37b","action":"create","statement":"90c197d734151540f0b58e1c648700f20f9f825816450ed95522724033f6c4ce","created":{"at":"2026-12-28T00:15:14.941Z","actor":"akc"},"data":{"command":"nvim --headless -u NONE -i NONE -n -l tests/integration.lua","producer":"akc","run":"c-2f0b34ry2jm7","event":"8zfww6s1q37b"}}

The full suite passed with a CLI built from Lorebin commit 8c259af, which reports version 0.22.2 but already has completion --line. The published 0.22.2 macOS binary lacks --line, so the unmodified suite stops at the completion flag comparison. A copy of the suite without the two --line checks passed with that binary.
