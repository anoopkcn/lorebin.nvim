# lorebin.nvim

Run [Lorebin](https://github.com/anoopkcn/lorebin) in Neovim. Replace `lorebin` with `:Lorebin` in a CLI command. The plugin opens records as editable Markdown files, puts locations in quickfix and shows reports in read-only splits.

## Install

You need Neovim 0.13 or later and the Lorebin 0.14.0 CLI on your `PATH`. If you already use Lorebin, read the [upgrade guide](https://github.com/anoopkcn/lorebin/blob/v0.14.0/UPGRADING.md) before switching binaries.

To install with Git, add this line to `init.lua` and restart Neovim.

```lua
vim.pack.add({ "https://github.com/anoopkcn/lorebin.nvim" })
```

For a local checkout, add the plugin directory to your runtime path instead.

```lua
vim.opt.runtimepath:prepend(vim.fn.expand("~/develop/lorebin.nvim"))
```

Run `:helptags ~/develop/lorebin.nvim/doc` once for a local checkout. Run `:help lorebin` for the plugin guide and `:Lorebin version` to check the executable.

## Save what you learn

Run `:Lorebin init` in the project root if the project has no `.lorebin/` directory. In an existing checkout, run `:Lorebin sync` after pulling changes.

```vim
:Lorebin remember "The cache is empty after a restart" --slug empty-cache --file src/main.lua
:Lorebin record edit empty-cache --append Findings -m "A warm cache starts in 90 ms."
:Lorebin search "empty cache" --brief
:Lorebin show empty-cache --brief
:Lorebin record edit empty-cache
:Lorebin ref empty-cache
```

`:Lorebin remember` opens the new record. `:Lorebin record edit ID` opens an existing one. Save your changes with `:write` before updating the record through the CLI. The plugin checks the loaded buffer and record revision before writing and reloads the buffer on success.

Use a slug, a unique prefix or a full 12-character ID such as `k7mx4p9q2v8d`. Keep full IDs in lasting references. Use `PROJECT/ID` or `PROJECT/SLUG` to identify a record across projects. To edit a record in another checkout, select it with `--root DIR`.

## Work on a task

```vim
:Lorebin work add "Investigate slow startup" --slug slow-start --file src/main.lua
:Lorebin work list --ready
:Lorebin work claim slow-start
:Lorebin work report CLAIM --check passed -m "Startup took 90 ms with a cold cache."
:Lorebin work finish CLAIM -m "The cache now loads before the first request."
```

`:Lorebin work add` opens the new task. `:Lorebin work claim` opens the claimed task and reports the claim ID, which starts with `a-`. Without a task, it claims the next ready one. Press `Tab` after `work report`, `work renew`, `work release` or `work finish` to complete your claims. `:Lorebin work list --mine` shows them in quickfix.

A claim lasts 15 minutes. Extend it with `:Lorebin work renew CLAIM` or give the task back with `:Lorebin work release CLAIM`. `:Lorebin work report` saves an observation for the attempt and opens it. `:Lorebin work finish` closes the task and adds your message as its resolution. Use `:Lorebin work reopen TASK` to open a closed task again.

**A claimed task is read-only in Neovim.** Lorebin ties a claim to the task's revision, so editing the Markdown would invalidate the claim. Record progress with `work report` and the outcome with `work finish`. The plugin unlocks the buffer when you finish or release the claim with `:Lorebin`. If the claim ends another way, run `:edit` to check again.

## Follow repository links

In a record, place the cursor on `/docs/guide.md#setup` in `[Setup](/docs/guide.md#setup)` and press `gf`. Neovim opens `docs/guide.md` in the record's Git checkout and jumps to the Setup heading. If the heading is missing, the file stays open and Neovim shows a warning.

The leading slash refers to the Git root even when the Lorebin project is in a subdirectory. You can open the record directly or with `:Lorebin record edit ID`. The plugin leaves the Markdown and working directory unchanged. Relative attachments and plain file paths still use Neovim's normal `gf`.

## Enter commands

Run `:Lorebin` to see the CLI menu. Use `:Lorebin help remember`, `:Lorebin help work claim` or `:Lorebin record verify --stale --help` for a command's options. A group name alone, such as `:Lorebin work`, lists its commands. Press `Tab` to complete commands, flags, types and IDs. Press `Enter` in quickfix to open a result and `q` to close a report.

Quote each argument that contains spaces. Single quotes, double quotes and backslash escapes work without running a shell. Flags can precede or follow positional arguments. Use `--` before literal values that start with a dash.

```vim
:Lorebin remember "Review the docs" --tag docs --file "docs/quick tour.md"
:Lorebin work add --check "Review the docs"
:Lorebin remember --type decision -- "--tag is slow"
:Lorebin search -- --json
:Lorebin --root "../other project" record list --json
```

The plugin uses the nearest `.lorebin/` above the current file, or the working directory for an unnamed buffer. Use `--root DIR` to select a checkout explicitly. `:Lorebin init` and `:Lorebin project join` use the working directory. `--json` opens the CLI's JSON response in a split.

Put `--agent NAME` and `--request-id KEY` after the command, as in `:Lorebin work claim --agent pat`. The plugin ignores `--quiet`. Run `lorebin serve` and `lorebin completion` in a terminal.

Neovim can supply the current file, line number or buffer contents.

- Run [`:Lorebin recall`](#recall-evidence-and-review-changes) to trace the line under the cursor.
- Use `%` as a file argument, as in `:Lorebin search --file %` or `:Lorebin record edit empty-cache --add-file %`. `--line %` means the cursor line of the current file and `--line %:23` means line 23.
- Use `--stdin` to read the current buffer or a line range. For example, `:1,3Lorebin record edit empty-cache --append Findings --stdin` appends lines 1 through 3.
- Use `-e` or `--edit` with `remember`, `work add`, `work report`, `work finish` or `proposal send` to draft the body in Neovim. Write the draft to submit it or discard it with `:bwipeout!`.

## Browse records

| Command | Result |
|---|---|
| `:Lorebin list` | An overview of work, proposals, drafts and records in a split. |
| `:Lorebin work list` | Open tasks and their claims in quickfix. Use `--ready` for unclaimed tasks with no open prerequisites or `--mine` for your claims. |
| `:Lorebin record list` | Current records in quickfix, newest first. |
| `:Lorebin record list --all --updated` | All records, including superseded ones, sorted by the displayed update time. |
| `:Lorebin record list --type decision` | Current decisions and any competing replacements. |
| `:Lorebin show ID` | A summary of a record, proposal, draft, claim or project. Use `--brief` for a short summary, `--full` for the complete item or `--format markdown` for the stored Markdown. |
| `:Lorebin record history ID` | Saved revisions. Read one with `:Lorebin show ID --revision HASH --format markdown`. |
| `:Lorebin search --similar "Slow startup" --file src/main.lua` | Related records and pending proposals. |
| `:Lorebin search --similar --id ID` | Related work based on a record or proposal's title and files. |
| `:Lorebin explain ID` | The records and earlier decisions behind a record. Use `--reverse` for the work and choices it affects. |
| `:Lorebin resolve SUBJECT --when KEY=VALUE` | The decision that applies to a subject under these conditions. |
| `:Lorebin ref ID` | References in source files and records in this checkout. |
| `:Lorebin doctor` | Broken links, cycles, invalid or competing replacements and closed tasks with unfinished next steps. |
| `:Lorebin status` | The mode, project, worker name and counts of open and claimed tasks. |

`remember` saves a finding by default. Use `--type observation`, `--type decision` or `--type constraint` for the other kinds. Add links with `--based-on ID`, `--source ID`, `--origin PROJECT/ID` or `--supersedes ID`. Use `work add TITLE --depends-on ID` to name a prerequisite. With `--check`, Lorebin looks for likely duplicates first. If it finds matches, the plugin lists them and nothing is saved.

## Search across projects

`:Lorebin search QUERY` lists ranked passages in quickfix and explains why each record matched. A match on a superseded record leads to its current replacements. Use `:Lorebin record list --all` and `:Lorebin show ID` to inspect earlier records.

```vim
:Lorebin search --file %
:Lorebin search "slow startup" --local --file "src/test file.lua"
:Lorebin search "slow startup" --connected --depth 2
:Lorebin search "slow startup" --project docs --brief --limit 10
:Lorebin search "slow startup" --global --max-bytes 16000
```

With a query and a file, results can match either one. The quickfix title reports any omitted passages. Use `--brief` for IDs and titles only. The `--max-bytes` option applies only to passages.

Use `:Lorebin project list` for registered projects and `:Lorebin project connections` for connections. Run `:Lorebin project connect PROJECT` to enable a connection. Check the default search scope with `:Lorebin project scope`.

## Recall evidence and review changes

Place the cursor on a line in a project file and run `:Lorebin recall`. The plugin opens a read-only split with matching local records and Git history when available. Press `q` to return to the file.

For example, with the cursor on line 23 of `src/main.lua`, `:Lorebin recall` runs the equivalent of `lorebin recall --line src/main.lua:23`. Lorebin reads the file on disk. Use `:write` first if you want the report to reflect unsaved edits.

| Command | What it checks |
|---|---|
| `:Lorebin recall --line %:23` | Line 23 of the current file, wherever the cursor is. |
| `:Lorebin recall --line src/main.lua:23` | Line 23 of a file relative to the project root. |
| `:Lorebin recall --file %` | Records associated with the current file. |
| `:Lorebin recall "slow startup"` | Evidence and decisions that match the text. Add `--connected` to include enabled connections. |
| `:Lorebin review` | Unstaged changes to tracked files. |
| `:Lorebin review --staged` | Changes staged for the next commit. |
| `:Lorebin review --commit HEAD` | The latest commit on the current branch. Use a commit hash to inspect another commit. |

Use `:Lorebin show ID` to check a cited record. See `:help lorebin-recall` for the Neovim shortcut and `:Lorebin help recall` for the CLI options.

## Record a check and decide what to retest

After you run a check, save the result and the conditions that mattered.

```vim
:Lorebin record edit empty-cache --append Verification -m "Startup took 90 ms with a cold cache."
:Lorebin record verify empty-cache --now --input src/main.lua --dependency sqlite=3.55
:Lorebin record verify --stale --dependency sqlite=3.56
:Lorebin record verify empty-cache --dependency sqlite=3.56
```

`:Lorebin record verify ID --now` records the UTC time, platform and available Git state. Repeat `--tool NAME=VERSION`, `--dependency NAME=VERSION` or `--input PATH` as needed, and supply all of them again on each check. You can also use `--verified now` with `remember`, `work add` or `record edit`. Use `--verified YYYY-MM-DD` for a date alone.

`:Lorebin record verify --stale` lists records with changed conditions in this checkout. Add `--since REV` to require an input that differs from a Git revision. Use `record verify ID` without `--now` to inspect one record. You supply the current versions. These reports do not run the checks or update the records.

## Keep private drafts

Add `--draft` to `remember`, `work add` or `record edit` to save a change in this checkout without publishing it. The plugin reports the draft ID, which starts with `d-`.

| Command | What it does |
|---|---|
| `:Lorebin draft list` | List the drafts in this checkout. |
| `:Lorebin show ID` | Read a draft. |
| `:Lorebin draft edit ID --title "New title"` | Change a draft's title, or its body with `-m`. |
| `:Lorebin draft submit ID` | Save the draft as a record and open it. Add `--propose` to send a new draft for review instead. |
| `:Lorebin draft discard ID` | Delete the draft. |

A draft made with `record edit ID --draft` changes that record when you submit it. Save any edits to the record first. Submission fails if the record changed after you made the draft.

## Review proposals

| Command | What it does |
|---|---|
| `:Lorebin remember "The cache is empty" --propose --check` | Propose a finding for this project after checking for duplicates. Use `work add TITLE --propose` for a task. |
| `:Lorebin proposal send PROJECT "Check startup" --source ID -m "The cache is empty."` | Send a proposal to a directly connected project. Supply a local source ID and a body. |
| `:Lorebin proposal list` | List pending incoming proposals. Use `--sent` or `--both` for sent ones, `--all` to include completed items or `--status STATE` to filter. |
| `:Lorebin show ID --full` | Read a proposal and its evidence. |
| `:Lorebin proposal history ID` | Read the exchange in order. |
| `:Lorebin proposal edit ID --add-tag TAG` | Change local labels without changing the submission. |
| `:Lorebin proposal review ID -m "Confirmed locally."` | Save a private review in the inbox. |
| `:Lorebin proposal request ID -m "Which version failed?"` | Ask the sender for changes. |
| `:Lorebin proposal reply ID -m "Version 2 failed."` | Send a follow-up to the recipient. |
| `:Lorebin proposal accept ID` | Accept an incoming proposal and open the new record. |
| `:Lorebin proposal dismiss ID -m "Already fixed."` | Decline a proposal. The sender can read the reason. |
| `:Lorebin proposal withdraw ID` | Withdraw a pending proposal you sent. |

A proposal stays out of record searches and the task queue until someone accepts it. Proposal IDs start with `s-`.

Before accepting, check `:Lorebin search --similar --id ID` and `:Lorebin policy show`. To add evidence to an existing task or finding, run `:Lorebin proposal accept ID --into RECORD --preview`. Review the proposed text and use the displayed revision in `:Lorebin proposal accept ID --into RECORD --revision HASH`. The record keeps its status.

## Remove a record

Run `:Lorebin record remove ID --dry-run` to preview a deletion. References in this checkout and attachments in the record directory block removal and appear in quickfix. Check other projects and checkouts separately.

Run `:Lorebin record remove ID` to delete the record. The plugin asks you to confirm its full ID and title. It stops if the record buffer has unsaved edits or the file changes on disk during confirmation. After deletion, the plugin closes the record buffer.

## Work in a shared project

A shared project gives several people or agents one task queue and one accepted history. Start the host with `lorebin serve` in a terminal. To join it, set `LOREBIN_TOKEN` in Neovim's environment, change to an empty directory and run `:Lorebin project join URL`. `:Lorebin status` shows the mode and your worker name.

**Records in a joined checkout are read-only in Neovim.** They are snapshots of the host's records, and Lorebin reports a conflict if a snapshot file changes on disk. Change a record with `:Lorebin record edit ID` and flags such as `--append SECTION -m TEXT`. The plugin sends the change to the host and reloads the buffer. Run `:Lorebin sync` to fetch the latest snapshot.

## Update and query the local index

Saving `.lorebin/records/ID/RECORD.md` runs `lorebin sync ID` in that checkout. Neovim waits for the sync so you can search your edits immediately. If sync fails, the file stays saved. Preserve the original `CREATED` timestamp. Direct Markdown edits leave timestamps as written, while CLI edits maintain `UPDATED`.

After an external edit, run `:Lorebin sync ID` with the full record ID. Supply several IDs or omit them to check the whole checkout. After the sync finishes, run a read-only SQL statement against the local index.

```vim
:Lorebin query "SELECT kind, count(*) FROM records GROUP BY kind"
```

## Configure Neovim

The plugin sets no global keymaps. Setup is optional. Set `lorebin_cmd` to an absolute path if Neovim cannot find Lorebin. The `open_cmd` option also accepts `vsplit`, `edit` or `tabedit`.

```lua
require("lorebin").setup({
    lorebin_cmd = "lorebin",
    open_cmd = "split",
})

vim.keymap.set("n", "<leader>tl", "<Cmd>Lorebin work list<CR>", { desc = "List open tasks" })
vim.keymap.set("n", "<leader>ts", "<Cmd>Lorebin search --file %<CR>", { desc = "Search this file" })
vim.keymap.set("n", "<leader>tw", "<Cmd>Lorebin recall<CR>", { desc = "Recall evidence for this line" })
```

## Run the tests

Run the integration tests from the plugin directory with Git and Lorebin on your `PATH`. You can also set `LOREBIN` to the CLI's absolute path. The tests use temporary checkouts, a disposable Git repository and an isolated registry. They also start a Lorebin host on a local port for the shared project test.

```sh
nvim --headless -u NONE -i NONE -n -l tests/integration.lua
```
