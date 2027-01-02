# lorebin.nvim

Run [Lorebin](https://github.com/anoopkcn/lorebin) in Neovim. Replace `lorebin` with `:Lorebin` in a CLI command. The plugin opens records as editable Markdown files, puts locations in quickfix and shows reports in read-only splits.

## Install

You need Neovim 0.13 or later and the Lorebin CLI on your `PATH`. This version of the plugin uses JSON version 4 and needs Lorebin 0.22.6 or later. If you used an earlier release, see [Upgrade to Lorebin 0.22](#upgrade-to-lorebin-022).

To install with Git, add this line to `init.lua` and restart Neovim.

```lua
vim.pack.add({ "https://github.com/anoopkcn/lorebin.nvim" })
```

For a local checkout, add the plugin directory to your runtime path instead.

```lua
vim.opt.runtimepath:prepend(vim.fn.expand("~/develop/lorebin.nvim"))
```

Run `:helptags ~/develop/lorebin.nvim/doc` once for a local checkout. Run `:help lorebin` for the plugin guide and `:Lorebin --version` to check the executable.

## Save what you learn

Run `:Lorebin project --init` in the project root if the project has no `.lorebin/` directory. In an existing checkout, run `:Lorebin sync` after pulling changes.

```vim
:Lorebin add "The cache is empty after a restart" --type fact --slug empty-cache --file src/main.lua
:Lorebin edit empty-cache --append Findings -m "A warm cache starts in 90 ms."
:Lorebin recall "empty cache"
:Lorebin show empty-cache --brief
:Lorebin edit empty-cache
:Lorebin show empty-cache --references
```

`:Lorebin add` opens the new record. It creates a task by default. A claim, metric, command or producer implies a note unless you specify a type. Use `--type note` for one event or measurement, `--type fact` for a conclusion and `--type rule` for an approved choice.

`:Lorebin edit ID` opens an existing record. Save your changes with `:write` before updating the record through the CLI. The plugin checks the loaded buffer and record revision before writing and reloads the buffer on success.

Use a slug, a unique prefix or a full 12-character ID such as `k7mx4p9q2v8d`. Keep full IDs in lasting references. Use `PROJECT/ID` or `PROJECT/SLUG` to identify a record across projects. To edit a record in another checkout, select it with `--root DIR`.

## Work on a task

```vim
:Lorebin add "Investigate slow startup" --slug slow-start --file src/main.lua
:Lorebin list --ready
:Lorebin claim slow-start
:Lorebin add "Cold startup took 90 ms" --claim CLAIM --check passed
:Lorebin finish CLAIM -m "The cache now loads before the first request."
```

`:Lorebin claim` opens the claimed task and reports the claim ID, which starts with `c-`. Older claims can start with `a-`. Without a task, it claims the next ready one. Press `Tab` after `--claim`, `finish`, `claim --renew` or `claim --release` to complete your claims. `:Lorebin list --mine` shows them in quickfix.

A claim lasts 15 minutes. Extend it with `:Lorebin claim CLAIM --renew` or give the task back with `:Lorebin claim CLAIM --release`. Use `:Lorebin add TITLE --claim CLAIM` to save a note that cites the task. Add `--check passed` or `--check failed` to record a check you ran.

`:Lorebin finish CLAIM` records completion by default. Use `--result cancelled` to cancel the task. Cancellation leaves tasks that require it blocked. Use `:Lorebin reopen TASK` to open a closed task again.

Add `--review human`, `--review independent` or `--review both` to a new task to require a review before it closes. `:Lorebin finish` then submits the task and leaves it open. For human review, approve it with `:Lorebin accept TASK` or return it with `:Lorebin review TASK --request -m "Add a test."`. If both reviews are required, human approval comes first.

For an independent review, another worker takes the task with `:Lorebin claim --review`. Report a passing check and finish the claim to approve the work. To return it for changes, report a failed check and release the claim.

Use `:Lorebin context TASK` to resume a task. It shows the last progress, the next step and anything to review first. Without an ID, it opens the only open task or lists the tasks you can choose from. Add `--json` to see the task revision in `.result.work.revision` and the commands available to you in `.result.commands`. You can pass `--revision HASH` when renewing a claim, reporting a check or finishing work. Run `context` again after reporting a check.

**A claimed or submitted task is read-only in Neovim.** Lorebin ties claims and submissions to the task's revision, so editing the Markdown would invalidate them. Record progress with `add TITLE --claim CLAIM` and the outcome with `finish`. The plugin unlocks the buffer when `:Lorebin` ends the claim or review. If it ends another way, run `:edit` to check again.

## Follow repository links

In a record, place the cursor on `/docs/guide.md#setup` in `[Setup](/docs/guide.md#setup)` and press `gf`. Neovim opens `docs/guide.md` in the record's Git checkout and jumps to the Setup heading. If the heading is missing, the file stays open and Neovim shows a warning.

The leading slash refers to the Git root even when the Lorebin project is in a subdirectory. You can open the record directly or with `:Lorebin edit ID`. The plugin leaves the Markdown and working directory unchanged. Relative attachments and plain file paths still use Neovim's normal `gf`.

## Enter commands

Run `:Lorebin` to see open goals with their prerequisites below them, `:Lorebin help` for the CLI menu and `:Lorebin --help --all` for every option. Use `:Lorebin help add` for one command or `:Lorebin edit --link --help` for a specific view. Add `--json` to `:Lorebin help` or `:Lorebin help COMMAND` to inspect command effects, options and examples.

Press `Tab` to complete commands, flags, types and IDs. Press `Enter` in quickfix or on a line of a report to open the record. In a report, `Enter` on a suggestion, draft, claim or record from another project shows it in a split, and `q` closes the report.

Quote each argument that contains spaces. Single quotes, double quotes and backslash escapes work without running a shell. Flags can precede or follow positional arguments. Use `--` before literal values that start with a dash.

```vim
:Lorebin add "Review the docs" --tag docs --file "docs/quick tour.md"
:Lorebin add --unique "Review the docs"
:Lorebin add --type fact -- "--tag is slow"
:Lorebin recall -- --json
:Lorebin --root "../other project" list --records --json
```

The plugin uses the nearest `.lorebin/` above the current file, or the working directory for an unnamed buffer. Use `--root DIR` to select a checkout explicitly. `:Lorebin project --init` and `:Lorebin project --join` use the working directory. `--json` opens the CLI's JSON response in a split.

Put `--agent NAME` and `--request-id KEY` after the command, as in `:Lorebin claim --agent pat`. The plugin ignores `--quiet`. `:Lorebin serve` runs the host in a terminal split, and `:Lorebin completion zsh` shows the completion script for your shell.

Use `--read-only` before or after a command to prevent writes during that command. Set `LOREBIN_READ_ONLY=1` before starting Neovim to prevent writes throughout the session. If you set `LOREBIN_ALLOW_WRITES` to restrict the CLI to specific operations, the plugin also opens records read-only. Use `:Lorebin edit ID` with flags for permitted edits so Lorebin can check the revision.

The plugin accepts the CLI's short flags `-a`, `-b`, `-f`, `-h`, `-m`, `-n`, `-r`, `-t` and `-v` for `--append`, `--brief`, `--file`, `--help`, `--message`, `--limit`, `--reverse`, `--type` and `--version`. In earlier plugin versions, `-a` meant `--all` and `-e` meant `--edit`.

Neovim can supply the current file, line number or buffer contents.

- Run [`:Lorebin recall`](#recall-evidence) without arguments to trace the line under the cursor.
- Use `%` as a file argument, as in `:Lorebin recall --file %` or `:Lorebin edit empty-cache --add-file %`. `--line %` means the cursor line of the current file and `--line %:23` means line 23.
- Use `--stdin` to read the current buffer or a line range. For example, `:1,3Lorebin edit empty-cache --append Findings --stdin` appends lines 1 through 3.
- Use `--edit` with `add` or `finish` to draft the body in Neovim. Write the draft to submit it or discard it with `:bwipeout!`.

## Browse records

| Command | Result |
|---|---|
| `:Lorebin` or `:Lorebin tree` | Open goals in a split, with the tasks each one requires below it. Add `--all` to include closed tasks. |
| `:Lorebin list` | Open tasks, incoming suggestions and recent records in a split. Add `--all` to include drafts and suggestions you sent. `:Lorebin ls` does the same. |
| `:Lorebin list --needs-me` | Suggestions, reviews and planned checks that need attention. |
| `:Lorebin list --type task` | Open tasks, their claims and their review state in quickfix. Use `--ready`, `--mine` or `--blocked` to narrow the list. |
| `:Lorebin list --records` | Notes, facts, rules and closed tasks in quickfix, newest first. |
| `:Lorebin list --records --all --updated` | The same list with superseded records, sorted by the displayed update time. |
| `:Lorebin list --records --type rule` | Current rules and any competing replacements. |
| `:Lorebin show ID` | A summary of a record, suggestion, draft, claim or project. Use `--brief` for a short summary, `--full` for the complete item or `--format markdown` for the stored Markdown. |
| `:Lorebin show ID --history` | Saved revisions. Read one with `:Lorebin show ID --revision HASH --format markdown`. |
| `:Lorebin show ID --references` | Mentions in source files and records of this checkout, in quickfix. |
| `:Lorebin tree ID` | Links in both directions, up to two steps by default. Use `--depth 1` for direct neighbors or `--relation VERB` to follow one kind of link. |
| `:Lorebin tree ID --follow reasons` | Evidence and prerequisites. Use `--follow effects` for dependents. Add `--leads QUESTION` to see related text separately. |
| `:Lorebin context ID` | A record's reasons, effects and open issues. Use a question or `--file %` instead of an ID to search this checkout. Add `--all` to list every record instead of counts. |
| `:Lorebin resolve SUBJECT --context KEY=VALUE` | The rule that applies to a subject under these conditions. |
| `:Lorebin doctor` | Findings in quickfix, labeled `fix`, `review` or `improve`. Use `--all` for suggested actions or `--json` for the full evidence. |
| `:Lorebin project --status` | The mode, project, worker name and counts of open and claimed tasks. |

With `add --unique`, Lorebin looks for likely duplicates first. If it finds matches, the plugin lists them and nothing is saved.

## Link records

Run `:Lorebin edit SOURCE --link TARGET` to connect two records. Lorebin infers the verb from their types. For example, a rule linked to a fact assumes that fact.

```vim
:Lorebin edit batch-limit --link memory-use --dry-run
:Lorebin edit batch-limit --constraint memory-use
:Lorebin edit new-limit --supersedes batch-limit
:Lorebin tree memory-use --brief
:Lorebin edit batch-limit --remove-constraint memory-use
:Lorebin edit batch-limit --unlink memory-use
```

The plugin reports each link change. Use `--dry-run` to preview changes. Only the source record changes, so save any edits to it first. To link a new record as you save it, use `--link TARGET` with `add`. Use `add TITLE --requires TASK` to name a prerequisite. `:Lorebin edit --link --help` lists the verbs.

Use `--constraint FACT` when a fact limits a rule, `--contradicts FACT` when two facts conflict and `--supersedes ID` when a note, fact or rule replaces another of the same type and scope. To clear a property and keep the link, use `--remove-constraint`, `--remove-contradicts` or `--remove-supersedes` followed by the target. If several links share a target, use `--unlink TARGET --relation VERB` to choose one.

Use `:Lorebin edit FACT --based-on NOTE@HASH` to cite an exact note revision. Use `:Lorebin edit NOTE --link FACT@STATEMENT` to pin the statement a note supports. Find the revision in `.result.record.revision` and the statement in `.result.memory.statement` with `:Lorebin show ID --full --json`.

## Recall evidence

`:Lorebin recall QUERY` lists the best passages in quickfix. Entries that start with `Linked` are records connected to the matches. The plugin also reports weak matches, spelling corrections and skipped projects.

```vim
:Lorebin recall "why is startup slow"
:Lorebin recall "why is startup slow" --local --expand
:Lorebin recall --file %
:Lorebin recall "slow startup" --broad --max-bytes 16000
:Lorebin recall "slow startup" --type task --status open --titles
:Lorebin recall "slow startup" --connected --depth 2
:Lorebin recall "slow startup" --project docs --limit 10
```

Use `--expand` on an unfiltered local query to search again using words from the top matches. Quickfix marks these results as `Text lead` and shows the shared words. Use `--broad` for weaker matches and the reason each record matched. Use `--brief` for one passage per record or `--titles` for IDs and titles only. The quickfix title reports any omitted passages.

Recall searches this checkout by default. Use `--connected`, `--project` or `--global` to search other projects, or change the default with `:Lorebin project --scope connected`. Run `:Lorebin project --list` for registered projects and `:Lorebin project --connect PROJECT` to enable a connection. Add `-m "Parses ISO dates"` to say what this project uses from the other one. `:Lorebin project --connections` shows these descriptions. Use `:Lorebin project --slug NAME` to give this project a name that stays the same when its folder moves.

These lookups open a report in a split instead.

| Command | What it checks |
|---|---|
| `:Lorebin recall` | The line under the cursor, with matching records and Git history when available. |
| `:Lorebin recall --line %:23` | Line 23 of the current file, wherever the cursor is. |
| `:Lorebin recall --subject import.batch` | Records on a subject. Add `--context KEY=VALUE` for conditions. |
| `:Lorebin recall --similar "Slow startup" --file src/main.lua` | Related records and pending suggestions. |
| `:Lorebin recall --similar --id ID` | Items related to a record or suggestion by title and files. |

Lorebin reads the file on disk for a line lookup. Use `:write` first if you want the report to reflect unsaved edits.

## Review Git changes

| Command | What it checks |
|---|---|
| `:Lorebin review --diff` | Unstaged changes to tracked files. |
| `:Lorebin review --staged` | Changes staged for the next commit. |
| `:Lorebin review --commit HEAD` | The latest commit on the current branch. Use a commit hash to inspect another commit. |

## Record a check and plan the next one

After you run a check, save the result and the conditions that mattered.

```vim
:Lorebin edit empty-cache --append Verification -m "Startup took 90 ms with a cold cache."
:Lorebin timeline empty-cache --verify --input src/main.lua --dependency sqlite=3.55
:Lorebin doctor --dependency sqlite=3.56
:Lorebin show empty-cache --evidence --dependency sqlite=3.56
```

`:Lorebin timeline ID --verify` records the UTC time, platform and available Git state. Repeat `--tool NAME=VERSION`, `--dependency NAME=VERSION` or `--input PATH` as needed, and supply all of them again on each check. You can also use `--verified now` with `add`, `edit` or `finish`. Use `--verified YYYY-MM-DD` for a date alone.

`:Lorebin doctor` includes changed conditions among its findings. Use `--since REV` to limit verification warnings to inputs that changed since a Git revision. Use `show ID --evidence` to inspect one record. You supply the current versions. These reports do not run the checks or update the records.

To compare an observation with a fact, use `:Lorebin timeline FACT --assess consistent --note NOTE`. Other judgments are `contrary` and `inconclusive`. To retract just that comparison, use `:Lorebin timeline FACT --withdraw --assessment ACTION`. Without `--assessment`, `--withdraw` withdraws the record itself.

Use `:Lorebin timeline RULE --hold --reason "Review pending"` to pause a rule and `:Lorebin timeline RULE --release HOLD` to release that hold. Use the hold ID the plugin reports. For an exception, `--fallback block` blocks selection and `--fallback BASE` allows a specific base approval.

A plan brings a record back when a condition changes or a date arrives. The plugin reports the action ID, which you use to start and complete the check.

```vim
:Lorebin timeline empty-cache --plan verify --changed dependency.sqlite=3.55
:Lorebin list --needs-me --dependency sqlite=3.56
:Lorebin timeline empty-cache --start ACTION --dependency sqlite=3.56
:Lorebin timeline empty-cache --complete ACTION --note NOTE
```

Run `:Lorebin timeline ID` to see past and planned actions. Use `--cancel ACTION` to drop a plan. The plugin reloads the record after each change.

## Keep private drafts

Add `--draft` to `add` or `edit` to save a change in this checkout without publishing it. The plugin reports the draft ID, which starts with `d-`.

| Command | What it does |
|---|---|
| `:Lorebin list --drafts` | List the drafts in this checkout. |
| `:Lorebin show ID` | Read a draft. |
| `:Lorebin edit ID --title "New title"` | Change a draft's title, or replace its body with `-m`. |
| `:Lorebin add DRAFT` | Save the draft as a record and open it. Add `--inbox` to send a new draft for review instead. |
| `:Lorebin remove DRAFT` | Discard the draft immediately. Use its full `d-` ID without any other options. |

A draft made with `edit ID --draft` changes that record when you submit it. Save any edits to the record first. Submission fails if the record changed after you made the draft.

**In a linked Git worktree, `add` and `edit` save drafts by default.** There, `:Lorebin add DRAFT` sends the draft to the project inbox, and you accept it in the primary checkout. Use `--publish` with `add` or `edit` to write directly. `:Lorebin edit ID` without other flags still opens the Markdown file, and saving it changes the worktree's copy directly.

After you remove a worktree, the primary checkout recovers its unsent drafts the next time Lorebin writes there. Run `:Lorebin project --prune` in the primary checkout to recover them right away, or add `--dry-run` to preview the result.

## Review suggestions

| Command | What it does |
|---|---|
| `:Lorebin add "The cache is empty" --type fact --inbox --unique` | Suggest a fact for this project after checking for duplicates. |
| `:Lorebin add "Check startup" --to PROJECT --source ID -m "The cache is empty."` | Send a suggestion to a directly connected project. Supply a local source ID and a body. |
| `:Lorebin list --inbox` | List open tasks and incoming suggestions. Use `--status pending` for pending suggestions alone or `--outbox` for sent ones. |
| `:Lorebin list --status dismissed` | List dismissed suggestions, both incoming and sent. Repeat `--status` to include `accepted` or `withdrawn` ones. |
| `:Lorebin show ID --full` | Read a suggestion and its evidence. |
| `:Lorebin show ID --history` | Read the exchange in order. |
| `:Lorebin edit ID --add-tag TAG` | Change local labels. Use `--title` or `-m` to change a pending suggestion from this project. |
| `:Lorebin review ID -m "Confirmed locally."` | Save a private review. |
| `:Lorebin review ID --request -m "Which version failed?"` | Ask the sender for changes. |
| `:Lorebin review ID --reply -m "Version 2 failed."` | Send a follow-up to the recipient. |
| `:Lorebin accept ID` | Accept an incoming suggestion and open the new record. A rule also needs `--type rule`. |
| `:Lorebin dismiss ID -m "Already fixed."` | Decline a suggestion. The sender can read the reason. |
| `:Lorebin dismiss ID --withdraw` | Withdraw a pending suggestion you sent. |

A suggestion stays out of the task queue until someone accepts it. Suggestion IDs start with `s-`.

Before accepting, check `:Lorebin recall --similar --id ID` and `:Lorebin policy`. To add evidence to an existing task or fact, run `:Lorebin accept ID --into RECORD --preview`. Review the proposed text and use the displayed revision in `:Lorebin accept ID --into RECORD --revision HASH`. The record keeps its status.

## Remove a record

Run `:Lorebin remove ID --dry-run` to preview a deletion. References in this checkout block removal and appear in quickfix. They include mentions in other records and their attachments. Check other projects and checkouts separately.

If the record replaced another record, removal could make the older record current again. Lorebin blocks deletion and the plugin lists each older record in quickfix. Use `:Lorebin timeline ID --withdraw` to retire the replacement or `:Lorebin edit ID --unlink OLD` to undo the link.

Run `:Lorebin remove ID` to delete the record. This also deletes every attachment in the record directory, and the project history keeps no copy of them. The plugin asks you to confirm the record's full ID and title and lists the attachments. The dry run shows the same list. Removal stops if the record buffer has unsaved edits or the file changes on disk during confirmation. After deletion, the plugin closes the record buffer.

Lorebin 0.22.0 and earlier refuse to remove a record that has attachments. With those versions, the plugin reports that Lorebin did not remove the record. Move the attachments out of the record directory first.

## Work in a shared project

A shared project gives several people or agents one task queue and one accepted history. Start the host with `:Lorebin serve`. It stops when you close its terminal buffer or quit Neovim, so run `lorebin serve` in a separate terminal for a longer session. To join it, set `LOREBIN_TOKEN` in Neovim's environment, change to an empty directory and run `:Lorebin project --join URL`. `:Lorebin project --status` shows the mode and your worker name.

On one machine, you can use a Unix socket. Run `:Lorebin serve --listen unix` in the host checkout. Copy the address that starts with `unix:` from its output and run `:Lorebin project --join ADDRESS` in the other checkout.

**Records in a joined checkout are read-only in Neovim.** They are snapshots of the host's records, and Lorebin reports a conflict if a snapshot file changes on disk. Change a record with `:Lorebin edit ID` and flags such as `--append SECTION -m TEXT`. The plugin sends the change to the host and reloads the buffer. Run `:Lorebin sync` to fetch the latest snapshot.

The plugin asks Lorebin whether a checkout is joined each time you open a record. If the host does not answer within three seconds, the record opens read-only.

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

vim.keymap.set("n", "<leader>tl", "<Cmd>Lorebin list --type task<CR>", { desc = "List open tasks" })
vim.keymap.set("n", "<leader>ts", "<Cmd>Lorebin recall --file %<CR>", { desc = "Recall evidence for this file" })
vim.keymap.set("n", "<leader>tw", "<Cmd>Lorebin recall<CR>", { desc = "Recall evidence for this line" })
```

Reports use the `lorebin` filetype, and your colorscheme sets their colors. Output from `--json` opens as JSON instead. To change a color, define its highlight group after loading your colorscheme. The example below the table changes the color of types.

| Group | What it colors | Default link |
| --- | --- | --- |
| `lorebinId` | IDs, commit hashes and rule subjects | `Function` |
| `lorebinSlug` | Slugs | `Function` |
| `lorebinType` | Types in brackets, such as `[task]` | `Special` |
| `lorebinLabel` | Field labels, such as `Updated` | `Comment` |
| `lorebinHint` | Counts, dates, hints and repeated tasks in a tree | `Comment` |
| `lorebinReview` | Headings for items that need review | `WarningMsg` |
| `lorebinTree` | Tree branches | `NonText` |
| `lorebinOption` | Commands and flags in help | `Function` |

```lua
vim.api.nvim_set_hl(0, "lorebinType", { link = "Constant" })
```

## Upgrade to Lorebin 0.22

Update the plugin and CLI together. For shared projects, upgrade the host and all clients together.

Every checkout needs a `.lorebin/id` file. If an existing checkout lacks one, restore it from the same project. Running `:Lorebin project --init` without that file creates a new project identity.

For a standalone project with 0.18 records, stop writers and back up the entire `.lorebin/` directory. Preview the conversion with `:Lorebin sync --upgrade --dry-run`. Run `:Lorebin sync --upgrade` to convert the records, then run `:Lorebin doctor`.

Lorebin 0.22.2 leaves accepted, dismissed and withdrawn suggestions out of `list --all`, `list --inbox --all` and `list --outbox --all`. Use `list --status` in keymaps that looked for them. With an earlier CLI, `Tab` does not complete suggestion IDs after `show` or `recall --similar --id`.

Lorebin 0.22.6 keeps its local state in your user data directory instead of `.lorebin/` and does not import the old files. Before you upgrade, use the earlier version to copy any private drafts you need and review pending suggestions. Afterward, run `:Lorebin sync` in each checkout and connect your projects again. The [release notes](https://github.com/anoopkcn/lorebin/blob/HEAD/releases/v0.22.6.md) explain what to back up.

With Lorebin 0.22.6, earlier versions of the plugin cannot tell that a checkout is joined to a shared project, so they leave its records editable. Update the plugin before you open records there.

Update keymaps that use the old commands.

| Before | Now |
|---|---|
| `:Lorebin` for the menu | `:Lorebin help` |
| `show TASK --handoff` | `context TASK` |
| `show ID --trace`, `show ID --follow reasons` | `tree ID`, `tree ID --follow reasons` |
| `show ID --relation VERB` | `tree ID --relation VERB --depth 1` |
| `skill --setup --force` | `skill --setup` |
| `link SOURCE TARGET`, `unlink SOURCE TARGET` | `edit SOURCE --link TARGET`, `edit SOURCE --unlink TARGET` |
| `report CLAIM --check passed` | `add TITLE --claim CLAIM --check passed` |
| `add TITLE --check` | `add TITLE --unique` |
| `draft --submit DRAFT`, `draft --discard DRAFT` | `add DRAFT`, `remove DRAFT` |
| `doctor --advice`, `doctor --stale` | `doctor` |

Replace `show ID --explain` and `show ID --impact` in keymaps with `tree ID`. Run `:Lorebin doctor` to find older link fields that need conversion to [link properties](#link-records).

## Upgrade from Lorebin 0.14

Lorebin replaced most of its commands after 0.14. Update your keymaps with this table.

| Before | Now |
|---|---|
| `remember TITLE` | `add TITLE --type fact` |
| `work add TITLE` | `add TITLE` |
| `work list` | `list --type task` |
| `work claim`, `work finish`, `work reopen` | `claim`, `finish`, `reopen` |
| `work report CLAIM` | `add TITLE --claim CLAIM` |
| `work renew CLAIM`, `work release CLAIM` | `claim CLAIM --renew`, `claim CLAIM --release` |
| `work inspect ID` | `context ID` |
| `record list` | `list --records`, which leaves out open tasks |
| `record edit ID`, `record remove ID` | `edit ID`, `remove ID` |
| `record history ID` | `show ID --history` |
| `record verify ID --now` | `timeline ID --verify` |
| `record verify ID`, `record verify --stale` | `show ID --evidence`, `doctor` |
| `search QUERY` | `recall QUERY`, or `recall QUERY --broad` for more matches |
| `search --similar TITLE` | `recall --similar TITLE` |
| `ref ID`, `explain ID` | `show ID --references`, `tree ID` |
| `proposal list`, `accept`, `dismiss`, `review` | `list --inbox`, `accept`, `dismiss`, `review` |
| `proposal send PROJECT TITLE`, `--propose` | `add TITLE --to PROJECT`, `--inbox` |
| `--when`, `--value`, `--depends-on` | `--context`, `--data`, `--requires` |
| `init`, `status`, `version` | `project --init`, `project --status`, `--version` |

The memory types are now `task`, `note`, `fact` and `rule`. Lorebin 0.17.1 reports `invalid TYPE` for a record with an older type such as `work`. Change the `TYPE` line in each affected `RECORD.md` before you use the project.

## Run the tests

Run the integration tests from the plugin directory with Git and Lorebin on your `PATH`. You can also set `LOREBIN` to the CLI's absolute path. The tests use temporary checkouts, a disposable Git repository and an isolated registry. They start a Lorebin host on a local port and test a Unix socket where available.

```sh
nvim --headless -u NONE -i NONE -n -l tests/integration.lua
```
