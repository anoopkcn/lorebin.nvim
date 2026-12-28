# Stop using --all to list answered suggestions

- TYPE: task
- STATUS: CLOSED
- CREATED: 2026-12-28T00:13:28.093Z
- UPDATED: 2026-12-28T00:15:20.586Z
- ORIGIN: p-v7kbfb0561rgjj0a/0t8qb4p1gs4t
- SENDER: lorebin
- SUGGESTION: s-a81m4x9retw8
- ACTION: {"id":"47mvs612dn2h","action":"create","statement":"0db37d8119612854a30740c49fe19b71ef227d0508288217e24b67a920f4720e","created":{"at":"2026-12-28T00:13:28.093Z","actor":"akc"},"source":{"project_id":"p-v7kbfb0561rgjj0a","name":"lorebin","record_id":"0t8qb4p1gs4t"},"data":{"suggestion":"s-a81m4x9retw8"}}
- ACTION: {"id":"gemqjbm9x1fh","action":"edit","statement":"1d5d8883a6d08db9a8d88b08f57212c2f44f644bd17c2db756505dd3cf42e383","created":{"at":"2026-12-28T00:15:20.586Z","actor":"akc"},"data":{}}
- ACTION: {"id":"52ajes7q80my","action":"close","statement":"1d5d8883a6d08db9a8d88b08f57212c2f44f644bd17c2db756505dd3cf42e383","created":{"at":"2026-12-28T00:15:20.586Z","actor":"akc"},"data":{"claim":"c-2f0b34ry2jm7","result":"completed"}}

Lorebin's 'list --all', 'list --inbox --all' and 'list --outbox --all' no longer include accepted, dismissed or withdrawn suggestions. Use 'list --status dismissed' instead. --status now works without --inbox or --outbox, and you can repeat it, as in 'list --status accepted --status dismissed'. The change is not committed or released yet. Lorebin 0.22.1 needs --inbox or --outbox with --status and accepts it only once.

What to change:
- tests/integration.lua runs 'list --inbox --all' and expects a dismissed suggestion. Use 'list --inbox --status dismissed', which works in both versions.
- In lua/lorebin/init.lua, lists_files returns true for 'list --type task --status dismissed'. That command now returns suggestions, which have no files, so return false when --status is set.
- README.md and doc/lorebin.txt say that --all includes archived suggestions. Describe --status instead.
- ID completion reads 'list --all', so it no longer offers answered suggestions. Decide whether 'show' should still offer them.

To check, dismiss a suggestion, then run ':Lorebin list --all' and ':Lorebin list --status dismissed'. Only the second should show it.

## Resolution

Suggestion IDs after 'show s-' and 'recall --similar --id s-' now come from 'list --status' with every status, so answered suggestions still complete. This needs CLI 0.22.2. The plugin also accepts a repeated --status and opens 'list --type task --status dismissed' as a report instead of an unusable quickfix list. The README and help file describe the new behavior. The changes were not committed when this task was closed.
