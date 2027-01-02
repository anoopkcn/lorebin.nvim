# Highlight Lorebin reports in Neovim

- TYPE: task
- STATUS: CLOSED
- CREATED: 2027-01-02T11:10:00.597Z
- UPDATED: 2027-01-02T11:16:12.660Z
- SLUG: highlight-reports
- FILES: lua/lorebin/results.lua, tests/integration.lua, README.md, doc/lorebin.txt
- ACTION: {"id":"31remdt46f7g","action":"create","statement":"69e9f8d5aa65c5dbe6150e90611178a08b7fa36d623825bf1ee180a61ff145de","created":{"at":"2027-01-02T11:10:00.597Z","actor":"akc"},"data":{}}
- ACTION: {"id":"zfpwm43yd9ve","action":"edit","statement":"456f4230c0383e062bfbfc0fad98f007eb86ea676ca94047cd47bac39b58bf8d","created":{"at":"2027-01-02T11:16:09.627Z","actor":"akc"},"data":{}}
- ACTION: {"id":"t7k1ryq7x1gx","action":"close","statement":"456f4230c0383e062bfbfc0fad98f007eb86ea676ca94047cd47bac39b58bf8d","created":{"at":"2027-01-02T11:16:09.627Z","actor":"akc"},"data":{"claim":"c-wjatfnf23w0d","result":"completed"}}
- FILES: syntax/lorebin.vim
- ACTION: {"id":"38skqpw0az3y","action":"edit","statement":"a68dcf408fe03e2fdaa6da5846333c68e7a514b9b3a489d394fff5de3c39920a","created":{"at":"2027-01-02T11:16:12.660Z","actor":"akc"},"data":{}}

The user asked why tree, list and other reports have no colors in Neovim, then asked for highlighting. The CLI only colors terminal output, and the plugin reads it through a pipe. A terminal buffer would shorten the IDs that Enter needs to open a record.

Color the piped text with a syntax file. Follow rule 8y9f2v8xm2dk in the lorebin project: cyan for IDs and slugs, magenta for types, yellow for review headings, gray for labels and hints, and no bold.

## Resolution

Text reports now use the lorebin filetype and syntax/lorebin.vim. IDs, slugs, types, labels, counts, hints, review headings and tree branches have highlight groups that link to standard ones. The report text and Enter are unchanged.
