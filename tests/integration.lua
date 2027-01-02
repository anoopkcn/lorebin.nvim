-- Run from the plugin root with nvim --headless -u NONE -i NONE -n -l tests/integration.lua
local api = vim.api
local fn = vim.fn
local tmp = fn.tempname()
local root = tmp .. "/test project"
local plugin = fn.getcwd()
-- Project registration and suggestion history must stay out of the user's registry.
vim.env.XDG_DATA_HOME = tmp .. "/data"
local cli = vim.env.LOREBIN or "lorebin"
vim.opt.runtimepath:prepend(plugin)
vim.cmd("runtime plugin/lorebin.lua")
require("lorebin").setup({ lorebin_cmd = cli })
local messages = {}
vim.notify = function(message, level)
    messages[#messages + 1] = { message, level }
end

local function notified(text)
    for _, msg in ipairs(messages) do
        if msg[1]:find(text, 1, true) then return true end
    end
end

local function run(command, expected, range)
    messages = {}
    vim.cmd((range or "") .. "Lorebin " .. command)
    if expected then
        assert(notified(expected), command .. ": " .. vim.inspect(messages))
    else
        for _, msg in ipairs(messages) do assert(msg[2] ~= vim.log.levels.ERROR, msg[1]) end
    end
end

local function report(command, expected, range)
    local buf = api.nvim_get_current_buf()
    run(command, nil, range)
    assert(vim.wait(4000, function() return api.nvim_get_current_buf() ~= buf end), vim.inspect(messages))
    assert(vim.bo.buftype == "nofile" and not vim.bo.modifiable)
    local text = table.concat(api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    assert(text:find(expected, 1, true), command .. ": " .. text)
    vim.cmd.close()
    return text
end

local function qf(command, count)
    local previous = fn.getqflist({ id = 0 }).id
    run(command)
    assert(vim.wait(4000, function()
        if fn.getqflist({ id = 0 }).id ~= previous then return true end
        for _, msg in ipairs(messages) do
            if msg[2] == vim.log.levels.ERROR then return true end
        end
    end), "Timed out on " .. command)
    local items = fn.getqflist()
    assert(fn.getqflist({ id = 0 }).id ~= previous and (not count or #items == count),
        command .. ": " .. vim.inspect({ items, messages }))
    vim.cmd("cclose")
    return items
end

local function completes(command, word)
    return vim.tbl_contains(fn.getcompletion("Lorebin " .. command, "cmdline"), word)
end

local function lines(buf)
    return api.nvim_buf_get_lines(buf or 0, 0, -1, false)
end

local function has_line(buf, line)
    return vim.tbl_contains(lines(buf), line)
end

local function shell(...)
    local result = vim.system({ cli, ... }, { text = true }):wait()
    assert(result.code == 0, result.stderr)
    return vim.trim(result.stdout)
end

local function git(dir, ...)
    local args = { "git", "-C", dir, "-c", "user.name=Lorebin tests", "-c", "user.email=test@example.invalid",
        "-c", "core.hooksPath=" .. tmp .. "/no-hooks" }
    local result = vim.system(vim.list_extend(args, { ... })):wait()
    assert(result.code == 0, result.stderr)
end

local function noted(pattern)
    for _, msg in ipairs(messages) do
        local found = msg[1]:match(pattern)
        if found then return found end
    end
    error(pattern .. ": " .. vim.inspect(messages))
end

local function test_matches_cli()
    local help = shell("--help", "--all")
    local short = assert(help:match("\nShort flags:\n(.-)\n\n"))
    local commands, aliases = {}, {}
    local function flags(page)
        local found = {}
        local function collect(text)
            for flag in text:gmatch("%-%-[%l-]+") do found[flag] = true end
        end
        collect(page.usage)
        for _, option in ipairs(page.options) do collect(option.syntax) end
        found["--quiet"] = nil
        return found
    end
    local function check(command, expected)
        local actual = {}
        for _, flag in ipairs(fn.getcompletion("Lorebin " .. command .. " --", "cmdline")) do actual[flag] = true end
        assert(vim.deep_equal(actual, expected), command .. ": " .. vim.inspect({ plugin = actual, cli = expected }))
    end
    for _, entry in ipairs(vim.json.decode(shell("help", "--json")).result.commands) do
        local name = entry.command
        commands[name] = true
        local page = vim.json.decode(shell("help", name, "--json")).result
        local expected = flags(page)
        if name == "accept" then
            assert(expected["--dry-run"] and completes("accept --automatic --", "--dry-run"))
            expected["--dry-run"] = nil
        end
        check(name, expected)
        for _, view in ipairs(page.views) do
            local options = flags(view)
            options[view.flag] = nil
            for _, flag in ipairs({ "--root", "--json", "--read-only", "--help", "--agent", "--request-id" }) do
                options[flag] = true
            end
            check(name .. " " .. view.flag, options)
        end
    end
    for flag, long in short:gmatch("(%-%l)%s+(%-%-[%l-]+)") do aliases[flag] = long end
    local supported = {}
    for _, name in ipairs(require("lorebin.arguments").commands) do supported[name] = true end
    assert(vim.deep_equal(supported, commands), vim.inspect({ plugin = supported, cli = commands }))
    local plugin_aliases = require("lorebin.arguments").aliases
    assert(vim.deep_equal(plugin_aliases, aliases), vim.inspect({ plugin = plugin_aliases, cli = aliases }))
end

local function test_cli()
    run("", "No .lorebin directory found")
    local version = shell("--version")
    assert(report("--version", version) == version)
    assert(report("-v", version) == version)
    report("help", "lorebin <command>")
    report("help claim", "--renew")
    assert(vim.json.decode(report("help --json", '"commands"')).version == 4)
    assert(vim.json.decode(report("help show --json", '"views"')).result.command == "show")
    report("--help --all", "Link verbs")
    report("edit --link --help", "--remove-constraint")
    report("add -h", "add TITLE")
    report("skill", shell("skill"))
    report("completion zsh", "compdef")
    report('completion zsh --line "lorebin resol"', "resolve")
    report("serve --help", "--listen")
    for _, old in ipairs({ "work list", "remember x", "search x", "version", "link", "unlink", "report", "draft" }) do
        run(old, "Unknown command")
    end
    local dir = tmp .. "/quoted directory"
    local root_arg = '--root "' .. dir .. '"'
    fn.mkdir(dir, "p")
    run(root_arg .. " project --init", "Initialized")
    run(root_arg .. " add", "Invalid arguments")
    assert(not notified('"error"'))
    local function json(command)
        return vim.json.decode(report(root_arg .. " " .. command .. " --json", '"version":4')).result
    end
    assert(json("skill --status --project --agent pi"))
    assert(json("sync --upgrade --dry-run").dry_run)
    local item = json([[add --type fact "Cache \"test\"" --slug cache --tag one -m "Keep $HOME | literal" --tag two]])
    assert(item.title == 'Cache "test"' and item.type == "fact")
    local full = json("show cache --full")
    assert(full.text:find("Keep $HOME | literal", 1, true) and full.text:find("one, two", 1, true))
    assert(json("--read-only show cache").record.id == item.id)
    assert(json("ls --records")[1].id == item.id)
    assert(json("project --slug quoted-name").slug == "quoted-name")
    assert(json("project --remove-slug").slug ~= "quoted-name")
    assert(json("project --prune --dry-run").dry_run)
    assert(completes(root_arg .. " --read-only show ", item.id))
    run(root_arg .. " --read-only add Blocked", "Read-only mode")
    run(root_arg .. " add Blocked --edit --read-only", "Read-only mode")
    run(root_arg .. " edit cache --read-only", "Read-only mode")
    run(root_arg .. " remove cache --read-only", "Read-only mode")
    run(root_arg .. " --read-only remove cache --dry-run", "Would remove " .. item.id)
    run(root_arg .. " --read-only --read-only list", "only once")
    vim.env.LOREBIN_READ_ONLY = "1"
    vim.cmd.split(fn.fnameescape(dir .. "/" .. item.path))
    assert(not vim.bo.modifiable)
    vim.cmd.bwipeout()
    vim.env.LOREBIN_READ_ONLY = nil
    vim.env.LOREBIN_ALLOW_WRITES = "edit"
    run(root_arg .. " edit cache")
    assert(not vim.bo.modifiable)
    run("edit cache --add-tag tested", "Updated")
    assert(not vim.bo.modifiable and has_line(0, "- TAGS: tested"))
    vim.cmd.bwipeout()
    vim.env.LOREBIN_ALLOW_WRITES = nil
    run(root_arg .. " edit cache --revision old --title Other", "Revision changed")
    local project = json("project")
    assert(completes(root_arg .. " --read-only recall --project ", project.id))
    local revision = json("show cache").record.revision
    local renamed = "edit " .. project.id .. "/cache --revision " .. revision .. " --title 'New name'"
    assert(json(renamed).title == "New name")
    run(root_arg .. " edit " .. project.slug .. "/cache")
    assert(api.nvim_get_current_line() == "# New name")
    vim.cmd.close()
    run(root_arg .. ' add --type fact "Missing quote', "Unclosed")
    run(root_arg .. ' add --type fact "Bad flag" --invalid', "Supply a value")
    run(root_arg .. " --quiet claim", "No task is ready")
    assert(#json("list --records --all") == 1)
    report("project --prefer '" .. dir .. "'", "quoted directory")
    local hit = qf([[recall New\ name --local --titles ]] .. root_arg, 1)[1]
    assert(hit.text == item.id .. "  New name")
    vim.cmd.new()
    api.nvim_buf_set_lines(0, 0, -1, false, { "SELECT title FROM records", "WHERE slug = 'cache'" })
    report(root_arg .. " query --stdin", "New name", "1,2")
    vim.cmd("bwipeout!")
    run(root_arg .. ' add --type fact "Body editor" --edit --slug body')
    assert(vim.bo.buftype == "acwrite" and vim.bo.filetype == "markdown")
    api.nvim_set_current_line("Content from the draft")
    vim.cmd.write()
    assert(api.nvim_get_current_line() == "# Body editor", vim.inspect(messages))
    report("show body --full", "Content from the draft")
    vim.cmd.close()
    run(root_arg .. ' add --type fact "Body editor" --unique --edit')
    api.nvim_set_current_line("Keep my work")
    vim.cmd.write()
    assert(notified("Nothing saved") and api.nvim_get_current_line() == "Keep my work")
    vim.cmd("bwipeout!")
    run(root_arg .. ' add --type fact "Private idea" --draft -m "Not ready"', "Saved d-")
    local private = noted("Saved (d%-%w+)")
    report(root_arg .. " list --drafts", "Private idea")
    assert(completes(root_arg .. " add d-", private) and completes(root_arg .. " show d-", private))
    run(root_arg .. " edit " .. private .. ' --title "Public idea"', "Updated " .. private)
    run(root_arg .. " add " .. private)
    assert(api.nvim_get_current_line() == "# Public idea")
    vim.cmd.close()
    run(root_arg .. ' add "Throwaway" --draft')
    local discard = noted("Saved (d%-%w+)")
    assert(completes(root_arg .. " remove d-", discard))
    assert(not completes(root_arg .. " remove " .. discard .. " --", "--dry-run"))
    run(root_arg .. " remove " .. discard:sub(1, 6), "full ID")
    run(root_arg .. " remove " .. discard .. " --dry-run", "no other options")
    run(root_arg .. " remove " .. discard .. " --read-only", "Read-only mode")
    run(root_arg .. " remove " .. discard, "Discarded " .. discard)
    assert(#json("list --drafts") == 0)
    run(root_arg .. " add 'Review draft' --draft")
    local suggestion = json("add " .. noted("Saved (d%-%w+)") .. " --inbox")
    assert(suggestion.status == "pending" and suggestion.title == "Review draft")
    run(root_arg .. " add 'Zircon disk' -t fact -m 'The collected samples contain purple mineral deposits.'")
    vim.cmd.close()
    run(root_arg .. " add 'New deposits' -t note -m 'Geological samples contain purple mineral deposits.'")
    local lead = qf("recall --local --expand zircon", 2)[2]
    assert(lead.bufnr == api.nvim_get_current_buf() and lead.lnum == fn.search("Geological", "n"))
    assert(lead.text:find("Text lead  New deposits") and lead.text:find("purple"))
    vim.cmd.close()
    vim.cmd.new()
    api.nvim_buf_set_lines(0, 0, -1, false, { "The question is still open.", "Look for quartz." })
    run(root_arg .. " add Minerals --stdin")
    assert(qf("recall --local --status open quartz", 1)[1].lnum == fn.search("Look for quartz", "n"))
    vim.cmd.close()
    vim.cmd("bwipeout!")
end

local function test_completion()
    for _, name in ipairs({ "add", "recall", "claim", "timeline", "edit", "policy", "help", "--version" }) do
        assert(completes("", name), name)
    end
    assert(completes("help cl", "claim") and completes("--read-only help sh", "show"))
    for _, name in ipairs({ "remember", "search", "work", "record", "proposal", "ref" }) do
        assert(not completes("", name), name)
    end
    assert(completes("add --", "--check") and completes("add --", "--inbox") and completes("add --", "--supersedes"))
    assert(completes("add --", "--requires") and completes("add --review ", "independent"))
    assert(completes("add --type ", "rule") and not completes("add --type ", "finding"))
    assert(completes("policy --type ", "note") and not completes("policy --type ", "rule"))
    assert(completes("list --type ", "task") and completes("list --status ", "dismissed"))
    assert(completes("list --", "--needs-me") and completes("list --", "--updated"))
    assert(completes("edit x --", "--verified") and completes("edit x --verified ", "now"))
    assert(completes("edit x --input ", "%") and completes("edit x --", "--remove-context"))
    assert(completes("timeline x --assess ", "contrary") and completes("timeline x --fallback ", "block"))
    assert(completes("finish c-1 --result ", "cancelled") and completes("tree x --follow ", "effects"))
    assert(completes("timeline x --", "--plan") and completes("timeline x --complete y --outcome ", "failed"))
    assert(completes("tree --type ", "task") and not completes("tree --type ", "rule"))
    assert(completes("context x --", "--file") and completes("context --file ", "%"))
    assert(completes("ls --", "--needs-me") and completes("ls --status ", "dismissed"))
    assert(completes("show x --format ", "markdown") and completes("edit x --", "--based-on"))
    assert(completes("tree x --relation ", "assumes"))
    assert(completes("edit x --unlink y --", "--relation"))
    for _, old in ipairs({ "contradicts", "supersedes", "constrained-by" }) do
        assert(not completes("tree x --relation ", old) and not completes("edit x --unlink y --relation ", old))
    end
    assert(completes("recall --", "--similar") and completes("recall --similar --", "--id"))
    assert(completes("recall --", "--titles") and not completes("recall --similar --", "--titles"))
    assert(completes("recall --", "--line") and completes("recall --line ", "%"))
    assert(completes("recall --status ", "closed") and not completes("recall --status ", "pending"))
    assert(completes("review --", "--staged") and completes("review --commit ", "HEAD"))
    assert(completes("add Test --check ", "passed") and completes("accept --automatic --", "--dry-run"))
    assert(completes("accept s-123 --", "--into") and completes("review --", "--section"))
    assert(completes("policy --acceptance ", "automatic") and completes("policy --grant pat --role ", "worker"))
    assert(completes("project --", "--join") and completes("project --scope ", "local"))
    assert(completes("add 'Check parser' -", "-t") and completes("add 'Check parser' --", "--tag"))
    assert(completes("query --", "--stdin") and completes("remove --", "--revision"))
    assert(completes("--json list --", "--updated") and completes("recall --", "--root"))
    assert(completes("claim --", "--request-id") and completes("skill --setup --agent ", "claude"))
    assert(not completes("claim --agent ", "claude"))
    assert(completes("ser", "serve") and completes("serve --", "--listen"))
    assert(completes("serve --listen ", "unix") and completes("project --join ", "unix:"))
    assert(completes("completion ", "zsh") and not completes("completion zsh ", "bash"))
    assert(completes("completion zsh --", "--line") and not completes("completion zsh --line ", "%"))
    assert(completes("project --connect x -", "-m"))
    assert(completes("edit x -", "-a") and completes("show x -", "-b") and not completes("list -", "-a"))
end

local function test_links()
    local repo, other = tmp .. "/link checkout", tmp .. "/elsewhere"
    for _, dir in ipairs({ repo, other }) do
        fn.mkdir(dir .. "/docs", "p")
        fn.mkdir(dir .. "/data", "p")
        assert(vim.system({ "git", "init", "-q", dir }):wait().code == 0)
        fn.writefile({ "# Guide", "```", "## Setup", "```", "## Setup", "", "## Setup" }, dir .. "/docs/guide.md")
        fn.writefile({ "file", dir }, dir .. "/data/results.csv")
    end
    fn.writefile({ "# Guide", "", "Repeat the read-only comparison", "----" }, repo .. "/docs/quick tour.md")
    vim.cmd.cd(fn.fnameescape(other))
    local cwd = fn.getcwd()
    local body = table.concat({
        "[Setup](/docs/guide.md#setup) and [Results](/data/results.csv)",
        "[Again](/docs/guide.md#setup-1)",
        "[Missing](/docs/guide.md#missing)",
        "[Read](/docs/quick%20tour.md#repeat-the-read-only-comparison)",
        "[Attachment](attachment.txt)",
        "data/results.csv",
        "[Deleted](/docs/deleted.md)",
        "[Outside](/../elsewhere/data/results.csv)",
    }, "\n")
    for _, dir in ipairs({ repo, repo .. "/subproject" }) do
        fn.mkdir(dir, "p")
        local prefix = '--root "' .. dir .. '" '
        run(prefix .. "project --init")
        local id = shell("--root", dir, "add", "Follow links", "--type", "fact", "--message", body)
        local folder = dir .. "/.lorebin/records/" .. id
        local record = folder .. "/RECORD.md"
        fn.writefile({ "attachment" }, folder .. "/attachment.txt")
        for _, mode in ipairs({ "direct", "plugin" }) do
            if mode == "direct" then vim.cmd.split(fn.fnameescape(record)) else run(prefix .. "edit " .. id) end
            local buf = api.nvim_get_current_buf()
            local function press_gf(text)
                messages = {}
                assert(fn.search("\\V" .. text, "w") > 0, text)
                vim.cmd("normal gf")
                assert(fn.getcwd() == cwd)
            end
            local function follow(text, path, line)
                press_gf(text)
                assert(vim.uv.fs_realpath(api.nvim_buf_get_name(0)) == vim.uv.fs_realpath(path), text)
                if line then assert(fn.line(".") == line, text) end
                assert(fn.maparg("gf", "n") == "")
                api.nvim_set_current_buf(buf)
            end
            follow("/docs/guide.md#setup)", repo .. "/docs/guide.md", 5)
            follow("/data/results.csv", repo .. "/data/results.csv")
            follow("#setup-1", repo .. "/docs/guide.md", 7)
            follow("#missing", repo .. "/docs/guide.md")
            assert(notified("No heading for #missing"))
            follow("quick%20tour", repo .. "/docs/quick tour.md", 3)
            follow("attachment.txt", folder .. "/attachment.txt")
            follow("data/results.csv", other .. "/data/results.csv")
            for _, path in ipairs({ "/docs/deleted.md", "/../elsewhere/data/results.csv" }) do
                press_gf(path)
                assert(api.nvim_get_current_buf() == buf and notified("No file in this checkout"))
            end
            assert(not vim.bo.modified and vim.deep_equal(fn.getline(1, "$"), fn.readfile(record)))
            vim.cmd.bwipeout()
        end
    end
    vim.cmd.cd(fn.fnameescape(tmp))
end

local function test_index(other_record)
    run([[add --type fact "Look up passages"]])
    fn.writefile({ "", "## Findings", "", "External change" }, other_record, "a")
    api.nvim_buf_set_lines(0, -1, -1, false, {
        "", "## Findings", "", "Intro", "First zircon match.", "", "Second zircon match.", "", "Second zircon match.",
    })
    vim.cmd.write()
    local matches = qf("recall --broad --local zircon", 3)
    assert(matches[1].lnum == fn.line("$") - 4)
    assert(matches[2].lnum == fn.line("$") - 2 and matches[3].lnum == fn.line("$"))
    assert(matches[1].text:find("First zircon") and matches[1].text:find("Findings"))
    assert(matches[1].text:find("Look up passages") and matches[1].text:find("term zircon"))
    local brief = qf("recall --titles --local zircon", 1)[1]
    assert(brief.bufnr == api.nvim_get_current_buf() and brief.lnum == 1)
    assert(brief.text == fn.expand("%:p:h:t") .. "  Look up passages")
    qf("recall --broad --max-bytes 1 zircon", 0)
    assert(notified("3 passages omitted"))
    qf("recall --broad --max-bytes 30 zircon", 1)
    assert(fn.getqflist({ title = 0 }).title:find("2 passages omitted"))
    run("sync")
    assert(vim.wait(4000, function() return notified("1 updated") end), vim.inspect(messages))
    report([[query "SELECT title FROM records WHERE title = 'Look up passages'"]], "Look up passages")
    report("list --all", "Look up passages")
    report("project --status", "standalone")
    vim.cmd.close()
    run('add --type fact -- "--local argon"')
    assert(api.nvim_get_current_line() == "# --local argon")
    qf('recall -- "--local argon"', 1)
    vim.cmd.close()
end

local function test_checks()
    local src = api.nvim_get_current_buf()
    run('add --type fact "Check parser" --unique --slug checks --verified now --input % --tool zig=0.15 --dependency db=1')
    local buf, id = api.nvim_get_current_buf(), fn.expand("%:p:h:t")
    assert(has_line(buf, "- Supplied input: src/test file.lua"))
    run("add --type fact --unique 'Check parser'", "Nothing saved")
    assert(notified(id) and api.nvim_get_current_buf() == buf)
    run("add --type fact 'Check parser' --inbox --unique", id)
    report("show checks --brief", "Check parser")
    report("show checks --evidence --dependency db=2", "db 1 -> 2")
    report("doctor --tool zig=0.16 --json", "zig 0.15 -> 0.16")
    api.nvim_buf_set_lines(buf, -1, -1, false, { "Unsaved" })
    run("edit checks --verified now", "Save")
    run("timeline checks --verify", "Save")
    vim.cmd("edit!")
    api.nvim_set_current_win(fn.bufwinid(src))
    local update = "edit checks --verified now --input % --tool zig=0.16 --add-file % --append Findings --stdin"
    run(update, "Updated", "1")
    assert(has_line(buf, "- Supplied tool: zig=0.16") and has_line(buf, "local first = 3"))
    local stamp = assert(table.concat(lines(buf), "\n"):match("%- UPDATED: (%S+)"))
    local recent = qf("list --records --updated -f % -n 1", 1)[1]
    assert(recent.bufnr == buf and recent.text:find(stamp, 1, true))
    run("timeline checks --verify --tool zig=0.17 --input %", "Verified")
    assert(has_line(buf, "- Supplied tool: zig=0.17"))
    run('edit checks --append "Next step" -m "Check the other inputs" --add-tag tested', "Updated")
    report("show checks --full", "Check the other inputs")
    run('edit checks --clear "Next step"')
    run("edit checks --verified 2026-01-03", "Updated")
    assert(has_line(buf, "- VERIFIED: 2026-01-03"))
    run('edit checks --draft --title "Check the parser"', "Saved draft d-")
    local draft = noted("Saved draft (d%-%w+)")
    assert(api.nvim_buf_get_lines(buf, 0, 1, false)[1] == "# Check parser")
    api.nvim_buf_set_lines(buf, -1, -1, false, { "Unsaved" })
    run("add " .. draft, "Save")
    run("add " .. draft .. " --", "Save")
    run("add -- " .. draft)
    assert(api.nvim_get_current_line() == "# " .. draft)
    vim.cmd.close()
    api.nvim_set_current_win(fn.bufwinid(buf))
    vim.cmd("edit!")
    run("add " .. draft)
    assert(api.nvim_get_current_buf() == buf and api.nvim_get_current_line() == "# Check the parser")
    report("show checks --history", "Check parser")
    vim.cmd.close()
end

local function test_work()
    run('add "Count rows" --slug rows --require-check --next "Run the importer"')
    local buf, id = api.nvim_get_current_buf(), fn.expand("%:p:h:t")
    assert(has_line(buf, "- STATUS: OPEN"))
    assert(completes("claim ", id) and completes("show ", id))
    assert(completes("tree ", id) and completes("context ", id))
    report("context rows", "Run the importer")
    run("claim rows", "is active")
    local claim = noted("Claim (c%-%w+) on " .. id)
    assert(api.nvim_get_current_buf() == buf and not vim.bo.modifiable)
    local mine = qf("list --mine", 1)[1]
    assert(mine.bufnr == buf and mine.text:find("Claimed as " .. claim, 1, true))
    assert(completes("finish ", claim) and completes("claim --renew ", claim) and completes("show c-", claim))
    assert(completes("add Check --claim ", claim) and completes("claim --release ", claim))
    assert(require("lorebin.project").is_reference("a-" .. claim:sub(3)))
    report("show " .. claim, claim)
    local context = vim.json.decode(report("context rows --json", '"commands"')).result
    local revision = context.work.revision
    assert(context.claim.id == claim and vim.tbl_contains(context.commands.add, claim))
    run("claim " .. claim .. " --renew --revision stale", "Revision changed")
    run("claim " .. claim .. " --renew --lease 600 --revision " .. revision, "is active")
    run("finish " .. claim .. " -m Done", "passing check")
    local check = "add 'Imported rows' --claim " .. claim .. " --check passed"
    run(check .. " --revision stale", "Revision changed")
    run(check .. " --metric rows=3 --stdin --edit", "Choose one")
    run(check .. " --metric rows=3 --edit --revision " .. revision)
    assert(vim.bo.buftype == "acwrite")
    api.nvim_set_current_line("All three rows arrived.")
    vim.cmd.write()
    assert(fn.search("All three rows arrived.", "n") ~= 0 and has_line(0, "- TYPE: note"), vim.inspect(messages))
    vim.cmd.close()
    run("edit rows --append Progress -m Blocked", "Work is unavailable")
    run("finish " .. claim .. ' -m "The importer keeps every row."')
    assert(has_line(buf, "- STATUS: CLOSED") and has_line(buf, "The importer keeps every row."))
    assert(api.nvim_get_current_buf() == buf and vim.bo.modifiable)
    assert(completes("reopen ", id))
    run("reopen rows")
    assert(api.nvim_get_current_buf() == buf and has_line(buf, "- STATUS: OPEN"))
    local claimed = vim.json.decode(report("claim rows --json", '"available_actions"')).result
    assert(not vim.bo[buf].modifiable)
    run("claim --release " .. claimed.claim.id .. " --reason Later", "is released")
    assert(vim.bo[buf].modifiable)
    run("claim rows", "is active")
    run("finish " .. noted("Claim (c%-%w+)") .. " --result cancelled -m Cancelled")
    assert(vim.bo[buf].modifiable and has_line(buf, "- STATUS: CLOSED"))
    assert(vim.json.decode(report("show rows --json", '"workflow"')).result.workflow.result == "cancelled")
    run("claim --tag missing", "No task is ready")
    vim.cmd.close()
end

local function test_reviewed_task()
    run('add "Reviewed change" --slug reviewed --review human')
    local buf, id = api.nvim_get_current_buf(), fn.expand("%:p:h:t")
    run("claim reviewed", "is active")
    run("finish " .. noted("Claim (c%-%w+)") .. " -m Ready", "is submitted for review")
    assert(not vim.bo[buf].modifiable and has_line(buf, "- STATUS: OPEN"))
    assert(qf("list --type task --tag missing", 0) and completes("accept ", id))
    local rows = qf("list --type task", #vim.tbl_filter(function(path)
        return vim.tbl_contains(fn.readfile(path), "- STATUS: OPEN")
    end, fn.glob(root .. "/.lorebin/records/*/RECORD.md", false, true)))
    assert(vim.iter(rows):any(function(row) return row.text:find("[submitted] Reviewed change", 1, true) end))
    run('review reviewed --request -m "Add a test"', "is returned for changes")
    assert(vim.bo[buf].modifiable and api.nvim_get_current_buf() == buf)
    run("claim reviewed", "is active")
    run("finish " .. noted("Claim (c%-%w+)") .. ' -m "Added a test"', "is submitted for review")
    run("accept reviewed")
    assert(vim.bo[buf].modifiable and has_line(buf, "- STATUS: CLOSED"))
    vim.cmd.close()
end

local function test_independent_review()
    run('add "Check separately" --slug separate --tag independent --review independent')
    local buf, path = api.nvim_get_current_buf(), api.nvim_buf_get_name(0)
    run("claim separate", "is active")
    run("finish " .. noted("Claim (c%-%w+)") .. " -m Ready", "is submitted for review")
    assert(not vim.bo[buf].modifiable)
    local function phase()
        return qf("list --type task --tag independent", 1)[1].text
    end
    assert(phase() == "[review] Check separately")
    run("claim --review --agent reviewer", "is active")
    local claim = noted("Claim (c%-%w+)")
    run("add 'Review failed' --claim " .. claim .. " --agent reviewer --check failed")
    vim.cmd.close()
    run("claim " .. claim .. " --agent reviewer --release", "is released")
    assert(phase() == "[changes requested] Check separately")
    assert(vim.bo[buf].modifiable and vim.deep_equal(lines(buf), fn.readfile(path)))
    vim.cmd.close()
end

local function test_timeline_and_links()
    run('add "Rows stay in memory" --type fact --slug memory --context tool.zig=0.17')
    local fact, fact_id = api.nvim_get_current_buf(), fn.expand("%:p:h:t")
    run('add "Limit each batch" --type rule --slug batch --subject import.batch')
    local rule, rule_id = api.nvim_get_current_buf(), fn.expand("%:p:h:t")
    run("edit batch --link memory --dry-run", ("Would link: %s assumes %s"):format(rule_id, fact_id))
    assert(not has_line(rule, "- ASSUMES: " .. fact_id))
    api.nvim_buf_set_lines(rule, -1, -1, false, { "Unsaved" })
    run("edit batch --link memory", "Save")
    run("edit batch --title Preview --dry-run", "Would update " .. rule_id)
    run("timeline batch --hold --reason Wait", "Save")
    vim.cmd("edit!")
    run("edit batch --link memory", ("Linked: %s assumes %s"):format(rule_id, fact_id))
    assert(has_line(rule, "- ASSUMES: " .. fact_id))
    run("edit batch --link memory", "Already linked")
    run("edit batch --link memory --title Preview --dry-run", "Would update " .. rule_id)
    assert(notified("Already linked"))
    assert(completes("add --constraint ", fact_id))
    assert(completes("edit batch --link ", fact_id) and completes("edit batch --unlink ", fact_id))
    run("edit batch --constraint memory --read-only --dry-run", "(constraint)")
    assert(has_line(rule, "- ASSUMES: " .. fact_id))
    run("edit batch --constraint memory", "(constraint)")
    assert(has_line(rule, "- ASSUMES: " .. fact_id .. "+constraint"))
    assert(qf("show memory --references", 1)[1].bufnr == rule)
    report("tree memory", rule_id)
    report("tree batch --follow reasons --leads 'measured rows'", fact_id)
    report("tree batch --brief --relation assumes --depth 1", fact_id)
    report("context batch --all", fact_id)
    local linked = qf('recall "rows stay in memory" --local', 4)[4].text
    assert(linked:find(rule_id .. " assumes " .. fact_id .. " (constraint)", 1, true))
    run("edit batch --remove-constraint memory", "Updated")
    assert(has_line(rule, "- ASSUMES: " .. fact_id))
    qf("recall import.batch", 1)
    assert(vim.wait(4000, function() return notified("Subject import.batch is") end), vim.inspect(messages))
    run("edit batch --unlink memory --relation assumes", "Unlinked")
    assert(not has_line(rule, "- ASSUMES: " .. fact_id))
    local statement = vim.json.decode(report("show memory --full --json", '"statement"')).result.memory.statement
    run('add "Measured rows" -t note --slug measured')
    run("edit measured --link memory@" .. statement .. " --link batch", "supports " .. fact_id .. "@" .. statement)
    assert(notified("assesses " .. rule_id))
    run("edit measured --unlink memory@" .. statement .. " --unlink batch", "Unlinked")
    vim.cmd.close()
    run("timeline memory --plan verify --changed tool.zig", "Planned ")
    local action = noted("Planned (%w+)")
    report("timeline memory", action)
    report("list --needs-me --tool zig=0.18", fact_id)
    run("timeline memory --start " .. action .. " --tool zig=0.18", "Started " .. action)
    run('add "Rows still stay in memory" --type note --slug recheck')
    vim.cmd.close()
    run("timeline memory --complete " .. action .. " --note recheck", "Completed " .. action)
    assert(not vim.bo[fact].modified)
    assert(table.concat(lines(fact), "\n"):find(action, 1, true))
    assert(vim.iter(qf("doctor --all")):any(function(row)
        return row.bufnr == rule and row.text:find("no rationale") and row.text:find("Record why")
    end))
    run("timeline memory --plan verify --due 2030-01-01", "Planned ")
    run("timeline memory --cancel " .. noted("Planned (%w+)"), "Cancelled")
    run("timeline memory --assess consistent --note measured", "Assessed")
    local assessment = noted("Assessed (%w+)")
    run("timeline memory --withdraw --assessment " .. assessment .. " --reason Mistake", "Withdrew")
    run("timeline batch --hold --reason Wait", "Held")
    local hold = noted("Held (%w+)")
    assert(table.concat(lines(rule), "\n"):find(hold, 1, true))
    run("timeline batch --release " .. hold .. " --reason Ready", "Released")
    vim.cmd("only")
end

local function test_review(id)
    api.nvim_win_set_cursor(0, { 1, 0 })
    report("recall", "src/test file.lua:1")
    report("recall --read-only", "src/test file.lua:1")
    api.nvim_win_set_cursor(0, { 2, 0 })
    local current = report("recall", "src/test file.lua:2")
    assert(current == report("recall --line %", "src/test file.lua:2"))
    assert(current == report("recall --line %:2", "src/test file.lua:2"))
    report('recall --line "src/test file.lua:1"', "src/test file.lua:1")
    report("recall --file % -n 1 --max-bytes 500 --json", "Check the parser")
    report("context --file %", "Check the parser")
    git(root, "init", "--quiet")
    git(root, "add", "src/test file.lua")
    report("review --staged --tool zig=0.16", "Memories for staged changes")
    git(root, "commit", "--no-gpg-sign", "-m", id .. ": Save the sample source")
    report("review --commit HEAD", "Linked task " .. id)
    api.nvim_buf_set_lines(0, -1, -1, false, { "local cache_size = 100" })
    vim.cmd.write()
    report("review --diff --dependency db=2", "1 changed file")
    report("recall --subject missing", "No")
end

local function test_suggestions()
    run('add "Check cache" --inbox --file % --tag build --stdin', "is pending", "1,2")
    local proposal = noted("Suggestion (s%-%w+) is pending")
    assert(#proposal == 14)
    report("list --inbox", proposal)
    local prefix = proposal:sub(1, 6)
    run('review ' .. proposal .. ' --stdin --message "ignore"', "Choose one", "1")
    assert(completes("accept " .. prefix, proposal))
    assert(not completes("dismiss --withdraw ", proposal) and completes("recall --similar --id s-", proposal))
    run('add "Check cache" --inbox --unique --file %', proposal)
    run("edit " .. proposal .. " --add-tag verified --slug cache-review")
    report("list --inbox -f % --tag verified -t task", proposal)
    run('review cache-review --section "Local tests" -m "Confirmed in a clean tree" --reviewer Pat')
    report("show " .. proposal .. " --history", "Confirmed in a clean tree")
    report("show " .. proposal .. " --full", "local first = 3")
    report([[recall --similar "Check cache" --file %]], proposal)
    run("accept " .. prefix)
    assert(has_line(0, "- SUGGESTION: " .. proposal) and has_line(0, "- TAGS: build"))
    assert(has_line(0, "local first = 3") and not has_line(0, "Confirmed in a clean tree"))
    report("show " .. proposal, proposal)
    assert(completes("show " .. prefix, proposal))
    vim.cmd.close()
    run('add --type fact "Different idea" --inbox', "is pending")
    local idea = noted("Suggestion (s%-%w+)")
    report("list --inbox --status pending", idea)
    run("dismiss " .. idea .. " --message 'Already fixed'", "is dismissed")
    report("list --type task --status accepted", proposal)
    assert(report("list --status accepted --status dismissed", idea):find(proposal, 1, true))
    assert(completes("show s-", idea) and completes("recall --similar --id s-", idea))
    report("show " .. idea .. " --history", "Already fixed")
    run('add "Cache evidence" --inbox --message "Compare the logs"')
    local extra = noted("Suggestion (s%-%w+)")
    run("add 'Cache evidence' --slug cache-check")
    local buf = api.nvim_get_current_buf()
    report("recall --similar --id " .. extra, "Cache evidence")
    local accept = "accept " .. extra .. " --into cache-check"
    local function preview()
        local text = report(accept .. " --preview", "Compare the logs")
        return assert(text:match("Revision%s+(%x+)"))
    end
    local revision = preview()
    api.nvim_buf_set_lines(buf, -1, -1, false, { "", "Local change" })
    run(accept .. " --revision " .. revision, "Save")
    vim.cmd.write()
    run(accept .. " --revision " .. revision, "record or evidence changed")
    run(accept .. " --revision " .. preview())
    assert(api.nvim_get_current_buf() == buf and fn.search("Compare the logs", "n") ~= 0)
    report("policy", "manual")
    vim.cmd.close()
end

local function test_connected(id, outside)
    local other = tmp .. "/other project"
    fn.mkdir(other, "p")
    vim.cmd.cd(fn.fnameescape(other))
    run("project --init")
    local target = fn.readfile(other .. "/.lorebin/id")[1]
    assert(#target == 18 and vim.startswith(target, "p-"))
    vim.cmd.cd(fn.fnameescape(outside))
    local remote = shell("--root", other, "add", "--type", "fact", "--slug", "star", "Connected quasar")
    local qualified = target .. "/" .. remote
    local filename = other .. "/.lorebin/records/" .. remote .. "/RECORD.md"
    report("project --list", target)
    assert(completes("show p-", target))
    assert(completes("recall --project " .. target:sub(1, 6), target))
    assert(completes("project --connect ", target))
    report("show " .. target, "other project")
    report("project --connect " .. target, target)
    report("project --connect " .. target .. ' -m "Reads quasar data"', target)
    report("project --connections", "Reads quasar data")
    report("show other-project/star", "Connected quasar")
    run("edit " .. qualified, "local record ID")
    qf("recall quasar", 0)
    report("project --scope connected", "connected")
    local match = qf("recall quasar", 1)[1]
    assert(vim.uv.fs_realpath(api.nvim_buf_get_name(match.bufnr)) == vim.uv.fs_realpath(filename))
    assert(match.text:find(target, 1, true) and match.lnum == 1)
    local brief = qf("recall --titles quasar", 1)[1]
    assert(brief.bufnr == match.bufnr and brief.text == qualified .. "  Connected quasar")
    qf("recall --local quasar", 0)
    qf("recall --project " .. target .. " quasar", 1)
    assert(qf("recall --broad --connected quasar", 1)[1].text:find("term quasar", 1, true))
    local send = "add --to " .. target .. ' "Sample submission" --source ' .. id
    run(send .. " --stdin", "is pending", "1")
    local proposal = noted("Suggestion (s%-%w+)")
    report("list --outbox", proposal)
    assert(completes("review --reply ", proposal) and not completes("accept ", proposal))
    vim.cmd.split(fn.fnameescape(filename))
    assert(completes("accept ", proposal) and not completes("dismiss --withdraw ", proposal))
    run("review --request " .. proposal .. ' -m "Which version failed?"')
    vim.cmd.close()
    report("show " .. proposal .. " --history", "Which version failed?")
    run("review --reply " .. proposal .. " --section Versions --stdin", nil, "1")
    report("show " .. proposal .. " --history", "Versions")
    run("dismiss --withdraw " .. proposal .. ' --message "Already fixed"', "is withdrawn")
    report("list --outbox --status withdrawn", proposal)
    assert(completes("show s-", proposal))
    run('add --type fact "Follow the evidence" --source ' .. qualified)
    local link = assert(fn.search("^- SOURCE: ", "c"))
    assert(qf("show --references " .. qualified, 1)[1].lnum == link)
    vim.cmd.close()
    vim.cmd.new()
    qf("recall --global quasar", 1)
    assert(qf("recall --titles --global quasar", 1)[1].bufnr == match.bufnr)
    vim.cmd.close()
    vim.cmd.cd(fn.fnameescape(root))
    vim.cmd.split(fn.fnameescape(outside .. "/unrelated.lua"))
    local local_hit = qf("recall --titles --local zircon", 1)[1]
    local directory = vim.uv.fs_realpath(root .. "/.lorebin/records")
    assert(vim.startswith(vim.uv.fs_realpath(api.nvim_buf_get_name(local_hit.bufnr)), directory))
    vim.cmd.close()
    vim.cmd.cd(fn.fnameescape(outside))
    assert(fn.rename(other, tmp .. "/moved") == 0)
    qf("recall zircon", 1)
    assert(notified(target), vim.inspect(messages))
end

local function test_replacements()
    run('add --type fact "Obsolete cobalt check" --tag guide --slug original')
    local original, old_id = api.nvim_get_current_buf(), fn.expand("%:p:h:t")
    run('add --type fact "Current check" --tag guide --supersedes original')
    local current = api.nvim_get_current_buf()
    local id = fn.expand("%:p:h:t")
    run("edit " .. id .. " --contradicts original --supersedes original", "(contradicts, supersedes)")
    run("edit " .. id .. " --remove-contradicts original", "(supersedes)")
    local confirm = fn.confirm
    fn.confirm = function() error("Unexpected removal prompt") end
    for _, suffix in ipairs({ " --dry-run", "" }) do
        local blocker = qf("remove " .. id .. suffix, 1)[1]
        assert(blocker.bufnr == original and blocker.text:find("replaces " .. old_id, 1, true))
    end
    local blocked = vim.json.decode(report("remove " .. id .. " --json", '"replaces"')).result
    assert(blocked.replaces[1] == old_id and not blocked.removed)
    fn.confirm = confirm
    assert(qf("list --records --tag guide", 1)[1].bufnr == current)
    qf("list --records --tag guide --all", 2)
    assert(qf("recall --broad --local cobalt", 1)[1].bufnr == current)
    assert(qf("recall --local cobalt", 2)[2].text:find("Superseded by " .. id, 1, true))
    report("show original", id)
    run("edit original")
    assert(api.nvim_get_current_buf() == original)
    vim.cmd.close()
    vim.cmd.close()
    run('add "Keep logs" -t rule --slug baseline')
    vim.cmd.close()
    run('add "Keep logs for one day" -t rule --supersedes baseline')
    local one = fn.expand("%:p:h:t")
    vim.cmd.close()
    run('add "Keep logs for two days" -t rule --supersedes baseline')
    local two = fn.expand("%:p:h:t")
    local choices = qf("list --records --type rule", 3)
    assert((choices[1].text .. choices[2].text):find("Conflicts with " .. one, 1, true))
    report("show " .. one, two)
    local problems = qf("doctor")
    assert(vim.iter(problems):any(function(item) return item.text:find("competing current rule") end))
    vim.cmd.close()
end

local function test_remove(task, id)
    local attachment = fn.fnamemodify(task, ":h") .. "/evidence.txt"
    fn.writefile({ "Evidence" }, attachment)
    for _, suffix in ipairs({ " --dry-run", "" }) do
        local blocked = qf("remove " .. id .. suffix, 1)
        assert(blocked[1].lnum == 2 and blocked[1].text:find("Reference"))
        assert(fn.filereadable(task) == 1 and fn.filereadable(attachment) == 1)
    end

    run('add --type fact "Temporary draft" --slug disposable')
    local buf, filename = api.nvim_get_current_buf(), api.nvim_buf_get_name(0)
    local draft = fn.expand("%:p:h:t")
    assert(completes("remove ", draft) and completes("remove disposable --", "--dry-run"))
    run("remove disposable --dry-run", "Would remove " .. draft)
    assert(not notified("Attachments"))
    fn.writefile({ "Evidence", draft }, attachment)
    local mention = qf("remove disposable --dry-run", 1)[1]
    assert(api.nvim_buf_get_name(mention.bufnr) == attachment and mention.lnum == 2)
    assert(fn.delete(attachment) == 0)
    local folder = fn.fnamemodify(filename, ":h")
    fn.mkdir(folder .. "/runs")
    fn.writefile({ "Passed" }, folder .. "/runs/log.txt")
    fn.writefile({ "Evidence" }, folder .. "/evidence.txt")
    local function lists_attachments(text)
        return text:find("\nAttachments to delete:\n", 1, true) and text:find("\n  evidence.txt", 1, true)
            and text:find("\n  runs", 1, true)
    end
    run("remove disposable --dry-run", "Would remove " .. draft)
    assert(lists_attachments(messages[1][1]), messages[1][1])
    run("remove disposable --revision wrong", "Revision changed")
    api.nvim_buf_set_lines(buf, -1, -1, false, { "Unsaved" })
    run("remove disposable", "Save")
    vim.cmd("edit!")
    local confirm = fn.confirm
    fn.confirm = function(prompt, _, default)
        assert(prompt:find(draft, 1, true) and prompt:find("Temporary draft") and lists_attachments(prompt))
        assert(default == 1)
        return default
    end
    run("remove disposable")
    assert(fn.filereadable(filename) == 1 and api.nvim_buf_is_valid(buf))
    assert(fn.filereadable(folder .. "/evidence.txt") == 1)
    fn.confirm = function()
        fn.writefile({ "", "External edit" }, filename, "a")
        return 2
    end
    run("remove disposable", "Revision changed")
    run("remove disposable", "changed on disk")
    vim.cmd("edit!")
    fn.confirm = function() return 2 end
    run("remove disposable", "Removed " .. draft)
    assert(fn.isdirectory(folder) == 0 and not api.nvim_buf_is_valid(buf))
    qf('recall "Temporary draft" --local', 0)

    run('add --type fact "Another draft" --slug another')
    local file = api.nvim_buf_get_name(0)
    vim.cmd.bwipeout()
    vim.cmd.split(fn.fnameescape(file .. ".bak"))
    api.nvim_set_current_line("Keep this buffer")
    run("remove another", "Removed")
    fn.confirm = confirm
    assert(fn.filereadable(file) == 0 and api.nvim_get_current_line() == "Keep this buffer")
    vim.cmd("bwipeout!")
end

local function test_follow()
    local dir = tmp .. "/follow"
    fn.mkdir(dir, "p")
    shell("--root", dir, "project", "--init")
    local first = shell("--root", dir, "add", "First task")
    local second = shell("--root", dir, "add", "Second task", "--message", "See " .. first)
    local proposal = shell("--root", dir, "add", "Suggested fact", "--type", "fact", "--inbox", "--message", "Details")
    local function press(command, pattern, on_match)
        local before = api.nvim_get_current_buf()
        run('--root "' .. dir .. '" ' .. command)
        assert(vim.wait(4000, function() return api.nvim_get_current_buf() ~= before end), vim.inspect(messages))
        local listing = api.nvim_get_current_buf()
        local row = fn.search(pattern, "cw")
        assert(row > 0, pattern)
        if not on_match then fn.cursor(row, fn.col("$")) end
        api.nvim_feedkeys(vim.keycode("<CR>"), "xt", false)
        return listing
    end
    local function close(listing)
        vim.cmd("bwipeout!")
        if api.nvim_buf_is_valid(listing) then vim.cmd("bwipeout! " .. listing) end
    end
    for _, id in ipairs({ first, second }) do
        local listing = press("list", id)
        assert(vim.endswith(api.nvim_buf_get_name(0), "/" .. id .. "/RECORD.md"), api.nvim_buf_get_name(0))
        assert(vim.bo.modifiable and api.nvim_buf_is_valid(listing))
        close(listing)
    end
    local listing = press("list", proposal)
    assert(vim.wait(4000, function() return api.nvim_get_current_buf() ~= listing end), vim.inspect(messages))
    assert(table.concat(lines(), "\n"):find("Details", 1, true))
    close(listing)
    local claim = vim.json.decode(shell("--root", dir, "claim", first, "--json")).result.claim.id
    listing = press("list --mine --json", claim, true)
    assert(vim.wait(4000, function() return api.nvim_get_current_buf() ~= listing end), vim.inspect(messages))
    assert(table.concat(lines(), "\n"):find(claim, 1, true))
    close(listing)
    for _, command in ipairs({ "", "tree " .. second .. " --type task" }) do
        listing = press(command, second)
        assert(vim.endswith(api.nvim_buf_get_name(0), "/" .. second .. "/RECORD.md"), api.nvim_buf_get_name(0))
        close(listing)
    end
    listing = press("show " .. second .. " --full", "^# Second task")
    assert(api.nvim_get_current_buf() == listing)
    vim.cmd("bwipeout!")
end

local function test_highlighting()
    local dir = tmp .. "/highlighting"
    fn.mkdir(dir, "p")
    shell("--root", dir, "project", "--init")
    local first = shell("--root", dir, "add", "Fix tests", "--message", "Updated  twice")
    local goal = shell("--root", dir, "add", "Ship build 2 [beta] · soon", "--slug", "ship", "--requires", first)
    shell("--root", dir, "add", "Suggested fact", "--type", "fact", "--inbox", "--message", "Details")
    local home = api.nvim_get_current_win()
    vim.cmd("syntax on")
    local function highlights(command, expected)
        local before = api.nvim_get_current_buf()
        run('--root "' .. dir .. '" ' .. command)
        assert(vim.wait(4000, function() return api.nvim_get_current_buf() ~= before end), vim.inspect(messages))
        for text, group in pairs(expected) do
            local row, col = unpack(fn.searchpos("\\V" .. text, "cnw"))
            assert(row > 0, command .. " does not show " .. text .. ": " .. table.concat(lines(), "\n"))
            for _, at in ipairs({ col, col + #text - 1 }) do
                local found = fn.synIDattr(fn.synID(row, at, 1), "name")
                assert(found == group, ("%s: %s is %s, not %s"):format(command, text, found, group))
            end
        end
    end
    highlights("tree", {
        [goal] = "lorebinId", ["[task]"] = "lorebinType", ["ship"] = "lorebinSlug",
        ["Ship build 2 [beta]"] = "lorebinTitle", ["└──"] = "lorebinTree", [first] = "lorebinId",
    })
    highlights("list", { [goal] = "lorebinId", ["[task]"] = "lorebinType", ["2 tasks"] = "lorebinHint" })
    highlights("show " .. goal .. " --evidence", { ["Slug"] = "lorebinLabel", ["ship"] = "lorebinSlug" })
    highlights("show " .. first, { ["Updated  twice"] = "", ["Created"] = "lorebinHint" })
    highlights("help", { ["list"] = "lorebinOption" })
    assert(fn.synIDattr(fn.synIDtrans(fn.hlID("lorebinId")), "name") == "Function")
    vim.cmd("syntax off")
    api.nvim_set_current_win(home)
    vim.cmd.only()
end

local function test_worktree()
    local main, linked = tmp .. "/primary", tmp .. "/linked"
    fn.mkdir(main, "p")
    git(main, "init", "--quiet")
    shell("--root", main, "project", "--init")
    local id = shell("--root", main, "add", "Shared fact", "--type", "fact", "--slug", "base")
    git(main, "add", ".")
    git(main, "commit", "--quiet", "--no-gpg-sign", "-m", "Save the fact")
    git(main, "worktree", "add", "--quiet", linked)
    local there, here = '--root "' .. linked .. '" ', '--root "' .. main .. '" '
    run(there .. 'add "Private fact" --type fact', "Saved d-")
    run(there .. "edit base --add-tag later", "Saved draft d-")
    local draft = noted("Saved draft (d%-%w+)")
    run(there .. "edit base --publish")
    assert(api.nvim_get_current_line() == "# Shared fact" and not has_line(0, "- TAGS: later"))
    run(there .. "edit base --publish --add-tag direct", "Updated " .. id)
    assert(has_line(0, "- TAGS: direct"))
    vim.cmd.close()
    run(there .. 'add "Direct fact" --type fact --publish')
    assert(api.nvim_get_current_line() == "# Direct fact")
    vim.cmd.close()
    run(there .. "add " .. draft, "is pending")
    local proposal = noted("Suggestion (s%-%w+) is pending")
    run(there .. "accept " .. proposal, "primary checkout")
    run(here .. "edit base")
    local buf = api.nvim_get_current_buf()
    api.nvim_buf_set_lines(buf, -1, -1, false, { "Unsaved" })
    run(here .. "accept " .. proposal, "Save")
    vim.cmd("edit!")
    run(here .. "accept " .. proposal)
    assert(api.nvim_get_current_buf() == buf and has_line(buf, "- TAGS: later"))
    vim.cmd.close()
end

local function test_shared(transport)
    local host, guest = tmp .. "/" .. transport .. "/host", tmp .. "/" .. transport .. "/guest"
    fn.mkdir(host, "p")
    fn.mkdir(guest, "p")
    shell("--root", host, "project", "--init")
    local id = shell("--root", host, "add", "Shared finding", "--type", "fact", "--message", "Measured on the host.")
    vim.env.LOREBIN_TOKEN = shell("--root", host, "policy", "--grant", "tester", "--role", "editor")
    local address = "127.0.0.1:" .. (20000 + vim.uv.os_getpid() % 20000)
    if transport == "unix" then address = "unix:" .. tmp .. "/serve.sock" end
    run('--root "' .. host .. '" serve --listen "' .. address .. '"')
    local server = api.nvim_get_current_buf()
    local job = vim.bo[server].channel
    local ok, err = xpcall(function()
        assert(vim.bo[server].buftype == "terminal")
        assert(vim.wait(4000, function()
            return table.concat(lines(server), "\n"):find("Serving", 1, true)
        end), "The host did not start.")
        vim.cmd.cd(fn.fnameescape(guest))
        vim.cmd.new()
        local url = transport == "unix" and address or "http://" .. address
        report('project --join "' .. url .. '"', "p-")
        report("project --status", "joined")
        run("edit " .. id)
        local buf = api.nvim_get_current_buf()
        assert(not vim.bo.modifiable and has_line(buf, "Measured on the host."))
        run("edit " .. id .. ' -a Findings -m "Confirmed on the guest."', "Updated")
        assert(not vim.bo.modifiable and has_line(buf, "Confirmed on the guest."))
        vim.cmd.write()
        run("sync")
        assert(vim.wait(4000, function() return notified("Shared snapshot refreshed") end), vim.inspect(messages))
        local accepted = fn.readfile(host .. "/.lorebin/records/" .. id .. "/RECORD.md")
        assert(vim.tbl_contains(accepted, "Confirmed on the guest."))
        vim.cmd.close()
        vim.cmd.close()
    end, debug.traceback)
    fn.jobstop(job)
    fn.jobwait({ job }, 4000)
    if ok then
        vim.cmd.split(fn.fnameescape(guest .. "/.lorebin/records/" .. id .. "/RECORD.md"))
        vim.cmd.edit()
        assert(not vim.bo.modifiable, "A joined record is editable while the host is offline.")
        vim.cmd.bwipeout()
    end
    api.nvim_buf_delete(server, { force = true })
    vim.env.LOREBIN_TOKEN = nil
    assert(ok, err)
end

local function test()
    local outside = tmp
    fn.mkdir(root .. "/src", "p")
    vim.cmd.cd(fn.fnameescape(outside))
    test_matches_cli()
    test_cli()
    test_links()
    vim.cmd.cd(fn.fnameescape(root))
    run("project --init")
    local source = root .. "/src/test file.lua"
    fn.writefile({ "local first = 1", "local second = 2" }, source)
    vim.cmd.edit(fn.fnameescape(source))
    test_completion()
    vim.cmd.cd(fn.fnameescape(outside))
    local src = api.nvim_get_current_buf()
    run('add "Check the second value" --file %')
    local task = api.nvim_buf_get_name(0)
    local id = assert(task:match("/%.lorebin/records/([^/]+)/RECORD.md$"), task)
    assert(#id == 12)
    local short = id:sub(1, 4)
    assert(has_line(0, "- FILES: src/test file.lua"))
    local created = fn.getline(fn.search("^- CREATED: ", "n"))
    assert(created ~= "")
    api.nvim_set_current_win(fn.bufwinid(src))
    local cited = "local second = 2 -- See " .. id
    api.nvim_buf_set_lines(src, 1, 2, false, { cited })
    vim.cmd.write()
    local refs = qf("show --references " .. id, 1)
    assert(refs[1].bufnr == src and refs[1].lnum == 2)
    report("show " .. id, id)
    assert(qf("recall --broad --file %", 1)[1].text:find("file src/test file.lua", 1, true))
    qf('recall --file "src/test file.lua"', 1)
    run("edit " .. short)
    assert(api.nvim_buf_get_name(0) == task and #api.nvim_tabpage_list_wins(0) == 2)
    api.nvim_buf_set_lines(0, -1, -1, false, { "", "## Progress", "", "needle" })
    vim.cmd.write()
    qf("list --ready", 1)
    run("claim " .. short, "is active")
    local claim = noted("Claim (c%-%w+)")
    assert(api.nvim_buf_get_name(0) == task and not vim.bo.modifiable)
    qf("list --ready", 0)
    run("finish " .. claim .. " -m Checked")
    assert(has_line(0, "- STATUS: CLOSED") and has_line(0, "needle") and has_line(0, "Checked"))
    assert(vim.bo.modifiable and vim.tbl_contains(fn.readfile(task), created))
    qf("list --records --type task", 1)
    api.nvim_buf_set_lines(0, -1, -1, false, { "Unsaved" })
    run("reopen " .. short, "Save")
    vim.cmd("edit!")
    run('add --type fact -- "--help | $HOME"')
    assert(api.nvim_get_current_line() == "# --help | $HOME")
    run('add "Second choice" --type rule')
    qf("list --records --type rule", 1)
    qf("list --records --all", 3)
    run("edit " .. short)
    assert(api.nvim_buf_get_name(0) == task)
    assert(completes("edit " .. short, id))
    assert(qf("doctor", 3)[1].text:find("[improve]", 1, true))
    run('add "Check links" --slug links')
    run("claim links")
    run("finish " .. noted("Claim (c%-%w+)") .. " -m Checked")
    local status = fn.search("^- STATUS: CLOSED", "n")
    api.nvim_buf_set_lines(0, status, status, false, { "- REQUIRES: 000000000000" })
    vim.cmd.write()
    assert(qf("doctor", 4)[1].text:find("[fix] missing target 000000000000", 1, true))
    api.nvim_buf_set_lines(0, status, status, false, { "- VERIFIED: 2000-01-01", "- FILES: src/test file.lua" })
    api.nvim_buf_set_lines(0, -1, -1, false, { "", "## Next step", "", "Still here" })
    vim.cmd.write()
    report("show links", "Still here")
    local problems = qf("doctor -n 2", 2)
    assert(fn.getqflist({ title = 0 }).title:find("omitted"))
    assert((problems[1].text .. problems[2].text):find("nonempty Next step"))
    api.nvim_set_current_win(fn.bufwinid(src))
    fn.writefile({ "local first = 3", cited }, source)
    vim.cmd("only")
    vim.cmd("edit!")
    test_index(task)
    test_remove(task, id)
    test_checks()
    test_work()
    test_reviewed_task()
    test_independent_review()
    test_suggestions()
    test_replacements()
    test_connected(id, outside)
    vim.cmd.edit(fn.fnameescape(source))
    test_review(id)
    test_timeline_and_links()
    test_follow()
    test_highlighting()
    test_worktree()
    test_shared("http")
    if fn.has("unix") == 1 and #tmp < 93 then test_shared("unix") end
    require("lorebin").setup({ lorebin_cmd = "/nonexistent/lorebin" })
    vim.cmd.edit(fn.fnameescape(task))
    api.nvim_buf_set_lines(0, -1, -1, false, { "Still saved" })
    vim.cmd.write()
    assert(notified("sync failed") and fn.readfile(task)[fn.line("$")] == "Still saved")
end

local ok, err = xpcall(test, debug.traceback)
vim.cmd.cd(fn.fnameescape(plugin))
fn.delete(tmp, "rf")
assert(ok, err)
print("lorebin.nvim integration tests passed")
