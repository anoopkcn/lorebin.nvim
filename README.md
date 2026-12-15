# lorebin.nvim

Use [Lorebin](https://github.com/anoopkcn/lorebin) in Neovim to turn source comments into tasks, follow record IDs and search tasks, notes and decisions across projects. Records open as editable Markdown files. Lists and search results open in quickfix.

## Install

You need Neovim 0.10 or later and the Lorebin 0.7.0 CLI on your `PATH`. The plugin registers `:Lorebin` on startup and sets no keymaps by default.

Lorebin 0.7.0 cannot read dated IDs. If your project uses them, migrate its project ID, record directories, suggestions and links before upgrading. Each record also needs a UTC timestamp such as `- CREATED: 2026-12-13T04:12:08.321Z`. The `:Lorebin sync` command only updates the index.

### Install from GitHub with `vim.pack.add`

On Neovim 0.12 or later, make sure Git is on your `PATH` and add this line to `init.lua`.

```lua
vim.pack.add({ "https://github.com/anoopkcn/lorebin.nvim" })
```

Restart Neovim and confirm the installation when prompted. Run `:help lorebin` to check that the plugin loaded.

### Use a local checkout

If you already cloned the repository or use Neovim 0.10 or 0.11, add this line to `init.lua` instead. Adjust the path to match your checkout.

```lua
vim.opt.runtimepath:prepend(vim.fn.expand("~/develop/lorebin.nvim"))
```

Run `:helptags ~/develop/lorebin.nvim/doc` once to enable `:help lorebin`.

## Start a task

1. If your project has no `.lorebin/` directory, change Neovim's working directory to the project root and run `:Lorebin init`.
2. Run `:Lorebin new Investigate slow startup` or put the cursor on a saved comment such as `-- TODO: Investigate slow startup` and run `:Lorebin todo`.
3. Edit the new record and save it with `:write`. Run `:Lorebin ref` to see which files mention it.
4. Run `:Lorebin close` from the saved record when the task is done. You can still find it with `:Lorebin list --status closed` or `:Lorebin search startup`.

Lorebin sets the `CREATED` timestamp when it creates a record. Keep that line intact when editing.

When you save `.lorebin/records/ID/RECORD.md`, the plugin runs `lorebin sync ID` in that checkout. Neovim waits for the sync to finish so you can search your edits immediately. This works even if you open the file directly. If sync fails, Neovim reports the error and your file stays saved.

The plugin looks for the nearest `.lorebin/` above the current file. It uses the working directory for unnamed buffers.

## Work with records

| Command | What it does |
|---|---|
| `:Lorebin init` | Initialize Lorebin in Neovim's working directory. |
| `:Lorebin new [flags] [title]` | Create a task and open it in a split. Omit the title to enter it at a prompt. A line range supplies the Markdown body. |
| `:Lorebin new --type note [title]` | Create a note. Use `--type decision` to record a decision. |
| `:Lorebin todo` | Create a task from the current saved line, replace its marker with `TASK(ID)` on disk and reload the source buffer. |
| `:Lorebin find [query]` | Find a record by ID, slug or title. Title searches use Vim regexes and become case-sensitive when you include uppercase letters. A single match opens directly. Multiple matches go to quickfix. |
| `:Lorebin goto [ID]` | Open the editable record for the given ID, the ID under the cursor or a `TASK(ID)` on the line. |
| `:Lorebin ref [ID]` | List references in the current checkout, including citations of a specified `PROJECT/ID`. Lorebin skips files ignored by Git. |
| `:Lorebin yank [ID]` | Copy the current record's full ID or the ID at the cursor. |
| `:Lorebin list [flags]` | List open tasks and current notes and decisions, newest first. Use `-a` to include closed tasks and superseded records or `-r` to start with the oldest records. |
| `:Lorebin list --ready` | List open tasks with no outstanding dependencies. |
| `:Lorebin show [ID]` | Read a summary in a split. Omit the ID to use the record, project or suggestion under the cursor or the current record. Use `:Lorebin show ID --full` for the full text of a record or suggestion. |
| `:Lorebin similar [flags] title` | Check for related records and inbox suggestions before creating a record. |
| `:Lorebin close [ID]` | Close the current task or a task named by ID. |
| `:Lorebin remove [ID] [--dry-run]` | Preview or permanently delete a local record. Omit the ID to use the current record. |
| `:Lorebin doctor` | Locate broken links, cycles, invalid replacements and closed tasks with unfinished next steps. |

Use a full 12-character record ID such as `k7mx4p9q2v8d`, a unique prefix such as `k7mx` or a record slug. Use the full ID in lasting references because prefixes can become ambiguous. Project IDs start with `p-` and suggestion IDs start with `s-`. For a record in another project, use `PROJECT/ID` or a pair of slugs such as `docs/slow-start`.

With no query, `:Lorebin find` follows a reference on the current line or opens the default list. Press `Tab` to complete commands, flags, types and IDs. For `:Lorebin show`, type `p-` or `s-` before pressing `Tab` to complete project or suggestion IDs. Press `q` to close a read-only report.

Put options before a title or search query. Use `--` to start the text with a literal option name. For example, `:Lorebin new -- --tag is slow` creates a task titled `--tag is slow`.

Use `--file %` for the current file or quote a path with spaces. The `--slug NAME` option gives the record a short name. To link records, use `--depends-on ID`, `--source ID`, `--origin PROJECT/ID` or `--supersedes ID`.

## Remove a record

Run `:Lorebin remove ID --dry-run` to preview a deletion. If Lorebin finds references in this checkout or attachments in the record directory, it blocks removal and lists them in quickfix. Check other projects and checkouts separately.

Run `:Lorebin remove ID` to delete the record permanently. The plugin checks the record again and asks you to confirm its full ID and title. It stops if the record buffer has unsaved edits or the file changes on disk during confirmation. After deletion, the plugin closes the record buffer.

## Search across projects

`:Lorebin search [flags] [query]` lists ranked passages in quickfix and shows why each record matched. Press `Enter` to open a passage in its checkout. Neovim jumps to the line reported by Lorebin or to the matching line within a longer passage.

If a search matches an earlier note or decision, Lorebin returns its current replacements. Use `:Lorebin list --all` to find earlier records and `:Lorebin show ID` to see what replaced one.

| Command | What it searches |
|---|---|
| `:Lorebin search` | Records associated with the current file. |
| `:Lorebin search slow startup` | The current checkout and its enabled connections, unless you set the project scope to `local`. |
| `:Lorebin search --local --file "src/test file.lua" startup` | Local records matching the file, the text or both. |
| `:Lorebin search --connected --depth 2 startup` | The current checkout and projects up to two connections away. |
| `:Lorebin search --project ID startup` | One registered project. Repeat `--project ID` to select several. |
| `:Lorebin search --global --max-bytes 16000 startup` | All registered projects and the current checkout, with a larger passage budget. |

Use `:Lorebin project list` to find project IDs and `:Lorebin project connections` to inspect connections. Run `:Lorebin project connect ID` to include another project in connected searches. Check the default with `:Lorebin project scope`. The quickfix title reports any passages omitted because of the byte limit.

## Update and query the local index

Lists and searches read each checkout's index. After an external edit, run `:Lorebin sync ID` with the full ID from the record's directory name. You can supply several IDs. After a merge or branch switch, run `:Lorebin sync` without IDs to check the whole checkout. Wait for the counts of added, updated and removed records before querying.

`:Lorebin query` runs one read-only SQL statement against the existing local index. The split shows the column names and rows, separated by tabs.

```vim
:Lorebin query SELECT kind, count(*) FROM records GROUP BY kind
```

## Review suggestions

| Command | What it does |
|---|---|
| `:Lorebin new --inbox [title]` | Propose a local task. Add `--type note` for a note. |
| `:1,3Lorebin new --outbox PROJECT --source ID [title]` | Send lines 1 through 3 as the proposal body to a directly connected project. Supply a local source ID. |
| `:Lorebin list --inbox` | List suggestions awaiting review. |
| `:Lorebin list --outbox` | List suggestions sent to other projects. |
| `:Lorebin show ID --full` | Read a suggestion and its evidence. Use `--history` to see the review history. |
| `:Lorebin accept ID` | Accept an inbox suggestion and open the resulting record. |
| `:Lorebin dismiss ID [--message text]` | Decline a suggestion. The sender can read the reason. |
| `:Lorebin withdraw ID [--message text]` | Withdraw a pending suggestion sent to another project. |

Use `--all` or `--status STATE` with either list to include past suggestions. Check the checkout's acceptance policy with `:Lorebin project acceptance`. A suggestion stays out of record searches until someone accepts it.

## Configure Neovim

The defaults work without calling `setup()`. Set `lorebin_cmd` to an absolute executable path if Neovim cannot find Lorebin.

```lua
require("lorebin").setup({
    lorebin_cmd = "lorebin",
    open_cmd = "split", -- split, vsplit, edit or tabedit
    register = "+",
})
```

You can add these mappings to `init.lua`.

```lua
local map = vim.keymap.set
map("n", "<leader>tn", "<Cmd>Lorebin new<CR>", { desc = "Create a Lorebin task" })
map("n", "<leader>tt", "<Cmd>Lorebin todo<CR>", { desc = "Convert a TODO to a task" })
map("n", "<leader>tf", ":Lorebin find ", { desc = "Find a Lorebin record" })
map("n", "<leader>tr", "<Cmd>Lorebin ref<CR>", { desc = "List record references" })
map("n", "<leader>ty", "<Cmd>Lorebin yank<CR>", { desc = "Copy the record ID" })
map("n", "<leader>tl", "<Cmd>Lorebin list<CR>", { desc = "List Lorebin records" })
map("n", "<leader>tg", "<Cmd>Lorebin goto<CR>", { desc = "Open the referenced record" })
```

## Run the tests

From the plugin directory, run the integration tests with Lorebin on your `PATH` or set `LOREBIN` to its absolute path. The tests create and remove two temporary checkouts and an isolated registry.

```sh
nvim --headless -u NONE -i NONE -n -l tests/integration.lua
```
