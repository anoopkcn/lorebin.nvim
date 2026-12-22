# Editing a submitted task's Markdown blocks its acceptance

- TYPE: fact
- CREATED: 2026-12-22T15:45:43.453Z
- UPDATED: 2026-12-22T15:45:43.453Z
- SLUG: submitted-task-lock
- FILES: lua/lorebin/project.lua
- CONTEXT: tool.lorebin=0.17.1
- ACTION: {"id":"create","action":"create","revision":"071f5b74f5c15067f57679713223adba020a8f042332da72abf5306292bd718e","created":{"at":"2026-12-22T15:45:43.453Z","actor":"akc"},"data":{}}

After finish submits a task for human review, any direct edit to RECORD.md makes accept fail with 'Revision changed'. The plugin therefore makes tasks in the submitted and review phases read-only, as it does for claimed tasks.

## Evidence

Reproduced in a scratch project: finish, append a line to RECORD.md, sync, then accept exits with Revision changed. The review phase was inferred from Workflow.zig and not reproduced.
