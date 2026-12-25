# Support every Lorebin CLI command through :Lorebin

- TYPE: rule
- CREATED: 2026-12-23T08:15:13.673Z
- UPDATED: 2026-12-23T08:15:13.673Z
- SLUG: full-command-coverage
- FILES: lua/lorebin/arguments.lua
- SUBJECT: plugin.commands
- ACTION: {"id":"jx3yb31j17v6","action":"create","statement":"166c8de013036e8871c2c51c2f14c036450d7a1bec8c1863da507dfbae0d818d","created":{"at":"2026-12-23T08:15:13.673Z","actor":"akc"},"data":{}}

The :Lorebin command accepts every CLI command, including serve and completion. When the CLI adds a command, add it to the plugin.

## Rationale

The user asked for :Lorebin to support all CLI commands on 2026-12-23 and approved the change in commit 120317f. The plugin previously refused serve and completion.
