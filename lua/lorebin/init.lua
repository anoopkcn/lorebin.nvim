local arguments = require("lorebin.arguments")
local cli = require("lorebin.cli")
local project = require("lorebin.project")
local results = require("lorebin.results")
local M = {}
local defaults = { lorebin_cmd = "lorebin", open_cmd = "split", register = "+" }
local config = defaults

--- Override the executable, record window command and yank register.
function M.setup(opts)
    config = vim.tbl_extend("force", defaults, opts or {})
    cli.executable = config.lorebin_cmd
end

local function info(message)
    vim.notify("lorebin: " .. message, vim.log.levels.INFO)
end

local function open(root, path)
    local filename = vim.fs.joinpath(root, path)
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        if vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win)) == filename then
            vim.api.nvim_set_current_win(win)
            return
        end
    end
    vim.cmd(config.open_cmd .. " " .. vim.fn.fnameescape(filename))
end

local function list(root, args)
    cli.run(root, args, function(result)
        results.records(root, table.concat(args, " "), result)
    end)
end

local function similar(label, matches)
    if type(matches) ~= "table" then return end
    for _, match in ipairs(matches) do
        info(("Similar %s %s  %s [%s]"):format(label, match.id, match.title, table.concat(match.reasons, ", ")))
    end
end

local function new(root, path, rest, opts)
    local args, options, title = arguments.parse("new", rest, path)
    local kind = options["--type"] or "task"
    if not vim.tbl_contains({ "task", "note", "decision" }, kind) then
        error("Use --type task, --type note or --type decision.", 0)
    end
    local body
    if (opts.range or 0) > 0 then
        body = table.concat(vim.api.nvim_buf_get_lines(0, opts.line1 - 1, opts.line2, false), "\n") .. "\n"
        table.insert(args, "--stdin")
    elseif options["--outbox"] then
        error("Select the lines to send as the body before using --outbox.", 0)
    end
    local function create(value)
        value = vim.trim(value or "")
        if value == "" then return end
        local record = cli.run(root, vim.list_extend(args, { "--", value }), nil, body)
        if options["--inbox"] or options["--outbox"] then
            return info("Suggestion " .. record.id .. " is " .. record.status)
        end
        open(root, record.path)
        similar("task", record.similar)
        similar("inbox suggestion", record.similar_inbox)
    end
    if title ~= "" then return create(title) end
    vim.ui.input({ prompt = "New " .. kind .. " title: " }, function(value)
        local ok, err = pcall(create, value)
        if not ok then vim.notify("lorebin: " .. err, vim.log.levels.ERROR) end
    end)
end

local function todo(root, path)
    if not path then error("Open a saved source file to convert a TODO.", 0) end
    local buf = vim.api.nvim_get_current_buf()
    local line = vim.api.nvim_win_get_cursor(0)[1]
    -- A file named --apply must never turn the preview into a write.
    local args = { "todo", "--file", "./" .. path, "--line", tostring(line) }
    local preview = cli.run(root, args)[1]
    if not preview then error("No recognized TODO on this saved line.", 0) end
    project.check_buffer(buf, vim.fn.readfile(vim.api.nvim_buf_get_name(buf)))
    vim.list_extend(args, { "--apply", "--revision", preview.revision })
    local hit = cli.run(root, args)[1]
    project.reload(buf)
    open(root, ".lorebin/records/" .. hit.id .. "/RECORD.md")
end

local function find(root, query)
    if query == "" then
        query = project.at_cursor()
        if not query then return list(root, { "ls" }) end
    end
    local checkout, id = project.resolve(root, query)
    if id ~= query then return open(checkout, cli.run(checkout, { "show", "--", id }).record.path) end
    local all = cli.run(root, { "ls", "-a", "-r" })
    local matches = vim.tbl_filter(function(record)
        return record.id == query or vim.startswith(record.id:sub(10), query)
    end, all)
    if #matches == 0 then
        local case = query:gsub("\\.", ""):match("%u") and "\\C" or "\\c"
        local ok, regex = pcall(vim.regex, case .. query)
        if not ok then error("Invalid title pattern " .. query, 0) end
        matches = vim.tbl_filter(function(record) return regex:match_str(record.title) ~= nil end, all)
    end
    if #matches == 1 then return open(root, matches[1].path) end
    results.records(root, "find " .. query, matches)
end

local function search(root, path, rest)
    local args, options, query = arguments.parse("search", rest, path)
    if not root and not (options["--global"] or options["--project"]) then
        error("Open a Lorebin project or use --global or --project.", 0)
    end
    if query ~= "" then
        vim.list_extend(args, { "--", query })
    elseif not options["--file"] then
        if not path then error("Supply a query or open a project file.", 0) end
        vim.list_extend(args, { "--file", path })
    end
    results.search(root, args, "search " .. (rest ~= "" and rest or path), query)
end

