# Record removal deletes attachments in the plugin with unreleased Lorebin

- TYPE: note
- CREATED: 2026-12-27T01:20:02.498Z
- UPDATED: 2026-12-27T01:20:02.498Z
- CLAIM: c-n43wn3cn1ccg
- PRODUCER: akc
- RUN: c-n43wn3cn1ccg
- EVENT: 2y8zw2n4dvc3
- CHECK: passed
- SOURCE: w8n3bjd9er0a@15b36ccc39029b282e30a9a9ee9294bc313a922c0c735582cd2d628ad305a272
- ACTION: {"id":"2y8zw2n4dvc3","action":"create","statement":"c6a0d965a6a9beed8eb8d61b712cf0a7568ff8405a81d1261ba1b6e9c3a8e329","created":{"at":"2026-12-27T01:20:02.498Z","actor":"akc"},"data":{"producer":"akc","run":"c-n43wn3cn1ccg","event":"2y8zw2n4dvc3"}}

The integration suite passed with a Lorebin build from the uncommitted attachment change on top of commit 0c64f66. That build still reports version 0.22.0. The suite covers the attachment list in the prompt and dry run, attachments kept after a blocked or cancelled removal, and a mention inside another record's attachment, where the reference id is null.

With the released Lorebin 0.22.0 the suite fails in test_remove, because that version does not report mentions inside attachments. A separate script showed that 0.22.0 refuses to remove a record with an attachment. The plugin then reports that Lorebin did not remove the record, although its dry run says Would remove. Release this plugin change with the next Lorebin release, not before.
