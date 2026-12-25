# Plugin short flags can drift from the Lorebin CLI

- TYPE: fact
- CREATED: 2026-12-23T08:15:13.615Z
- UPDATED: 2026-12-23T08:15:13.615Z
- SLUG: short-flag-drift
- FILES: lua/lorebin/arguments.lua, tests/integration.lua
- CONTEXT: tool.lorebin=0.17.3
- ACTION: {"id":"m0yjg18s3abg","action":"create","statement":"efb7ce4660367a7104e20162ef1c3bc52e8ffe470fafd8c0824ce8ab5453ef80","created":{"at":"2026-12-23T08:15:13.615Z","actor":"akc"},"data":{}}
- ACTION: {"id":"s5vqkj50k314","action":"verify","statement":"efb7ce4660367a7104e20162ef1c3bc52e8ffe470fafd8c0824ce8ab5453ef80","created":{"at":"2026-12-23T08:15:16.545Z","actor":"akc"},"completed":{"at":"2026-12-23T08:16:46.251Z","actor":"akc","outcome":"cancelled"},"trigger":{"changed":{"name":"tool.lorebin","value":"0.17.3"}},"data":{}}
- ACTION: {"id":"import-edit-m0yjg18s3abg","action":"edit","statement":"4ca69c8f6825f4b014ee262cb41c81329b4a9bac7d0eb124bba18a7476adcf58","created":{"at":"2026-12-25T10:16:15.683Z","actor":"import"},"data":{"reason":"The text changed outside the timeline. This time records the import. The original edit time and author are unknown."}}

The plugin expands short flags itself through the aliases table in arguments.lua before calling the CLI, so a CLI change does not reach it. Lorebin 0.17.3 uses -a for --append, while the plugin expanded it to --all. The plugin's short flags must be exactly the CLI's. test_matches_cli in tests/integration.lua compares the aliases and commands tables with 'lorebin --help --all' and fails on any difference. It does not compare the long flags of each command, so check those by hand for each CLI release.

## Evidence

Compared the plugin with 'lorebin --help --all' on 0.17.3. The CLI rejects 'list -a' and 'add -e'. Commit 120317f aligned the aliases and the integration suite passed. Before that, the suite also passed on 0.17.3 once its version string was updated, so it did not detect the drift. The later parity test failed as expected when -a was set back to --all.
