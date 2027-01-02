# The Neovim integration suite passes with the Lorebin build that precedes 0.22.6

- TYPE: note
- CREATED: 2027-01-02T10:59:41.813Z
- UPDATED: 2027-01-02T10:59:41.813Z
- FILES: tests/integration.lua
- CONTEXT: tool.neovim=0.13.0
- CONTEXT: tool.lorebin=0.22.5
- COMMAND: nvim --headless -u NONE -i NONE -n -l tests/integration.lua
- CLAIM: c-2nt8nktr0jre
- PRODUCER: akc
- RUN: c-2nt8nktr0jre
- EVENT: qg52p74w1z5v
- CHECK: passed
- SOURCE: z6p9kpjkmrp4@45c039afc28533e6ce486ce5af67ccf68e1b7efafb2c5b78c0f1c1896e964d6e
- ACTION: {"id":"qg52p74w1z5v","action":"create","statement":"749059bb486da7bf8915738a0e6c77bb1b4ed3b6a4fe5de86fa43e2a2cb10454","created":{"at":"2027-01-02T10:59:41.813Z","actor":"akc"},"data":{"command":"nvim --headless -u NONE -i NONE -n -l tests/integration.lua","producer":"akc","run":"c-2nt8nktr0jre","event":"qg52p74w1z5v"}}

The CLI was the local build at zig-out/bin/lorebin in the lorebin checkout, with HEAD at 0cac071. It reports 0.22.5 but already has tree, so the published 0.22.5 should fail the command comparison. That binary was not tested.

Undoing each of these fixes in a copy made the suite fail: joined checkout detection, its offline case, the ls alias, the draft message in a linked worktree, and the buffer check before accepting an edit suggestion. A host that accepts connections but never replies was tried by hand. The record opened read-only after 3.0 seconds.
