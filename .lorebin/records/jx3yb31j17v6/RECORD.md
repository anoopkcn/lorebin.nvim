# Support every Lorebin CLI command through :Lorebin

- TYPE: rule
- CREATED: 2026-12-23T08:15:13.673Z
- UPDATED: 2026-12-23T08:15:13.673Z
- SLUG: full-command-coverage
- FILES: lua/lorebin/arguments.lua
- SUBJECT: plugin.commands
- ACTION: {"id":"create","action":"create","revision":"e1da353d0f5c2d986109f250397583ac1eec29b4bf34be42e88d0d255762e940","created":{"at":"2026-12-23T08:15:13.673Z","actor":"akc"},"data":{}}

The :Lorebin command accepts every CLI command, including serve and completion. When the CLI adds a command, add it to the plugin.

## Rationale

The user asked for :Lorebin to support all CLI commands on 2026-12-23 and approved the change in commit 120317f. The plugin previously refused serve and completion.
