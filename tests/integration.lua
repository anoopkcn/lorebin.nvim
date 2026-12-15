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
require("lorebin").setup({ lorebin_cmd = cli, register = "a" })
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

local function report(command, expected)
    local buf = api.nvim_get_current_buf()
    run(command)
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

local function test_index(other_record)
    run("new Look up passages")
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
    qf("search --max-bytes 1 zircon", 0)
    assert(notified("3 passages omitted"))
    qf("search --max-bytes 30 zircon", 1)
    assert(fn.getqflist({ title = 0 }).title:find("2 passages omitted"))
    run("sync")
    assert(vim.wait(4000, function() return notified("1 updated") end), vim.inspect(messages))
    report("query SELECT title FROM records WHERE title = 'Look up passages'", "Look up passages")
    vim.cmd.close()
    run("new -- --local argon")
    assert(api.nvim_get_current_line() == "# --local argon")
    qf("search -- --local argon", 1)
    vim.cmd.close()
end

local function test_suggestions()
    run("new --inbox --file % --tag build Check cache", nil, "1,2")
    local proposal = assert(report("list --inbox", "Check cache"):match("^([%w%-]+)"))
    assert(#proposal == 14 and vim.startswith(proposal, "s-"))
    local prefix = proposal:sub(1, 6)
    assert(vim.tbl_contains(fn.getcompletion("Lorebin accept " .. prefix, "cmdline"), proposal))
    report("show " .. proposal .. " --full", "-- TODO: changed on disk")
    report("similar --file % Check cache", proposal)
    run("accept " .. prefix)
    local record = api.nvim_buf_get_lines(0, 0, -1, false)
    assert(vim.tbl_contains(record, "- SUGGESTION: " .. proposal))
    assert(vim.tbl_contains(record, "- TAGS: build"))
    assert(vim.tbl_contains(record, "-- TODO: changed on disk"))
    assert(fn.search("^- SUGGESTION: .*", "ce") > 0)
    assert(require("lorebin.project").at_cursor() == nil)
    report("show", proposal)
    assert(vim.tbl_contains(fn.getcompletion("Lorebin show " .. prefix, "cmdline"), proposal))
    vim.cmd.close()
    run("new --type note --inbox Different idea")
    local idea = assert(report("list --inbox --status pending", "Different idea"):match("^([%w%-]+)"))
    run("dismiss " .. idea .. " --message Already fixed")
    report("list --inbox --all", "Already fixed")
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
    assert(vim.tbl_contains(fn.getcompletion("Lorebin show p-", "cmdline"), target))
    assert(vim.tbl_contains(fn.getcompletion("Lorebin search --project " .. target:sub(1, 6), "cmdline"), target))
    assert(vim.tbl_contains(fn.getcompletion("Lorebin project scope ", "cmdline"), "local"))
    report("show " .. target, "other project")
    report("project connect " .. target, "enabled")
    report("project connections", target)
    run("yank other-project/star")
    assert(fn.getreg("a") == qualified)
    local match = qf("search quasar", 1)[1]
    assert(vim.uv.fs_realpath(api.nvim_buf_get_name(match.bufnr)) == vim.uv.fs_realpath(filename))
    assert(match.text:find(target, 1, true) and match.lnum == 1)
    qf("search --local quasar", 0)
    qf("search --project " .. target .. " quasar", 1)
    run("new --outbox " .. target .. " --source " .. id .. " Sample", "Select the lines")
    run("new --outbox " .. target .. " --source " .. id .. " Sample", nil, "1")
    local suggestion = assert(report("list --outbox", "Sample"):match("^([%w%-]+)"))
    run("withdraw " .. suggestion)
    report("list --outbox --status withdrawn", suggestion)
    assert(vim.tbl_contains(fn.getcompletion("Lorebin show s-", "cmdline"), suggestion))
    run("new --source " .. qualified .. " Follow the evidence")
    local link = assert(fn.search("^- SOURCE: ", "c"))
    api.nvim_win_set_cursor(0, { link, 15 })
    assert(qf("ref", 1)[1].lnum == link)
    api.nvim_win_set_cursor(0, { link, #api.nvim_get_current_line() - 1 })
    run("goto")
    assert(vim.uv.fs_realpath(api.nvim_buf_get_name(0)) == vim.uv.fs_realpath(filename))
    vim.cmd.close()
    vim.cmd.close()
    vim.cmd.new()
    qf("search --global quasar", 1)
    vim.cmd.close()
    assert(fn.rename(other, tmp .. "/moved") == 0)
    qf("search zircon", 3)
    assert(notified("Skipping unavailable project " .. target))
end

local function test_replacements()
    run("new --type note --tag guide --slug original Obsolete cobalt check")
    local original = api.nvim_get_current_buf()
    run("new --type note --tag guide --supersedes original Current check")
    local current = api.nvim_get_current_buf()
    local id = fn.expand("%:p:h:t")
    assert(qf("list --tag guide", 1)[1].bufnr == current)
    qf("list --tag guide --all", 2)
    assert(qf("search --local cobalt", 1)[1].bufnr == current)
    report("show original", id)
    run("find original")
    assert(api.nvim_get_current_buf() == original)
    vim.cmd.close()
    vim.cmd.close()
end

local function test_remove(task, id)
    local attachment = fn.fnamemodify(task, ":h") .. "/evidence.txt"
    fn.writefile({ "Evidence" }, attachment)
    local blocked = qf("remove " .. id .. " --dry-run", 2)
    assert(blocked[1].lnum == 2 and blocked[1].text:find("Reference"))
    assert(api.nvim_buf_get_name(blocked[2].bufnr) == attachment)
    assert(fn.filereadable(task) == 1 and fn.filereadable(attachment) == 1)

    run("new --slug disposable Temporary draft")
    local buf, filename = api.nvim_get_current_buf(), api.nvim_buf_get_name(0)
    local draft = fn.expand("%:p:h:t")
    assert(vim.tbl_contains(fn.getcompletion("Lorebin remove ", "cmdline"), draft))
    assert(vim.tbl_contains(fn.getcompletion("Lorebin remove disposable --", "cmdline"), "--dry-run"))
    run("remove --dry-run", "Would remove " .. draft)
    run("remove other-project/disposable", "local ID")
    run("remove --force", "local ID")
    api.nvim_buf_set_lines(buf, -1, -1, false, { "Unsaved" })
    run("remove disposable", "Save")
    vim.cmd("edit!")
    local confirm = fn.confirm
    fn.confirm = function(prompt, _, default)
        assert(prompt:find(draft, 1, true) and prompt:find("Temporary draft"))
        assert(default == 1)
        return default
    end
    run("remove")
    assert(fn.filereadable(filename) == 1 and api.nvim_buf_is_valid(buf))
    fn.confirm = function()
        fn.writefile({ "", "External edit" }, filename, "a")
        return 2
    end
    run("remove disposable", "Revision changed")
    run("remove", "changed on disk")
    vim.cmd("edit!")
    fn.confirm = function() return 2 end
    run("remove disposable", "Removed " .. draft)
    assert(fn.filereadable(filename) == 0 and not api.nvim_buf_is_valid(buf))
    qf("search --local Temporary draft", 0)

    run("new --slug another Another draft")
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
    vim.cmd.cd(fn.fnameescape(root))
    run("init")
    local source = root .. "/src/test file.lua"
    fn.writefile({ "-- TODO: first", "-- TODO: second" }, source)
    vim.cmd.edit(fn.fnameescape(source))
    vim.cmd.cd(fn.fnameescape(outside))
    local src = api.nvim_get_current_buf()
    api.nvim_win_set_cursor(0, { 2, 0 })
    api.nvim_set_current_line("-- TODO: unsaved")
    run("todo", "Save")
    assert(fn.readfile(source)[2] == "-- TODO: second")
    vim.cmd("edit!")
    api.nvim_win_set_cursor(0, { 2, 0 })
    run("todo")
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
    run("yank")
    assert(fn.getreg("a") == id)
    local refs = qf("ref", 1)
    assert(refs[1].bufnr == src and refs[1].lnum == 2)
    report("show", id)
    api.nvim_set_current_win(fn.bufwinid(src))
    assert(api.nvim_get_current_buf() == src)
    assert(fn.line(".") == 2)
    api.nvim_win_set_cursor(0, { 2, 0 })
    assert(qf("search", 1)[1].text:find("file src/test file.lua", 1, true))
    qf('search --file "src/test file.lua"', 1)
    qf("search --file %", 1)
    run("goto")
    assert(api.nvim_buf_get_name(0) == task and #api.nvim_tabpage_list_wins(0) == 2)
    api.nvim_buf_set_lines(0, -1, -1, false, { "", "## Progress", "", "needle" })
    run("close", "Save")
    vim.cmd.write()
    qf("list --ready", 1)
    run("close")
    assert(vim.tbl_contains(api.nvim_buf_get_lines(0, 0, -1, false), "- STATUS: CLOSED"))
    assert(vim.tbl_contains(fn.readfile(task), created))
    qf("list --status closed", 1)
    run("new --type note --help | $HOME")
    assert(api.nvim_get_current_line() == "# --help | $HOME")
    run("new --type decision Second choice")
    qf("list --type decision", 1)
    qf("list -a", 3)
    qf("find second", 2)
    run("find " .. short)
    assert(api.nvim_buf_get_name(0) == task)
    run("find Second choice")
    assert(api.nvim_get_current_line() == "# Second choice")
    run("goto " .. short)
    assert(api.nvim_buf_get_name(0) == task)
    assert(vim.tbl_contains(fn.getcompletion("Lorebin goto " .. short, "cmdline"), id))
    assert(vim.tbl_contains(fn.getcompletion("Lorebin search --", "cmdline"), "--connected"))
    assert(vim.tbl_contains(fn.getcompletion("Lorebin list --", "cmdline"), "--ready"))
    qf("doctor", 0)
    run("new Check links")
    api.nvim_buf_set_lines(0, -1, -1, false, { "- DEPENDS-ON: 000000000000" })
    vim.cmd.write()
    qf("doctor", 1)
    api.nvim_buf_set_lines(0, -1, -1, false, {
        "- VERIFIED: 2000-01-01", "- FILES: src/test file.lua", "", "## Next step", "", "Still here",
    })
    vim.cmd.write()
    report("show", "Still here")
    run("close")
    local problems = qf("doctor", 2)
    assert((problems[1].text .. problems[2].text):find("nonempty Next step"))
    run("todo --apply", "takes no arguments")
    api.nvim_set_current_win(fn.bufwinid(src))
    fn.writefile({ "-- TODO: changed on disk", lines[2] }, source)
    api.nvim_win_set_cursor(0, { 1, 0 })
    run("todo", "changed on disk")
    assert(fn.readfile(source)[1] == "-- TODO: changed on disk")
    api.nvim_win_set_cursor(0, { 2, 12 })
    run("yank", id)
    local old_input = vim.ui.input
    vim.ui.input = function(_, callback) callback("Prompted task") end
    run("new")
    vim.ui.input = old_input
    assert(api.nvim_get_current_line() == "# Prompted task")
    api.nvim_set_current_win(fn.bufwinid(src))
    vim.cmd("only")
    vim.cmd("edit!")
    test_index(task)
    test_remove(task, id)
    test_suggestions()
    test_replacements()
    test_connected(id, outside)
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
