# lorebin.nvim

Run [Lorebin](https://github.com/anoopkcn/lorebin) in Neovim. Replace `lorebin` with `:Lorebin` in a CLI command. The plugin opens records as editable Markdown files, puts locations in quickfix and shows reports in read-only splits.

## Install

You need Neovim 0.13 or later and the Lorebin 0.12.0 CLI on your `PATH`. If you already use Lorebin, read the [upgrade guide](https://github.com/anoopkcn/lorebin/blob/v0.12.0/UPGRADING.md) before switching binaries.

To install with Git, add this line to `init.lua` and restart Neovim.

```lua
vim.pack.add({ "https://github.com/anoopkcn/lorebin.nvim" })
```

For a local checkout, add the plugin directory to your runtime path instead.

```lua
vim.opt.runtimepath:prepend(vim.fn.expand("~/develop/lorebin.nvim"))
```

Run `:helptags ~/develop/lorebin.nvim/doc` once for a local checkout. Run `:help lorebin` for the plugin guide and `:Lorebin version` to check the executable.

## Work on a task

Run `:Lorebin init` in the project root if the project has no `.lorebin/` directory. In an existing checkout, run `:Lorebin sync` after pulling changes.

```vim
:Lorebin new "Investigate slow startup" --slug slow-start --file src/main.lua
:Lorebin edit slow-start --append Findings -m "The cache was empty."
:Lorebin search "slow startup" --brief
:Lorebin show slow-start --brief
:Lorebin edit slow-start
:Lorebin ref slow-start
:Lorebin edit slow-start --status closed
```

`:Lorebin new` opens the new record. `:Lorebin edit ID` opens an existing one. Save your changes with `:write` before updating the record through the CLI. The plugin checks the loaded buffer and record revision before writing and reloads the buffer on success.

Use a slug, a unique prefix or a full 12-character ID such as `k7mx4p9q2v8d`. Keep full IDs in lasting references. Use `PROJECT/ID` or `PROJECT/SLUG` to identify a record across projects. To edit a record in another checkout, select it with `--root DIR`.

## Follow repository links

In a record, place the cursor on `/docs/guide.md#setup` in `[Setup](/docs/guide.md#setup)` and press `gf`. Neovim opens `docs/guide.md` in the record's Git checkout and jumps to the Setup heading. If the heading is missing, the file stays open and Neovim shows a warning.

The leading slash refers to the Git root even when the Lorebin project is in a subdirectory. You can open the record directly or with `:Lorebin edit ID`. The plugin leaves the Markdown and working directory unchanged. Relative attachments and plain file paths still use Neovim's normal `gf`.

## Enter commands

Run `:Lorebin` to see the CLI menu. Use `:Lorebin help new`, `:Lorebin help suggestion send` or `:Lorebin show --stale --help` for a command's options. Press `Tab` to complete commands, flags, types and IDs. Press `Enter` in quickfix to open a result and `q` to close a report.

Quote each argument that contains spaces. Single quotes, double quotes and backslash escapes work without running a shell. Flags can precede or follow positional arguments. Use `--` before literal values that start with a dash.

```vim
:Lorebin new "Review the docs" --tag docs --file "docs/quick tour.md"
:Lorebin new --check "Review the docs"
:Lorebin new --type note -- "--tag is slow"
:Lorebin search -- --json
:Lorebin --root "../other project" list --json
```

The plugin uses the nearest `.lorebin/` above the current file, or the working directory for an unnamed buffer. Use `--root DIR` to select a checkout explicitly. `--json` opens the CLI's JSON response in a split.

Neovim can supply the current file, line number or buffer contents.

- Run [`:Lorebin why`](#trace-a-change) to trace the line under the cursor.
- Use `%` as a file argument, as in `:Lorebin search --file %` or `:Lorebin edit slow-start --add-file %`.
- Use `--stdin` to read the current buffer or a line range. For example, `:1,3Lorebin edit slow-start --append Findings --stdin` appends lines 1 through 3.
- Use `-e` or `--edit` with `new`, `suggestion new` or `suggestion send` to draft the body in Neovim. Write the draft to submit it or discard it with `:bwipeout!`.

## Browse records

| Command | Result |
|---|---|
| `:Lorebin list` or `:Lorebin ls` | Open tasks, newest first. |
| `:Lorebin list --current` | Open tasks and current notes and decisions. |
| `:Lorebin list --all --updated` | All records, including closed tasks and superseded records, sorted by the displayed update time. |
| `:Lorebin list --type decision` | Current decisions and any competing replacements. |
| `:Lorebin list --ready` | Open tasks with no outstanding dependencies. |
| `:Lorebin show ID` | A summary of a record, suggestion or project. Use `--brief` for a short record summary or `--full` for the complete record or suggestion. |
| `:Lorebin similar "Slow startup" --file src/main.lua` | Related records and pending suggestions. |
| `:Lorebin similar --id ID` | Related work based on a record or suggestion's title and files. |
| `:Lorebin ref ID` | References in source files and records in this checkout. |
| `:Lorebin doctor` | Broken links, cycles, invalid or competing replacements and closed tasks with unfinished next steps. |

Use `new TITLE --type note` for a note or `--type decision` for a decision. Add links with `--depends-on ID`, `--source ID`, `--origin PROJECT/ID` or `--supersedes ID`. With `--check`, Lorebin checks this checkout and the shared inbox for likely duplicates. If it finds matches, it shows up to three candidates and saves nothing.

## Search across projects

`:Lorebin search QUERY` lists ranked passages in quickfix and explains why each record matched. A match on an earlier note or decision leads to its current replacements. Use `:Lorebin list --all` and `:Lorebin show ID` to inspect earlier records.

```vim
:Lorebin search --file %
:Lorebin search "slow startup" --local --file "src/test file.lua"
:Lorebin search "slow startup" --connected --depth 2
:Lorebin search "slow startup" --project docs --brief --limit 10
:Lorebin search "slow startup" --global --max-bytes 16000
```

With a query and a file, results can match either one. The quickfix title reports any omitted passages. Use `--brief` for IDs and titles only. This view defaults to five records and accepts `--limit`. The `--max-bytes` option applies only to passages.

Use `:Lorebin project list` for registered projects and `:Lorebin project connections` for connections. Run `:Lorebin project connect PROJECT` to enable a connection. Check the default search scope with `:Lorebin project scope`.

## Preview and convert TODO comments

`:Lorebin todo` previews recognized comments across the project. Narrow the preview with `--file` and `--line`. Add `--apply` to create tasks and replace the markers with `TASK(ID)` on disk.

```vim
:Lorebin todo --file % --line 23
:Lorebin todo --file % --line 23 --apply
```

**Without `--file`, `--apply` covers the entire project.** The plugin checks affected buffers before applying changes and reloads them afterward. A single conversion opens the task. Multiple conversions appear in quickfix.

## Trace a change

Place the cursor on a line in a project file and run `:Lorebin why`. The plugin opens a read-only split with matching local records and Git history when available. Press `q` to return to the file.

For example, with the cursor on line 23 of `src/main.lua`, `:Lorebin why` runs the equivalent of `lorebin why --file src/main.lua --line 23`. Lorebin reads the file on disk. Use `:write` first if you want the report to reflect unsaved edits.

| Command | What it checks |
|---|---|
| `:Lorebin why --file % --line 23` | Line 23 of the current file, wherever the cursor is. |
| `:Lorebin why src/main.lua:23` | Line 23 of a file relative to the project root. |
| `:Lorebin why HEAD` | The latest commit on the current branch. Use a commit hash to inspect another commit. |
| `:Lorebin why --diff` | Unstaged changes to tracked files. |
| `:Lorebin why --staged` | Changes staged for the next commit. |

Use `:Lorebin show ID` to check a cited record. See `:help lorebin-why` for the Neovim shortcut and `:Lorebin help why` for the CLI options.

## Record a check and decide what to retest

After you run a check, save the result and the conditions that mattered.

```vim
:Lorebin edit slow-start --append Verification -m "Startup took 90 ms with a cold cache."
:Lorebin edit slow-start --verified now --input src/main.lua --dependency sqlite=3.55
:Lorebin show --stale --dependency sqlite=3.56
:Lorebin show slow-start --evidence --dependency sqlite=3.56
```

Use `--verified now` with `new` or `edit` to record the UTC time, platform and available Git state. Repeat `--tool NAME=VERSION`, `--dependency NAME=VERSION` or `--input PATH` as needed. Use `--verified YYYY-MM-DD` for a date alone.

`:Lorebin show --stale` lists records with changed conditions in this checkout. Add `--since REV` to require an input that differs from a Git revision. Use `show ID --evidence` to inspect one record. You supply the current versions. These reports do not run the checks or update the records.

## Review suggestions

| Command | What it does |
|---|---|
| `:Lorebin suggestion new "Check startup" --check` | Propose a local task after checking for duplicates. Add `--type note` for a note. |
| `:Lorebin suggestion send PROJECT "Check startup" --source ID -m "The cache is empty."` | Send a proposal to a directly connected project. Supply a local source ID and a body. |
| `:Lorebin suggestion list` | List active incoming suggestions and all sent suggestions. Use `--all` to include completed incoming items or `--status STATE` to filter both directions. |
| `:Lorebin show ID --full` | Read a submission and its evidence. |
| `:Lorebin suggestion history ID` | Read the exchange in order. |
| `:Lorebin suggestion edit ID --add-tag TAG` | Change local labels without changing the submission. |
| `:Lorebin suggestion review ID -m "Confirmed locally."` | Save a private review in the inbox. |
| `:Lorebin suggestion request ID -m "Which version failed?"` | Ask the sender for changes. |
| `:Lorebin suggestion reply ID -m "Version 2 failed."` | Send a follow-up to the recipient. |
| `:Lorebin suggestion accept ID` | Accept an incoming suggestion and open the new record. |
| `:Lorebin suggestion dismiss ID -m "Already fixed."` | Decline a suggestion. The sender can read the reason. |
| `:Lorebin suggestion withdraw ID` | Withdraw a pending suggestion you sent. |

The list marks incoming suggestions with `From` and sent suggestions with `To`. Local proposals appear once. A suggestion stays out of record searches until someone accepts it.

Before accepting, check `:Lorebin similar --id ID` and `:Lorebin project acceptance`. To add evidence to an existing task or note, run `:Lorebin suggestion accept ID --into RECORD --preview`. Review the proposed text and use the displayed revision in `:Lorebin suggestion accept ID --into RECORD --revision HASH`. The record keeps its status.

## Remove a record

Run `:Lorebin remove ID --dry-run` to preview a deletion. References in this checkout and attachments in the record directory block removal and appear in quickfix. Check other projects and checkouts separately.

Run `:Lorebin remove ID` to delete the record permanently. The plugin asks you to confirm its full ID and title. It stops if the record buffer has unsaved edits or the file changes on disk during confirmation. After deletion, the plugin closes the record buffer.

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

vim.keymap.set("n", "<leader>tl", "<Cmd>Lorebin list<CR>", { desc = "List open tasks" })
vim.keymap.set("n", "<leader>ts", "<Cmd>Lorebin search --file %<CR>", { desc = "Search this file" })
vim.keymap.set("n", "<leader>tw", "<Cmd>Lorebin why<CR>", { desc = "Explain this line" })
```

## Run the tests

Run the integration tests from the plugin directory with Git and Lorebin on your `PATH`. You can also set `LOREBIN` to the CLI's absolute path. The tests use temporary checkouts, a disposable Git repository and an isolated registry.

```sh
nvim --headless -u NONE -i NONE -n -l tests/integration.lua
```
