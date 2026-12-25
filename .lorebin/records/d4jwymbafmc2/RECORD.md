# Open GitHub repository links and section anchors with gf in Lorebin records

- TYPE: task
- STATUS: CLOSED
- CREATED: 2026-12-16T19:55:09.402Z
- UPDATED: 2026-12-16T20:00:34.949Z
- SUGGESTION: s-mhfz4ky1qxh6
- FILES: plugin/lorebin.lua
- FILES: lua/lorebin/links.lua
- FILES: tests/integration.lua
- FILES: README.md
- FILES: doc/lorebin.txt
- VERIFIED: 2026-12-16
- ACTION: {"id":"d4jwymbafmc2","action":"create","statement":"2ec2ed5f3df1ebb82ba106e2fffc00c6e43fbc5efbd98609873cc81ea2f8f3b3","created":{"at":"2026-12-16T19:55:09.402Z"},"data":{}}
- ACTION: {"id":"import-d4jwymbafmc2","action":"close","statement":"2ec2ed5f3df1ebb82ba106e2fffc00c6e43fbc5efbd98609873cc81ea2f8f3b3","created":{"at":"2026-12-25T10:16:15.683Z","actor":"import"},"data":{"result":"unknown","reason":"The task was closed before import. The original closure time and outcome are unknown."}}

In a Lorebin record, pressing `gf` on a GitHub repository link should open the file in the record's checkout. If the destination includes a heading fragment, jump to that heading. Keep the Markdown unchanged so the links still work on GitHub.

## Reproduce

In a temporary Git checkout, create `docs/guide.md` with a `## Setup` heading and `data/results.csv`. Put these links in a Lorebin record.

```markdown
[Setup](/docs/guide.md#setup)
[Results](/data/results.csv)
```

Open the record in Neovim, place the cursor on each destination and press `gf`. I reproduced E447 on Neovim 0.13 with equivalent links. Neovim treats the leading slash as the filesystem root and includes the fragment in the filename. A buffer-local `includeexpr` that removed the slash and fragment opened both files from the repository root, but it did not jump to the heading.

## Checks

- Test records opened directly and through the plugin. Change Neovim's working directory to another checkout and verify that both files still open in the record's own repository.
- Test a Lorebin project in a Git subdirectory. Resolve the leading slash from the Git root and preserve the working directory.
- Verify that the first link lands on the Setup heading and the second opens the CSV. Handle a missing heading without losing the destination file.
- Keep ordinary `gf` behavior for relative attachment links, normal file paths and buffers outside Lorebin records.

## Progress

I reproduced E447 on the guide link before the change. The new buffer-local `gf` mapping resolves repository links from the Git root above the record and uses the Neovim Markdown parser to find headings. The original source record now opens the comparison procedure at line 85 and the trials CSV in the same checkout.

## Verification

The headless integration suite passed with Neovim 0.13.0 and Lorebin 0.12.0. It opened records directly and with `:Lorebin edit` in projects at the Git root and in a subdirectory while another checkout was the working directory. It checked the CSV, ordinary paths, relative attachments, encoded filenames, duplicate and missing headings, code fences, missing files and paths outside the checkout. The Markdown and working directory stayed unchanged. The help tags and `git diff --check` also passed. The shared registry has several checkouts for the source project. I confirmed the origin in `../lorebin` and ran `lorebin doctor` successfully in a temporary registry containing both projects.

## Verification conditions (2026-12-16T20:00:34.949Z)

- Observed platform: aarch64-macos
- Observed commit: db7eb919424a7c12eb04bc89be7b8f02475ae8c3
- Observed local edits: yes
- Supplied tool: nvim=0.13.0
- Supplied tool: lorebin=0.12.0
- Supplied input: plugin/lorebin.lua
- Supplied input: lua/lorebin/links.lua
- Supplied input: tests/integration.lua
