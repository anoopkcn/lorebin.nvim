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
    assert(fn.getqflist({ id = 0 }).id ~= previous and #items == count,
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

local function noted(pattern)
    for _, msg in ipairs(messages) do
        local found = msg[1]:match(pattern)
        if found then return found end
    end
    error(pattern .. ": " .. vim.inspect(messages))
end

local function test_cli()
    report("", "lorebin <command>")
    report("version", "lorebin 0.14.0")
    report("--version", "lorebin 0.14.0")
    report("help proposal send", "proposal send PROJECT TITLE")
    report("record verify --stale --help", "record verify --stale")
    report("remember -h", "remember TITLE")
    report("work", "work <command>")
    report("skill show", "lorebin recall")
    run("serve", "in a terminal")
    run("suggestion list", "Unknown command")
    local dir = tmp .. "/quoted directory"
    local root_arg = '--root "' .. dir .. '"'
    fn.mkdir(dir, "p")
    run(root_arg .. " init")
    local function json(command)
        return vim.json.decode(report(root_arg .. " " .. command .. " --json", '"version":1')).result
    end
    assert(json("skill status --project --agent pi"))
    local item = json([[remember "Cache \"test\"" --slug cache --tag one -m "Keep $HOME | literal" --tag two]])
    assert(item.title == 'Cache "test"' and item.type == "finding")
    local full = json("show cache --full")
    assert(full.text:find("Keep $HOME | literal", 1, true) and full.text:find("one, two", 1, true))
    run(root_arg .. " record edit cache --revision old --title Other", "Revision changed")
    local project = json("project show")
    local renamed = "record edit " .. project.id .. "/cache --revision " .. item.revision .. " --title 'New name'"
    assert(json(renamed).title == "New name")
    run(root_arg .. " record edit " .. project.slug .. "/cache")
    assert(api.nvim_get_current_line() == "# New name")
    vim.cmd.close()
    run(root_arg .. ' remember "Missing quote', "Unclosed")
    run(root_arg .. ' remember "Bad flag" --invalid', "Supply a value")
    run(root_arg .. " --quiet work claim", "No task is ready")
    assert(#json("record list --all") == 1)
    report("project prefer '" .. dir .. "'", "quoted directory")
    local hit = qf([[search New\ name --local --brief ]] .. root_arg, 1)[1]
    assert(hit.text == item.id .. "  New name")
    vim.cmd.new()
    api.nvim_buf_set_lines(0, 0, -1, false, { "SELECT title FROM records", "WHERE slug = 'cache'" })
    report(root_arg .. " query --stdin", "New name", "1,2")
    vim.cmd("bwipeout!")
    run(root_arg .. ' remember "Body editor" -e --slug body')
    assert(vim.bo.buftype == "acwrite" and vim.bo.filetype == "markdown")
    api.nvim_set_current_line("Content from the draft")
    vim.cmd.write()
    assert(api.nvim_get_current_line() == "# Body editor", vim.inspect(messages))
    report("show body --full", "Content from the draft")
    vim.cmd.close()
    run(root_arg .. ' remember "Body editor" --check --edit')
    api.nvim_set_current_line("Keep my work")
    vim.cmd.write()
    assert(notified("Nothing saved") and api.nvim_get_current_line() == "Keep my work")
    vim.cmd("bwipeout!")
    run(root_arg .. ' remember "Private idea" --draft -m "Not ready"', "Saved d-")
    local private = noted("Saved (d%-%w+)")
    report(root_arg .. " draft list", "Private idea")
    assert(completes(root_arg .. " draft submit ", private) and completes(root_arg .. " show d-", private))
    run(root_arg .. " draft edit " .. private .. ' --title "Public idea"', "Saved " .. private)
    run(root_arg .. " draft submit " .. private)
    assert(api.nvim_get_current_line() == "# Public idea")
    vim.cmd.close()
    run(root_arg .. ' work add "Throwaway" --draft')
    run(root_arg .. " draft discard " .. noted("Saved (d%-%w+)"), "Discarded d-")
end

local function test_completion()
    for _, name in ipairs({ "remember", "recall", "work", "record", "proposal", "policy", "--version" }) do
        assert(completes("", name), name)
    end
    for _, name in ipairs({ "new", "edit", "remove", "similar", "why", "todo", "suggestion", "ls", "serve" }) do
        assert(not completes("", name), name)
    end
    assert(completes("work ", "claim") and completes("record ", "verify") and completes("proposal ", "review"))
    assert(completes("remember --", "--check") and completes("remember --", "--propose"))
    assert(completes("remember --", "--supersedes") and not completes("work add --", "--supersedes"))
    assert(completes("work add --", "--depends-on") and completes("work add --", "--based-on"))
    assert(completes("remember --type ", "constraint") and not completes("remember --type ", "work"))
    assert(completes("record list --type ", "work") and completes("record list --status ", "closed"))
    assert(completes("record edit x --", "--verified") and completes("record edit x --verified ", "now"))
    assert(completes("record edit x --input ", "%") and completes("record edit x --", "--add-based-on"))
    assert(completes("record verify --", "--stale") and completes("record verify --stale --", "--since"))
    assert(completes("record verify checks --", "--now") and not completes("record verify checks --", "--stale"))
    assert(not completes("record verify --stale --", "--now"))
    assert(completes("show x --", "--format") and completes("show x --format ", "markdown"))
    assert(completes("search --", "--similar") and completes("search --similar --", "--id"))
    assert(completes("search --", "--brief") and not completes("search --similar --", "--brief"))
    assert(completes("recall --", "--line") and completes("recall --line ", "%"))
    assert(completes("review --", "--staged") and completes("review --commit ", "HEAD"))
    assert(completes("work report a-1 --check ", "passed") and completes("work list --", "--mine"))
    assert(completes("proposal accept s-123 --", "--into") and completes("proposal send --", "--source"))
    assert(completes("proposal review --", "--section") and completes("proposal list --status ", "dismissed"))
    assert(completes("policy set ", "acceptance") and completes("policy set acceptance ", "automatic"))
    assert(completes("policy grant pat --role ", "worker") and completes("project scope ", "local"))
    assert(completes("remember 'Check parser' -", "-t") and completes("remember 'Check parser' --", "--tag"))
    assert(completes("query --", "--stdin") and completes("record remove --", "--revision"))
    assert(completes("help ", "recall") and completes("help work ", "finish") and completes("help --", "--all"))
    assert(completes("--json record list --", "--updated") and completes("search --", "--root"))
    assert(completes("work claim --", "--request-id") and completes("skill setup --agent ", "claude"))
    assert(not completes("work claim --agent ", "claude"))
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
        run(prefix .. "init")
        local id = shell("--root", dir, "remember", "Follow links", "-m", body)
        local folder = dir .. "/.lorebin/records/" .. id
        local record = folder .. "/RECORD.md"
        fn.writefile({ "attachment" }, folder .. "/attachment.txt")
        for _, mode in ipairs({ "direct", "plugin" }) do
            if mode == "direct" then vim.cmd.split(fn.fnameescape(record)) else run(prefix .. "record edit " .. id) end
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
    run([[remember "Look up passages"]])
    fn.writefile({ "", "## Findings", "", "External change" }, other_record, "a")
    api.nvim_buf_set_lines(0, -1, -1, false, {
        "", "## Findings", "", "Intro", "First zircon match.", "", "Second zircon match.", "", "Second zircon match.",
    })
    vim.cmd.write()
    local matches = qf("search --local zircon", 3)
    assert(matches[1].lnum == fn.line("$") - 4)
    assert(matches[2].lnum == fn.line("$") - 2 and matches[3].lnum == fn.line("$"))
    assert(matches[1].text:find("First zircon") and matches[1].text:find("Findings"))
    assert(matches[1].text:find("Look up passages") and matches[1].text:find("term zircon"))
    local brief = qf("search --brief --local zircon", 1)[1]
    assert(brief.bufnr == api.nvim_get_current_buf() and brief.lnum == 1)
    assert(brief.text == fn.expand("%:p:h:t") .. "  Look up passages")
    qf("search --max-bytes 1 zircon", 0)
    assert(notified("3 passages omitted"))
    qf("search --max-bytes 30 zircon", 1)
    assert(fn.getqflist({ title = 0 }).title:find("2 passages omitted"))
    run("sync")
    assert(vim.wait(4000, function() return notified("1 updated") end), vim.inspect(messages))
    report([[query "SELECT title FROM records WHERE title = 'Look up passages'"]], "Look up passages")
    report("list", "Look up passages")
    report("status", "standalone")
    vim.cmd.close()
    run('remember -- "--local argon"')
    assert(api.nvim_get_current_line() == "# --local argon")
    qf('search -- "--local argon"', 1)
    vim.cmd.close()
end

local function test_checks()
    local src = api.nvim_get_current_buf()
    run('remember "Check parser" --check --slug checks --verified now --input % --tool zig=0.15 --dependency db=1')
    local buf, id = api.nvim_get_current_buf(), fn.expand("%:p:h:t")
    assert(has_line(buf, "- Supplied input: src/test file.lua"))
    run("remember --check 'Check parser'", "Nothing saved")
    assert(notified(id) and api.nvim_get_current_buf() == buf)
    run("remember 'Check parser' --propose --check", id)
    report("show checks --brief", "Check parser")
    report("record verify checks --dependency db=2", "db 1 -> 2")
    report("record verify --stale --tool zig=0.16 -n 1", "zig 0.15 -> 0.16")
    api.nvim_buf_set_lines(buf, -1, -1, false, { "Unsaved" })
    run("record edit checks --verified now", "Save")
    run("record verify checks --now", "Save")
    vim.cmd("edit!")
    api.nvim_set_current_win(fn.bufwinid(src))
    local update = "record edit checks --verified now --input % --tool zig=0.16 --add-file % --append Findings --stdin"
    run(update, "Updated", "1")
    assert(has_line(buf, "- Supplied tool: zig=0.16") and has_line(buf, "local first = 3"))
    local stamp = assert(table.concat(lines(buf), "\n"):match("%- UPDATED: (%S+)"))
    local recent = qf("record list --updated -f % -n 1", 1)[1]
    assert(recent.bufnr == buf and recent.text:find(stamp, 1, true))
    run("record verify checks --now --tool zig=0.17 --input %", "Updated")
    assert(has_line(buf, "- Supplied tool: zig=0.17"))
    run('record edit checks --append "Next step" -m "Check the other inputs" --add-tag tested', "Updated")
    report("show checks --full", "Check the other inputs")
    run('record edit checks --clear "Next step"')
    run("record edit checks --verified 2026-01-03", "Updated")
    assert(has_line(buf, "- VERIFIED: 2026-01-03"))
    run('record edit checks --draft --title "Check the parser"', "Saved draft d-")
    local draft = noted("Saved draft (d%-%w+)")
    assert(api.nvim_buf_get_lines(buf, 0, 1, false)[1] == "# Check parser")
    api.nvim_buf_set_lines(buf, -1, -1, false, { "Unsaved" })
    run("draft submit " .. draft, "Save")
    api.nvim_set_current_win(fn.bufwinid(buf))
    vim.cmd("edit!")
    run("draft submit " .. draft)
    assert(api.nvim_get_current_buf() == buf and api.nvim_get_current_line() == "# Check the parser")
    report("record history checks", "Check parser")
    vim.cmd.close()
end

local function test_work()
    run('work add "Count rows" --slug rows --require-check --next "Run the importer"')
    local buf, id = api.nvim_get_current_buf(), fn.expand("%:p:h:t")
    assert(has_line(buf, "- STATUS: OPEN"))
    assert(completes("work claim ", id) and completes("work inspect ", id))
    report("work inspect rows", "Run the importer")
    run("work claim rows", "is active")
    local claim = noted("Claim (a%-%w+) on " .. id)
    assert(api.nvim_get_current_buf() == buf and not vim.bo.modifiable)
    local mine = qf("work list --mine", 1)[1]
    assert(mine.bufnr == buf and mine.text:find("Claimed as " .. claim, 1, true))
    assert(completes("work finish ", claim) and completes("show a-", claim))
    report("show " .. claim, claim)
    run("work renew " .. claim .. " --lease 600", "is active")
    run("work finish " .. claim .. " -m Done", "passing check")
    run("work report " .. claim .. " --check passed --metric rows=3 --stdin --edit", "Choose one")
    run("work report " .. claim .. " --check passed --metric rows=3 --edit")
    assert(vim.bo.buftype == "acwrite")
    api.nvim_set_current_line("All three rows arrived.")
    vim.cmd.write()
    assert(fn.search("All three rows arrived.", "n") ~= 0 and has_line(0, "- TYPE: observation"), vim.inspect(messages))
    vim.cmd.close()
    run("record edit rows --append Progress -m Blocked", "Work is unavailable")
    run("work finish " .. claim .. ' -m "The importer keeps every row."')
    assert(has_line(buf, "- STATUS: CLOSED") and has_line(buf, "The importer keeps every row."))
    assert(api.nvim_get_current_buf() == buf and vim.bo.modifiable)
    assert(completes("work reopen ", id))
    run("work reopen rows")
    assert(api.nvim_get_current_buf() == buf and has_line(buf, "- STATUS: OPEN"))
    run("work claim rows", "is active")
    assert(not vim.bo[buf].modifiable)
    run("work release " .. noted("Claim (a%-%w+)") .. " --reason Later", "is released")
    assert(vim.bo[buf].modifiable)
    run("work claim --tag missing", "No task is ready")
    vim.cmd.close()
end

local function test_review(id)
    api.nvim_win_set_cursor(0, { 1, 0 })
    report("recall", "src/test file.lua:1")
    api.nvim_win_set_cursor(0, { 2, 0 })
    local current = report("recall", "src/test file.lua:2")
    assert(current == report("recall --line %", "src/test file.lua:2"))
    assert(current == report("recall --line %:2", "src/test file.lua:2"))
    report('recall --line "src/test file.lua:1"', "src/test file.lua:1")
    report("recall --file % -n 1 --max-bytes 500", "Check the parser")
    report("explain " .. id, id)
    local function git(...)
        local args = { "git", "-C", root, "-c", "user.name=Lorebin tests", "-c", "user.email=test@example.invalid",
            "-c", "core.hooksPath=" .. tmp .. "/no-hooks" }
        local result = vim.system(vim.list_extend(args, { ... })):wait()
        assert(result.code == 0, result.stderr)
    end
    git("init", "--quiet")
    git("add", "src/test file.lua")
    report("review --staged --tool zig=0.16", "Staged changes")
    git("commit", "--no-gpg-sign", "-m", id .. ": Save the sample source")
    report("review --commit HEAD", "Linked task " .. id)
    api.nvim_buf_set_lines(0, -1, -1, false, { "local cache_size = 100" })
    vim.cmd.write()
    report("review --diff --dependency db=2", "1 changed file")
    report("review", "1 changed file")
end

local function test_proposals()
    run('work add "Check cache" --propose --file % --tag build --stdin', "is pending", "1,2")
    local proposal = noted("Proposal (s%-%w+) is pending")
    assert(#proposal == 14)
    report("proposal list", proposal)
    local prefix = proposal:sub(1, 6)
    run('proposal review ' .. proposal .. ' --stdin --message "ignore"', "Choose one", "1")
    assert(completes("proposal accept " .. prefix, proposal))
    assert(not completes("proposal withdraw ", proposal) and completes("search --similar --id s-", proposal))
    run('work add "Check cache" --propose --check --file %', proposal)
    run("proposal edit " .. proposal .. " --add-tag verified --slug cache-review")
    report("proposal list -f % --tag verified -t work", proposal)
    run('proposal review cache-review --section "Local tests" -m "Confirmed in a clean tree" --reviewer Pat')
    report("proposal history " .. proposal, "Confirmed in a clean tree")
    report("show " .. proposal .. " --full", "local first = 3")
    report([[search --similar "Check cache" --file %]], proposal)
    run("proposal accept " .. prefix)
    assert(has_line(0, "- SUGGESTION: " .. proposal) and has_line(0, "- TAGS: build"))
    assert(has_line(0, "local first = 3") and not has_line(0, "Confirmed in a clean tree"))
    report("show " .. proposal, proposal)
    assert(completes("show " .. prefix, proposal))
    vim.cmd.close()
    run('remember "Different idea" --propose', "is pending")
    local idea = noted("Proposal (s%-%w+)")
    report("proposal list --status pending", idea)
    run("proposal dismiss " .. idea .. " --message 'Already fixed'", "is dismissed")
    report("proposal list --all", "Already fixed")
    run('work add "Cache evidence" --propose --message "Compare the logs"')
    local extra = noted("Proposal (s%-%w+)")
    run("work add 'Cache evidence' --slug cache-check")
    local buf = api.nvim_get_current_buf()
    report("search --similar --id " .. extra, "Cache evidence")
    local accept = "proposal accept " .. extra .. " --into cache-check"
    local function preview()
        local text = report(accept .. " --preview", "Compare the logs")
        return assert(text:match("Revision:%s+(%x+)"))
    end
    local revision = preview()
    api.nvim_buf_set_lines(buf, -1, -1, false, { "", "Local change" })
    run(accept .. " --revision " .. revision, "Save")
    vim.cmd.write()
    run(accept .. " --revision " .. revision, "record or evidence changed")
    run(accept .. " --revision " .. preview())
    assert(api.nvim_get_current_buf() == buf and fn.search("Compare the logs", "n") ~= 0)
    report("policy show", "manual")
    vim.cmd.close()
end

local function test_connected(id, outside)
    local other = tmp .. "/other project"
    fn.mkdir(other, "p")
    vim.cmd.cd(fn.fnameescape(other))
    run("init")
    local target = fn.readfile(other .. "/.lorebin/id")[1]
    assert(#target == 18 and vim.startswith(target, "p-"))
    vim.cmd.cd(fn.fnameescape(outside))
    local remote = shell("--root", other, "remember", "--slug", "star", "Connected quasar")
    local qualified = target .. "/" .. remote
    local filename = other .. "/.lorebin/records/" .. remote .. "/RECORD.md"
    report("project list", target)
    assert(completes("show p-", target))
    assert(completes("search --project " .. target:sub(1, 6), target))
    assert(completes("project connect ", target))
    report("show " .. target, "other project")
    report("project connect " .. target, target)
    report("project connections", target)
    report("show other-project/star", "Connected quasar")
    run("record edit " .. qualified, "local record ID")
    local match = qf("search quasar", 1)[1]
    assert(vim.uv.fs_realpath(api.nvim_buf_get_name(match.bufnr)) == vim.uv.fs_realpath(filename))
    assert(match.text:find(target, 1, true) and match.lnum == 1)
    local brief = qf("search --brief quasar", 1)[1]
    assert(brief.bufnr == match.bufnr and brief.text == qualified .. "  Connected quasar")
    qf("search --local quasar", 0)
    qf("search --project " .. target .. " quasar", 1)
    report("recall --connected quasar", "Connected quasar")
    local send = "proposal send " .. target .. ' "Sample submission" --source ' .. id
    run(send .. " --stdin", "is pending", "1")
    local proposal = noted("Proposal (s%-%w+)")
    report("proposal list --sent", proposal)
    assert(completes("proposal reply ", proposal) and not completes("proposal accept ", proposal))
    vim.cmd.split(fn.fnameescape(filename))
    assert(completes("proposal accept ", proposal) and not completes("proposal withdraw ", proposal))
    run("proposal request " .. proposal .. ' -m "Which version failed?"')
    vim.cmd.close()
    report("proposal history " .. proposal, "Which version failed?")
    run("proposal reply " .. proposal .. " --section Versions --stdin", nil, "1")
    report("proposal history " .. proposal, "Versions")
    run("proposal withdraw " .. proposal .. ' --message "Already fixed"', "is withdrawn")
    report("proposal list --sent --status withdrawn", proposal)
    assert(completes("show s-", proposal))
    run('remember "Follow the evidence" --source ' .. qualified)
    local link = assert(fn.search("^- SOURCE: ", "c"))
    assert(qf("ref " .. qualified, 1)[1].lnum == link)
    vim.cmd.close()
    vim.cmd.new()
    qf("search --global quasar", 1)
    assert(qf("search --brief --global quasar", 1)[1].bufnr == match.bufnr)
    vim.cmd.close()
    vim.cmd.cd(fn.fnameescape(root))
    vim.cmd.split(fn.fnameescape(outside .. "/unrelated.lua"))
    local local_hit = qf("search --brief --local zircon", 1)[1]
    local directory = vim.uv.fs_realpath(root .. "/.lorebin/records")
    assert(vim.startswith(vim.uv.fs_realpath(api.nvim_buf_get_name(local_hit.bufnr)), directory))
    vim.cmd.close()
    vim.cmd.cd(fn.fnameescape(outside))
    assert(fn.rename(other, tmp .. "/moved") == 0)
    qf("search zircon", 3)
    assert(notified("Skipping unavailable project " .. target))
end

local function test_replacements()
    run('remember "Obsolete cobalt check" --tag guide --slug original')
    local original = api.nvim_get_current_buf()
    run('remember "Current check" --tag guide --supersedes original')
    local current = api.nvim_get_current_buf()
    local id = fn.expand("%:p:h:t")
    assert(qf("record list --tag guide", 1)[1].bufnr == current)
    qf("record list --tag guide --all", 2)
    assert(qf("search --local cobalt", 1)[1].bufnr == current)
    report("show original", id)
    run("record edit original")
    assert(api.nvim_get_current_buf() == original)
    vim.cmd.close()
    vim.cmd.close()
    run('remember "Keep logs" -t decision --slug baseline')
    vim.cmd.close()
    run('remember "Keep logs for one day" -t decision --supersedes baseline')
    local one = fn.expand("%:p:h:t")
    vim.cmd.close()
    run('remember "Keep logs for two days" -t decision --supersedes baseline')
    local two = fn.expand("%:p:h:t")
    local choices = qf("record list --type decision", 3)
    assert((choices[1].text .. choices[2].text):find("Conflicts with " .. one, 1, true))
    report("show " .. one, two)
    local problems = qf("doctor", 3)
    assert(vim.iter(problems):any(function(item) return item.text:find("competing current decision") end))
    vim.cmd.close()
end

local function test_remove(task, id)
    local attachment = fn.fnamemodify(task, ":h") .. "/evidence.txt"
    fn.writefile({ "Evidence" }, attachment)
    local blocked = qf("record remove " .. id .. " --dry-run", 2)
    assert(blocked[1].lnum == 2 and blocked[1].text:find("Reference"))
    assert(api.nvim_buf_get_name(blocked[2].bufnr) == attachment)
    assert(fn.filereadable(task) == 1 and fn.filereadable(attachment) == 1)

    run('remember "Temporary draft" --slug disposable')
    local buf, filename = api.nvim_get_current_buf(), api.nvim_buf_get_name(0)
    local draft = fn.expand("%:p:h:t")
    assert(completes("record remove ", draft) and completes("record remove disposable --", "--dry-run"))
    run("record remove disposable --dry-run", "Would remove " .. draft)
    run("record remove disposable --revision wrong", "Revision changed")
    api.nvim_buf_set_lines(buf, -1, -1, false, { "Unsaved" })
    run("record remove disposable", "Save")
    vim.cmd("edit!")
    local confirm = fn.confirm
    fn.confirm = function(prompt, _, default)
        assert(prompt:find(draft, 1, true) and prompt:find("Temporary draft"))
        assert(default == 1)
        return default
    end
    run("record remove disposable")
    assert(fn.filereadable(filename) == 1 and api.nvim_buf_is_valid(buf))
    fn.confirm = function()
        fn.writefile({ "", "External edit" }, filename, "a")
        return 2
    end
    run("record remove disposable", "Revision changed")
    run("record remove disposable", "changed on disk")
    vim.cmd("edit!")
    fn.confirm = function() return 2 end
    run("record remove disposable", "Removed " .. draft)
    assert(fn.filereadable(filename) == 0 and not api.nvim_buf_is_valid(buf))
    qf('search "Temporary draft" --local', 0)

    run('remember "Another draft" --slug another')
    local file = api.nvim_buf_get_name(0)
    vim.cmd.bwipeout()
    vim.cmd.split(fn.fnameescape(file .. ".bak"))
    api.nvim_set_current_line("Keep this buffer")
    run("record remove another", "Removed")
    fn.confirm = confirm
    assert(fn.filereadable(file) == 0 and api.nvim_get_current_line() == "Keep this buffer")
    vim.cmd("bwipeout!")
end

local function test_shared()
    local host, guest = tmp .. "/host", tmp .. "/guest"
    fn.mkdir(host, "p")
    fn.mkdir(guest, "p")
    shell("--root", host, "init")
    local id = shell("--root", host, "remember", "Shared finding", "-m", "Measured on the host.")
    vim.env.LOREBIN_TOKEN = shell("--root", host, "policy", "grant", "tester", "--role", "editor")
    local address = "127.0.0.1:" .. (20000 + vim.uv.os_getpid() % 20000)
    local serving = false
    local function watch(_, data)
        if data and data:find("Serving", 1, true) then serving = true end
    end
    local server = vim.system({ cli, "--root", host, "serve", "--listen", address }, { stdout = watch, stderr = watch })
    local ok, err = xpcall(function()
        assert(vim.wait(4000, function() return serving end), "The host did not start.")
        vim.cmd.cd(fn.fnameescape(guest))
        vim.cmd.new()
        report("project join http://" .. address, "p-")
        report("status", "joined")
        run("record edit " .. id)
        local buf = api.nvim_get_current_buf()
        assert(not vim.bo.modifiable and has_line(buf, "Measured on the host."))
        run("record edit " .. id .. ' --append Findings -m "Confirmed on the guest."', "Updated")
        assert(not vim.bo.modifiable and has_line(buf, "Confirmed on the guest."))
        vim.cmd.write()
        run("sync")
        assert(vim.wait(4000, function() return notified("Shared snapshot refreshed") end), vim.inspect(messages))
        local accepted = fn.readfile(host .. "/.lorebin/records/" .. id .. "/RECORD.md")
        assert(vim.tbl_contains(accepted, "Confirmed on the guest."))
        vim.cmd.close()
        vim.cmd.close()
    end, debug.traceback)
    server:kill("sigterm")
    vim.env.LOREBIN_TOKEN = nil
    assert(ok, err)
end

local function test()
    local outside = tmp
    fn.mkdir(root .. "/src", "p")
    vim.cmd.cd(fn.fnameescape(outside))
    test_cli()
    test_links()
    vim.cmd.cd(fn.fnameescape(root))
    run("init")
    local source = root .. "/src/test file.lua"
    fn.writefile({ "local first = 1", "local second = 2" }, source)
    vim.cmd.edit(fn.fnameescape(source))
    test_completion()
    vim.cmd.cd(fn.fnameescape(outside))
    local src = api.nvim_get_current_buf()
    run('work add "Check the second value" --file %')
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
    local refs = qf("ref " .. id, 1)
    assert(refs[1].bufnr == src and refs[1].lnum == 2)
    report("show " .. id, id)
    assert(qf("search --file %", 1)[1].text:find("file src/test file.lua", 1, true))
    qf('search --file "src/test file.lua"', 1)
    run("record edit " .. short)
    assert(api.nvim_buf_get_name(0) == task and #api.nvim_tabpage_list_wins(0) == 2)
    api.nvim_buf_set_lines(0, -1, -1, false, { "", "## Progress", "", "needle" })
    vim.cmd.write()
    qf("work list --ready", 1)
    run("work claim " .. short, "is active")
    local claim = noted("Claim (a%-%w+)")
    assert(api.nvim_buf_get_name(0) == task and not vim.bo.modifiable)
    qf("work list --ready", 0)
    run("work finish " .. claim .. " -m Checked")
    assert(has_line(0, "- STATUS: CLOSED") and has_line(0, "needle") and has_line(0, "Checked"))
    assert(vim.bo.modifiable and vim.tbl_contains(fn.readfile(task), created))
    qf("record list --status closed", 1)
    api.nvim_buf_set_lines(0, -1, -1, false, { "Unsaved" })
    run("work reopen " .. short, "Save")
    vim.cmd("edit!")
    run('remember -- "--help | $HOME"')
    assert(api.nvim_get_current_line() == "# --help | $HOME")
    run('remember "Second choice" --type decision')
    qf("record list --type decision", 1)
    qf("record list -a", 3)
    run("record edit " .. short)
    assert(api.nvim_buf_get_name(0) == task)
    assert(completes("record edit " .. short, id))
    qf("doctor", 0)
    run('work add "Check links" --slug links')
    api.nvim_buf_set_lines(0, -1, -1, false, { "- DEPENDS-ON: 000000000000" })
    vim.cmd.write()
    qf("doctor", 1)
    local status = fn.search("^- STATUS: OPEN", "n")
    api.nvim_buf_set_lines(0, status - 1, status, false, { "- STATUS: CLOSED" })
    api.nvim_buf_set_lines(0, -1, -1, false, {
        "- VERIFIED: 2000-01-01", "- FILES: src/test file.lua", "", "## Next step", "", "Still here",
    })
    vim.cmd.write()
    report("show links", "Still here")
    local problems = qf("doctor", 2)
    assert((problems[1].text .. problems[2].text):find("nonempty Next step"))
    api.nvim_set_current_win(fn.bufwinid(src))
    fn.writefile({ "local first = 3", cited }, source)
    vim.cmd("only")
    vim.cmd("edit!")
    test_index(task)
    test_remove(task, id)
    test_checks()
    test_work()
    test_proposals()
    test_replacements()
    test_connected(id, outside)
    vim.cmd.edit(fn.fnameescape(source))
    test_review(id)
    test_shared()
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
