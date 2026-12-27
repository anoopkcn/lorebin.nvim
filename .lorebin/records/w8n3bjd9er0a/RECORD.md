# Stop treating attachments as removal blockers

- TYPE: task
- STATUS: CLOSED
- CREATED: 2026-12-27T01:18:46.604Z
- UPDATED: 2026-12-27T01:20:02.526Z
- ORIGIN: p-v7kbfb0561rgjj0a/bsj511ejvs6h
- SENDER: lorebin
- SUGGESTION: s-pwjgwxcd5btv
- ACTION: {"id":"w8n3bjd9er0a","action":"create","statement":"89d7af9e25ef447ee36fe0748791be981b687d6add108feeb53474c7f94d393a","created":{"at":"2026-12-27T01:18:46.604Z","actor":"akc"},"source":{"project_id":"p-v7kbfb0561rgjj0a","name":"lorebin","record_id":"bsj511ejvs6h"},"data":{"suggestion":"s-pwjgwxcd5btv"}}
- ACTION: {"id":"e0tskr880qxk","action":"close","statement":"89d7af9e25ef447ee36fe0748791be981b687d6add108feeb53474c7f94d393a","created":{"at":"2026-12-27T01:20:02.526Z","actor":"akc"},"data":{"claim":"c-n43wn3cn1ccg","result":"completed"}}

In the next Lorebin release, remove deletes a record's attachments. The attachments list in the removal report names what will be deleted and no longer blocks. show_removal_blockers in lua/lorebin/results.lua still adds each attachment to quickfix and stops the removal. List them in the confirmation prompt instead, and update the README and doc/lorebin.txt. References whose id is null can now point to attachments of other records.