local function close(root, record, text)
    local filename = vim.fs.joinpath(root, record.path)
    local buf = vim.fn.bufnr(filename)
    if buf == -1 then buf = nil end
    local lines = vim.split(text:gsub("\r\n", "\n"):gsub("\n$", ""), "\n", { plain = true })
    project.check_buffer(buf, lines)
    cli.run(root, { "close", record.id, "--revision", record.revision })
    project.reload(buf)
    info("Closed " .. record.id)
end

local function resume(root, id)
    local result = cli.run(root, { "resume", "--", id })
    local lines = { "# " .. result.record.title, "", result.record.id }
    local function section(label, value)
        if type(value) ~= "string" or value == "" then return end
        vim.list_extend(lines, { "", "## " .. label, "" })
        vim.list_extend(lines, vim.split(value, "\n", { plain = true }))
    end
    section("Objective", result.objective)
    section("Progress", result.progress)
    section("Verification", result.verification)
    section("Verified", result.verified)
    local changes = {}
    for _, file in ipairs(result.changed_files or {}) do
        local detail = file.approximate and ("modified %s, approximate"):format(file.latest)
            or ("%d %s, latest %s"):format(file.commits, file.commits == 1 and "commit" or "commits", file.latest)
        table.insert(changes, ("- %s (%s)"):format(file.path, detail))
    end
    section("Changes since verification", table.concat(changes, "\n"))
    section("Unresolved dependencies", table.concat(result.unresolved, "\n"))
    section("Next step", result.next_step)
    results.report(root, lines, result.record.path, "markdown")
end

local function report(root, args)
    local function display(text)
        if text == "" then return info("No results for " .. table.concat(args, " ")) end
        local lines = vim.split(text:gsub("\n$", ""), "\n", { plain = true })
        results.report(root, lines)
    end
    if args[1] == "query" then return cli.report(root, args, display) end
    display(cli.report(root, args))
end

local function review(root, sub, rest)
    local args = { sub }
    local id = rest
    if sub == "dismiss" then
        local suggestion, reason = rest:match("^(%S+)%s+%-%-reason%s+(.+)$")
        if reason then
            id = suggestion
            vim.list_extend(args, { "--reason", reason })
        end
    end
    if id == "" then error("Supply a suggestion ID.", 0) end
    local result = cli.run(root, vim.list_extend(args, { "--", id }))
    if sub == "accept" then
        return open(root, ".lorebin/records/" .. result.record_id .. "/RECORD.md")
    end
    info("Suggestion " .. result.id .. " is " .. result.status)
end

local function execute(opts)
    local sub, rest = arguments.command(opts)
    if sub == "init" then
        local cwd = vim.fn.getcwd()
        cli.run(cwd, { "init" })
        return info("Initialized " .. cwd .. "/.lorebin")
    end

    if sub == "project" then
        local registry = vim.tbl_contains({ "list", "discover", "forget", "prefer" }, opts.fargs[2])
        if registry or rest == "" then return report(nil, opts.fargs) end
        return report(project.locate(opts.fargs[2] == "info" and opts.fargs[3] ~= nil), opts.fargs)
    end
    local root, path = project.locate(sub == "search")
    if sub == "inbox" or sub == "outbox" then return report(root, opts.fargs) end
    if sub == "accept" or sub == "dismiss" or sub == "withdraw" then return review(root, sub, rest) end
    if sub == "new" then return new(root, path, rest, opts) end
    if sub == "todo" then return todo(root, path) end
    if sub == "ls" or sub == "ready" then return list(root, opts.fargs) end
    if sub == "find" then return find(root, rest) end
    if sub == "search" then return search(root, path, rest) end
    if sub == "doctor" then return results.locations(root, { "doctor" }) end
    if sub == "sync" then
        return cli.run(root, { "sync" }, function(counts)
            info(("%d added, %d updated, %d removed."):format(counts.added, counts.updated, counts.removed))
        end)
    end
    if sub == "query" then
        if rest == "" then error("Supply one read-only SQL statement.", 0) end
        return report(root, { "query", "--", rest })
    end

    local id = rest ~= "" and rest or nil
    if not id and (sub == "close" or sub == "yank") then id = project.owner(path) end
    if not id and sub ~= "close" then id = project.at_cursor() or project.owner(path) end
    if not id then error("Supply a record ID or open a record first.", 0) end
    if sub == "ref" then return results.locations(root, { "ref", "--", id }) end
    local original = id
    if sub ~= "close" then root, id = project.resolve(root, id) end
    if sub == "resume" then return resume(root, id) end
    local result = cli.run(root, { "show", "--", id })
    if sub == "close" then return close(root, result.record, result.text) end
    if sub == "yank" then
        local full = original ~= id and original or result.record.id
        vim.fn.setreg(config.register, full)
        return info("Copied " .. full .. " to register " .. config.register)
    end
    open(root, result.record.path)
end

--- Dispatch a :Lorebin invocation, reporting command failures without a traceback.
function M.command(opts)
    local ok, err = pcall(execute, opts)
    if not ok then vim.notify("lorebin: " .. err, vim.log.levels.ERROR) end
end

M.complete = arguments.complete

return M
