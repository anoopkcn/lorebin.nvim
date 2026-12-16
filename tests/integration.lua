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

local function test_cli()
    report("", "lorebin <command>")
    report("version", "lorebin 0.12.0")
    report("--version", "lorebin 0.12.0")
    report("help suggestion send", "suggestion send PROJECT TITLE")
    report("show --stale --help", "show --stale")
    report("new -h", "new TITLE")
    report("skill show records", "Write and maintain records")
    local dir = tmp .. "/quoted directory"
    local root_arg = '--root "' .. dir .. '"'
    fn.mkdir(dir, "p")
    run(root_arg .. " init")
    local function json(command)
        return vim.json.decode(report(root_arg .. " " .. command .. " --json", '"version":1')).result
    end
    assert(json("skill status --project --agent pi"))
    local item = json([[new "Cache \"test\"" --slug cache -t note --tag one -m "Keep $HOME | literal" --tag two]])
    assert(item.title == 'Cache "test"' and item.type == "note")
    local full = json("show cache --full")
    assert(full.text:find("Keep $HOME | literal", 1, true) and full.text:find("one, two", 1, true))
    run(root_arg .. " edit cache --revision old --title Other", "Revision changed")
    local project = json("project")
    assert(json("edit " .. project.id .. "/cache --revision " .. item.revision .. " --title 'New name'").title == "New name")
    run(root_arg .. " edit " .. project.slug .. "/cache")
    assert(api.nvim_get_current_line() == "# New name")
    vim.cmd.close()
    run(root_arg .. ' new "Missing quote', "Unclosed")
    run(root_arg .. ' new "Bad flag" --invalid', "Supply a value")
    assert(#json("ls --all") == 1)
    report("project prefer '" .. dir .. "'", "quoted directory")
    local hit = qf([[search New\ name --local --brief ]] .. root_arg, 1)[1]
    assert(hit.text == item.id .. "  New name")
    vim.cmd.new()
    api.nvim_buf_set_lines(0, 0, -1, false, { "SELECT title FROM records", "WHERE slug = 'cache'" })
    report(root_arg .. " query --stdin", "New name", "1,2")
    vim.cmd("bwipeout!")
    run(root_arg .. ' new "Body editor" -e --slug draft')
    assert(vim.bo.buftype == "acwrite" and vim.bo.filetype == "markdown")
    api.nvim_set_current_line("Content from the draft")
    vim.cmd.write()
    assert(api.nvim_get_current_line() == "# Body editor", vim.inspect(messages))
    report("show draft --full", "Content from the draft")
    vim.cmd.close()
    run(root_arg .. ' new "Body editor" --check --edit')
    api.nvim_set_current_line("Keep my work")
    vim.cmd.write()
    assert(notified("Nothing saved") and api.nvim_get_current_line() == "Keep my work")
    vim.cmd("bwipeout!")
    local files = { dir .. "/first.lua", dir .. "/second.lua" }
    for _, file in ipairs(files) do fn.writefile({ "-- TODO: Test conversion" }, file) end
    vim.cmd.split(fn.fnameescape(files[1]))
    api.nvim_set_current_line("Unsaved work")
    run("todo --apply", "Save")
    assert(fn.readfile(files[2])[1] == "-- TODO: Test conversion")
    vim.cmd("edit!")
    local converted = qf("todo --apply", 2)
    assert(converted[1].text:find("Test conversion") and api.nvim_get_current_line():find("TASK%("))
    assert(fn.readfile(files[2])[1]:find("TASK%("))
    assert(#json("todo --apply") == 0)
    vim.cmd.close()
end

local function test_completion()
    assert(completes("ls --", "--current") and completes("list --", "--updated"))
    assert(completes("new --", "--check") and completes("edit --verified ", "now"))
    assert(completes("edit --", "--verified") and completes("edit --input ", "%"))
    assert(completes("show --", "--brief") and completes("show --", "--stale"))
    assert(completes("show --stale --", "--since") and completes("similar --", "--id"))
    assert(completes("show checks --evidence --", "--dependency"))
    assert(not completes("show checks --", "--stale") and not completes("show --evidence --", "--since"))
    assert(completes("search --", "--brief") and completes("why --", "--staged"))
    assert(completes("suggestion ", "review") and completes("suggestion accept s-123 --", "--into"))
    assert(completes("suggestion send --", "--source") and completes("suggestion review --", "--section"))
    assert(completes("suggestion list --status ", "dismissed"))
    assert(not completes("suggestion new --type ", "decision"))
    assert(not completes("new --", "--inbox") and not completes("list --", "--outbox"))
    assert(not completes("show --", "--history") and not completes("show --", "--similar"))
    for _, name in ipairs({ "accept", "find", "goto", "yank", "close" }) do assert(not completes("", name)) end
    for _, name in ipairs({ "version", "help", "todo", "skill", "ls", "suggestion" }) do assert(completes("", name)) end
    assert(completes("new 'Check parser' -", "-t") and completes("new 'Check parser' --", "--tag"))
    assert(completes("todo --", "--apply") and completes("todo --", "--line"))
    assert(completes("query --", "--stdin") and completes("remove --", "--revision"))
    assert(completes("help suggestion ", "send") and completes("skill show ", "records"))
    assert(completes("help show ", "--stale"))
    assert(completes("--json list --", "--current") and completes("search --", "--root"))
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
        local result = vim.system({ cli, "--root", dir, "new", "Follow links", "-m", body }, { text = true }):wait()
        assert(result.code == 0, result.stderr)
        local id = vim.trim(result.stdout)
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
    run([[new "Look up passages"]])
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
    vim.cmd.close()
    run('new -- "--local argon"')
    assert(api.nvim_get_current_line() == "# --local argon")
    qf('search -- "--local argon"', 1)
    vim.cmd.close()
end

local function test_checks()
    local src = api.nvim_get_current_buf()
    run('new "Check parser" --check --slug checks --verified now --input % --tool zig=0.15 --dependency db=1')
    local buf, id = api.nvim_get_current_buf(), fn.expand("%:p:h:t")
    assert(vim.tbl_contains(api.nvim_buf_get_lines(buf, 0, -1, false), "- Supplied input: src/test file.lua"))
    run("new --check 'Check parser'", "Nothing saved")
    assert(notified(id) and api.nvim_get_current_buf() == buf)
    run("suggestion new 'Check parser' --check", id)
    report("show checks --brief", "Check parser")
    report("show checks --evidence --dependency db=2", "db 1 -> 2")
    report("show --stale --tool zig=0.16 -n 1", "zig 0.15 -> 0.16")
    api.nvim_buf_set_lines(buf, -1, -1, false, { "Unsaved" })
    run("edit checks --verified now", "Save")
    vim.cmd("edit!")
    api.nvim_set_current_win(fn.bufwinid(src))
    run("edit checks --verified now --input % --tool zig=0.16 --add-file % --append Findings --stdin", "Updated", "1")
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    assert(vim.tbl_contains(lines, "- Supplied tool: zig=0.16"))
    assert(vim.tbl_contains(lines, "-- TODO: changed on disk"))
    local stamp = assert(table.concat(lines, "\n"):match("%- UPDATED: (%S+)"))
    local recent = qf("ls --updated -f % -n 1", 1)[1]
    assert(recent.bufnr == buf and recent.text:find(stamp, 1, true))
    run('edit checks --append "Next step" -m "Check the other inputs" --add-tag tested', "Updated")
    report("show checks --brief", "Check the other inputs")
    run('edit checks --clear "Next step"')
    run("edit checks --status closed --verified 2026-01-03", "Updated")
    assert(vim.tbl_contains(api.nvim_buf_get_lines(buf, 0, -1, false), "- VERIFIED: 2026-01-03"))
    api.nvim_set_current_win(fn.bufwinid(buf))
    vim.cmd.close()
end

local function test_why(id)
    api.nvim_win_set_cursor(0, { 1, 0 })
    report("why", "src/test file.lua:1")
    api.nvim_win_set_cursor(0, { 2, 0 })
    local current = report("why", "src/test file.lua:2")
    assert(current == report("why --file % --line 2", "src/test file.lua:2"))
    report('why --file "src/test file.lua" --line 1', "src/test file.lua:1")
    report('why "src/test file.lua:2" -n 1', "src/test file.lua:2")
    local function git(...)
        local args = { "git", "-C", root, "-c", "user.name=Lorebin tests", "-c", "user.email=test@example.invalid",
            "-c", "core.hooksPath=" .. tmp .. "/no-hooks" }
        local result = vim.system(vim.list_extend(args, { ... })):wait()
        assert(result.code == 0, result.stderr)
    end
    git("init", "--quiet")
    git("add", "src/test file.lua")
    report("why --staged --tool zig=0.16", "Staged changes")
    git("commit", "--no-gpg-sign", "-m", id .. ": Save the sample source")
    report("why HEAD", "Linked task " .. id)
    report("why -f % --line 2 --max-bytes 500", id)
    api.nvim_buf_set_lines(0, -1, -1, false, { "local cache_size = 100" })
    vim.cmd.write()
    report("why --diff --dependency db=2", "1 changed file")
end

local function test_suggestions()
    run('suggestion new "Check cache" --file % --tag build --stdin', nil, "1,2")
    local proposal = assert(report("suggestion list", "Check cache"):match("^([%w%-]+)"))
    assert(#proposal == 14 and vim.startswith(proposal, "s-"))
    local prefix = proposal:sub(1, 6)
    run('suggestion review ' .. proposal .. ' --stdin --message "ignore"', "Choose one", "1")
    assert(completes("suggestion accept " .. prefix, proposal))
    assert(not completes("suggestion withdraw ", proposal) and completes("similar --id s-", proposal))
    run('suggestion new "Check cache" --check --file %', proposal)
    run("suggestion edit " .. proposal .. " --add-tag verified --slug cache-review")
    report("suggestion list -f % --tag verified -t task", proposal)
    run('suggestion review cache-review --section "Local tests" -m "Confirmed in a clean tree" --reviewer Pat')
    report("suggestion history " .. proposal, "Confirmed in a clean tree")
    report("show " .. proposal .. " --full", "-- TODO: changed on disk")
    report([[similar "Check cache" --file %]], proposal)
    run("suggestion accept " .. prefix)
    local record = api.nvim_buf_get_lines(0, 0, -1, false)
    assert(vim.tbl_contains(record, "- SUGGESTION: " .. proposal))
    assert(vim.tbl_contains(record, "- TAGS: build"))
    assert(vim.tbl_contains(record, "-- TODO: changed on disk"))
    assert(not vim.tbl_contains(record, "Confirmed in a clean tree"))
    report("show " .. proposal, proposal)
    assert(completes("show " .. prefix, proposal))
    vim.cmd.close()
    run('suggestion new "Different idea" --type note')
    local idea = assert(report("suggestion list --status pending", "Different idea"):match("^([%w%-]+)"))
    run("suggestion dismiss " .. idea .. " --message 'Already fixed'")
    report("suggestion list --all", "Already fixed")
    run('suggestion new "Cache evidence" --message "Compare the logs"')
    local extra = assert(report("suggestion list", "Cache evidence"):match("^([%w%-]+)"))
    run("new 'Cache evidence' --slug cache-check")
    local buf = api.nvim_get_current_buf()
    report("similar --id " .. extra, "Cache evidence")
    local accept = "suggestion accept " .. extra .. " --into cache-check"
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
    local result = vim.system({ cli, "--root", other, "new", "--slug", "star", "Connected quasar" }, { text = true }):wait()
    assert(result.code == 0, result.stderr)
    local remote = vim.trim(result.stdout)
    local qualified = target .. "/" .. remote
    local filename = other .. "/.lorebin/records/" .. remote .. "/RECORD.md"
    report("project list", target)
    assert(completes("show p-", target))
    assert(completes("search --project " .. target:sub(1, 6), target))
    assert(completes("project scope ", "local"))
    report("show " .. target, "other project")
    report("project connect " .. target, "enabled")
    report("project connections", target)
    report("show other-project/star", "Connected quasar")
    run("edit " .. qualified, "local record ID")
    local match = qf("search quasar", 1)[1]
    assert(vim.uv.fs_realpath(api.nvim_buf_get_name(match.bufnr)) == vim.uv.fs_realpath(filename))
    assert(match.text:find(target, 1, true) and match.lnum == 1)
    local brief = qf("search --brief quasar", 1)[1]
    assert(brief.bufnr == match.bufnr and brief.text == qualified .. "  Connected quasar")
    qf("search --local quasar", 0)
    qf("search --project " .. target .. " quasar", 1)
    local send = "suggestion send " .. target .. ' "Sample submission" --source ' .. id
    run(send .. " --stdin", nil, "1")
    local suggestion = assert(report("suggestion list", "Sample"):match("^([%w%-]+)"))
    assert(completes("suggestion reply ", suggestion) and not completes("suggestion accept ", suggestion))
    vim.cmd.split(fn.fnameescape(filename))
    assert(completes("suggestion accept ", suggestion) and not completes("suggestion withdraw ", suggestion))
    run("suggestion request " .. suggestion .. ' -m "Which version failed?"')
    vim.cmd.close()
    report("suggestion history " .. suggestion, "Which version failed?")
    run("suggestion reply " .. suggestion .. " --section Versions --stdin", nil, "1")
    report("suggestion history " .. suggestion, "Versions")
    run("suggestion withdraw " .. suggestion .. ' --message "Already fixed"')
    report("suggestion list --status withdrawn", suggestion)
    assert(completes("show s-", suggestion))
    run('new "Follow the evidence" --source ' .. qualified)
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
    run('new "Obsolete cobalt check" --type note --tag guide --slug original')
    local original = api.nvim_get_current_buf()
    run('new "Current check" --type note --tag guide --supersedes original')
    local current = api.nvim_get_current_buf()
    local id = fn.expand("%:p:h:t")
    qf("list --tag guide", 0)
    assert(qf("list --current --tag guide", 1)[1].bufnr == current)
    qf("list --tag guide --all", 2)
    assert(qf("search --local cobalt", 1)[1].bufnr == current)
    report("show original", id)
    run("edit original")
    assert(api.nvim_get_current_buf() == original)
    vim.cmd.close()
    vim.cmd.close()
    run('new "Keep logs" -t decision --slug baseline')
    vim.cmd.close()
    run('new "Keep logs for one day" -t decision --supersedes baseline')
    local one = fn.expand("%:p:h:t")
    vim.cmd.close()
    run('new "Keep logs for two days" -t decision --supersedes baseline')
    local two = fn.expand("%:p:h:t")
    local choices = qf("list --type decision", 3)
    assert((choices[1].text .. choices[2].text):find("Conflicts with " .. one, 1, true))
    report("show " .. one, two)
    local problems = qf("doctor", 3)
    assert(vim.iter(problems):any(function(item) return item.text:find("competing current decision") end))
    vim.cmd.close()
end

local function test_remove(task, id)
    local attachment = fn.fnamemodify(task, ":h") .. "/evidence.txt"
    fn.writefile({ "Evidence" }, attachment)
    local blocked = qf("remove " .. id .. " --dry-run", 2)
    assert(blocked[1].lnum == 2 and blocked[1].text:find("Reference"))
    assert(api.nvim_buf_get_name(blocked[2].bufnr) == attachment)
    assert(fn.filereadable(task) == 1 and fn.filereadable(attachment) == 1)

    run('new "Temporary draft" --slug disposable')
    local buf, filename = api.nvim_get_current_buf(), api.nvim_buf_get_name(0)
    local draft = fn.expand("%:p:h:t")
    assert(completes("remove ", draft) and completes("remove disposable --", "--dry-run"))
    run("remove disposable --dry-run", "Would remove " .. draft)
    run("remove disposable --revision wrong", "Revision changed")
    api.nvim_buf_set_lines(buf, -1, -1, false, { "Unsaved" })
    run("remove disposable", "Save")
    vim.cmd("edit!")
    local confirm = fn.confirm
    fn.confirm = function(prompt, _, default)
        assert(prompt:find(draft, 1, true) and prompt:find("Temporary draft"))
        assert(default == 1)
        return default
    end
    run("remove disposable")
    assert(fn.filereadable(filename) == 1 and api.nvim_buf_is_valid(buf))
    fn.confirm = function()
        fn.writefile({ "", "External edit" }, filename, "a")
        return 2
    end
    run("remove disposable", "Revision changed")
    run("remove disposable", "changed on disk")
    vim.cmd("edit!")
    fn.confirm = function() return 2 end
    run("remove disposable", "Removed " .. draft)
    assert(fn.filereadable(filename) == 0 and not api.nvim_buf_is_valid(buf))
    qf('search "Temporary draft" --local', 0)

    run('new "Another draft" --slug another')
    local file = api.nvim_buf_get_name(0)
    vim.cmd.bwipeout()
    vim.cmd.split(fn.fnameescape(file .. ".bak"))
    api.nvim_set_current_line("Keep this buffer")
    run("remove another", "Removed")
    fn.confirm = confirm
    assert(fn.filereadable(file) == 0 and api.nvim_get_current_line() == "Keep this buffer")
    vim.cmd("bwipeout!")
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
    fn.writefile({ "-- TODO: first", "-- TODO: second" }, source)
    vim.cmd.edit(fn.fnameescape(source))
    test_completion()
    vim.cmd.cd(fn.fnameescape(outside))
    local src = api.nvim_get_current_buf()
    api.nvim_win_set_cursor(0, { 2, 0 })
    api.nvim_set_current_line("-- TODO: unsaved")
    local apply = "todo --file % --line 2 --apply"
    run(apply, "Save")
    assert(fn.readfile(source)[2] == "-- TODO: second")
    vim.cmd("edit!")
    api.nvim_win_set_cursor(0, { 2, 0 })
    local preview = qf("todo", 2)
    assert(preview[1].lnum == 1 and preview[2].lnum == 2)
    assert(fn.readfile(source)[2] == "-- TODO: second")
    qf("todo --file % --line 2", 1)
    run(apply .. " --revision invalid", "Revision changed")
    run(apply)
    local task = api.nvim_buf_get_name(0)
    local id = assert(task:match("/%.lorebin/records/([^/]+)/RECORD.md$"), task)
    assert(#id == 12)
    local short = id:sub(1, 4)
    local lines = { "-- TODO: first", "-- TASK(" .. id .. "): second" }
    assert(vim.deep_equal(fn.readfile(source), lines))
    assert(vim.deep_equal(api.nvim_buf_get_lines(src, 0, -1, false), lines))
    assert(not vim.bo[src].modified)
    assert(vim.tbl_contains(fn.readfile(task), "- FILES: src/test file.lua"))
    local created = fn.getline(fn.search("^- CREATED: ", "n"))
    assert(created ~= "")
    local refs = qf("ref " .. id, 1)
    assert(refs[1].bufnr == src and refs[1].lnum == 2)
    report("show " .. id, id)
    api.nvim_set_current_win(fn.bufwinid(src))
    assert(api.nvim_get_current_buf() == src)
    assert(fn.line(".") == 2)
    api.nvim_win_set_cursor(0, { 2, 0 })
    assert(qf("search --file %", 1)[1].text:find("file src/test file.lua", 1, true))
    qf('search --file "src/test file.lua"', 1)
    run("edit " .. short)
    assert(api.nvim_buf_get_name(0) == task and #api.nvim_tabpage_list_wins(0) == 2)
    api.nvim_buf_set_lines(0, -1, -1, false, { "", "## Progress", "", "needle" })
    run("edit " .. id .. " --status closed", "Save")
    vim.cmd.write()
    qf("list --ready", 1)
    run("edit " .. id .. " --status closed")
    assert(vim.tbl_contains(api.nvim_buf_get_lines(0, 0, -1, false), "- STATUS: CLOSED"))
    assert(vim.tbl_contains(fn.readfile(task), created))
    qf("list --status closed", 1)
    run('new --type note -- "--help | $HOME"')
    assert(api.nvim_get_current_line() == "# --help | $HOME")
    run('new "Second choice" --type decision')
    qf("list --type decision", 1)
    qf("list -a", 3)
    run("edit " .. short)
    assert(api.nvim_buf_get_name(0) == task)
    assert(completes("edit " .. short, id))
    assert(completes("search --", "--connected") and completes("list --", "--ready"))
    qf("doctor", 0)
    run('new "Check links" --slug links')
    api.nvim_buf_set_lines(0, -1, -1, false, { "- DEPENDS-ON: 000000000000" })
    vim.cmd.write()
    qf("doctor", 1)
    api.nvim_buf_set_lines(0, -1, -1, false, {
        "- VERIFIED: 2000-01-01", "- FILES: src/test file.lua", "", "## Next step", "", "Still here",
    })
    vim.cmd.write()
    report("show links", "Still here")
    run("edit links --status closed")
    local problems = qf("doctor", 2)
    assert((problems[1].text .. problems[2].text):find("nonempty Next step"))
    api.nvim_set_current_win(fn.bufwinid(src))
    fn.writefile({ "-- TODO: changed on disk", lines[2] }, source)
    api.nvim_win_set_cursor(0, { 1, 0 })
    run("todo --file % --line 1 --apply", "changed on disk")
    assert(fn.readfile(source)[1] == "-- TODO: changed on disk")
    vim.cmd("only")
    vim.cmd("edit!")
    test_index(task)
    test_remove(task, id)
    test_checks()
    test_suggestions()
    test_replacements()
    test_connected(id, outside)
    vim.cmd.edit(fn.fnameescape(source))
    test_why(id)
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
