# Editing a submitted task's Markdown blocks its acceptance

- TYPE: fact
- CREATED: 2026-12-22T15:45:43.453Z
- UPDATED: 2026-12-22T15:45:43.453Z
- SLUG: submitted-task-lock
- FILES: lua/lorebin/project.lua
- CONTEXT: tool.lorebin=0.17.1
- ACTION: {"id":"w359sbxmpx4j","action":"create","statement":"0d2ac3f4cdca2d2279bcaa9976b0eb2f3218b633810011523fff7737d2d98755","created":{"at":"2026-12-22T15:45:43.453Z","actor":"akc"},"data":{}}

After finish submits a task for human review, any direct edit to RECORD.md makes accept fail with 'Revision changed'. The plugin therefore makes tasks in the submitted and review phases read-only, as it does for claimed tasks.

## Evidence

Reproduced in a scratch project: finish, append a line to RECORD.md, sync, then accept exits with Revision changed. The review phase was inferred from Workflow.zig and not reproduced.
