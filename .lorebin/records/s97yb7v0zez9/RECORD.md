# Accept the new --line option of lorebin completion

- TYPE: task
- STATUS: CLOSED
- CREATED: 2026-12-28T00:13:28.081Z
- UPDATED: 2026-12-28T00:15:20.559Z
- ORIGIN: p-v7kbfb0561rgjj0a/b89chv8kdtya
- SENDER: lorebin
- SUGGESTION: s-dzjggq2y5vxz
- ACTION: {"id":"s97yb7v0zez9","action":"create","statement":"155c6519ff9b2c6d68feadfb634faf24972bd3c1e30f152669e376a5fc27f5a0","created":{"at":"2026-12-28T00:13:28.081Z","actor":"akc"},"source":{"project_id":"p-v7kbfb0561rgjj0a","name":"lorebin","record_id":"b89chv8kdtya"},"data":{"suggestion":"s-dzjggq2y5vxz"}}
- ACTION: {"id":"nq6fvp9q5y9j","action":"edit","statement":"bd8392b04a50c19dac28444fbd353363acf7a239801c103935bb58a9e5b69dc7","created":{"at":"2026-12-28T00:15:20.559Z","actor":"akc"},"data":{}}
- ACTION: {"id":"771pbp62vd4w","action":"close","statement":"bd8392b04a50c19dac28444fbd353363acf7a239801c103935bb58a9e5b69dc7","created":{"at":"2026-12-28T00:15:20.559Z","actor":"akc"},"data":{"claim":"c-9xtbrgebcjpb","result":"completed"}}

The next Lorebin release adds `lorebin completion SHELL --line TEXT`, which returns suggestions for a partly typed command. The integration test compares each command's flags with `lorebin help NAME --json`, so it will fail for `completion` until the plugin lists `--line`. This was found by reading the test, not by running it.

With `--json`, the result has `.result.mode` and `.result.items` with a `value` and a `note`. The plugin could use it for IDs, tags, projects and sections instead of its own lookups.

## Resolution

The plugin lists --line for completion and offers no file name after it. The published 0.22.2 CLI does not have this option yet, so the flag comparison in the integration suite needs the next release or a build from Lorebin commit 8c259af. The changes were not committed when this task was closed.
