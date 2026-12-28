# Complete --message for project --connect

- TYPE: task
- STATUS: CLOSED
- CREATED: 2026-12-28T00:13:28.101Z
- UPDATED: 2026-12-28T00:16:38.921Z
- ORIGIN: p-v7kbfb0561rgjj0a/8cb50j52gp9h
- SENDER: lorebin
- SUGGESTION: s-wbgq7g77cghe
- ACTION: {"id":"v2mmw2tqmf34","action":"create","statement":"b21afd1cd530f494409580b2363f78325aa75769932059d1c26319259ee34dce","created":{"at":"2026-12-28T00:13:28.101Z","actor":"akc"},"source":{"project_id":"p-v7kbfb0561rgjj0a","name":"lorebin","record_id":"8cb50j52gp9h"},"data":{"suggestion":"s-wbgq7g77cghe"}}
- ACTION: {"id":"kq3w35yfaxda","action":"edit","statement":"cbb3a6fd02fe714195719f18da2fb69145964806595a7902309bac5467e6eba8","created":{"at":"2026-12-28T00:15:20.605Z","actor":"akc"},"data":{}}
- ACTION: {"id":"5va7n4h7hn5c","action":"close","statement":"cbb3a6fd02fe714195719f18da2fb69145964806595a7902309bac5467e6eba8","created":{"at":"2026-12-28T00:15:20.605Z","actor":"akc"},"data":{"claim":"c-shm5yxwdbyca","result":"completed"}}
- ACTION: {"id":"t1rncywwws35","action":"edit","statement":"8a914c3a97ded99c1ba56d70477f7851695c2465ccbbd8fcffd8c1493abf21a2","created":{"at":"2026-12-28T00:16:38.921Z","actor":"akc"},"data":{}}

Lorebin adds 'project --connect PROJECT --message TEXT', which describes in one line what a project uses from another. The '-m' alias works too. The change is not committed or released yet, so 0.22.1 rejects the option.

In lua/lorebin/arguments.lua, 'project' accepts no options besides its actions. Add '--message' there so that completion offers it.

Two outputs also gain fields. 'project --connections --json' adds .result.connections, and 'finish --json' adds .dependents beside .result. Existing fields stay the same. Without --json, 'finish' can print a short reminder on stderr after it succeeds, so check that the plugin does not show it as an error.

To check, complete 'project --connect PROJECT --' and look for '--message', then finish a task in a project whose connected project describes a use.

## Resolution

The plugin completes --message and -m for project, and the integration suite saves a description and reads it back with project --connections. The changes were not committed when this task was closed.

## Findings

Finishing a task from Neovim on 2026-12-28 showed no error when a connected project had described its use. The plugin runs finish with --json, so the CLI does not print the reminder and the plugin does not show .dependents either. Neovim users therefore do not see which projects depend on theirs.
