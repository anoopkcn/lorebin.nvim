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

local function new(root, path, rest, opts)
    local args, options, title = arguments.parse("new", rest, path)
    local kind = options["--type"] or "task"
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
        local record = cli.run(root, vim.list_extend(args, { "--", value }), nil, { stdin = body })
        if record.path then return open(root, record.path) end
        info("Suggestion " .. record.id .. " is " .. record.status)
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
        if not query then return list(root, { "list" }) end
    end
    local checkout, id = project.resolve(root, query)
    if id ~= query then return open(checkout, cli.run(checkout, { "show", "--", id }).record.path) end
    local all = cli.run(root, { "list", "-a", "-r" })
    local matches = vim.tbl_filter(function(record)
        return record.slug == query or vim.startswith(record.id, query)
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
    if query ~= "" then
        vim.list_extend(args, { "--", query })
    elseif not options["--file"] then
        if not path then error("Supply a query or open a project file.", 0) end
        vim.list_extend(args, { "--file", path })
    end
    results.search(root, args, "search " .. (rest ~= "" and rest or path), query)
end

local function record_buffer(filename)
    local buf = vim.fn.bufnr(filename)
    if buf == -1 then return -1 end
    local name = vim.api.nvim_buf_get_name(buf)
    if name == filename then return buf end
    local path = vim.uv.fs_realpath(filename)
    if path and vim.uv.fs_realpath(name) == path then return buf end
    return -1
end

local function close(root, record, text)
    local buf = record_buffer(vim.fs.joinpath(root, record.path))
    local lines = vim.split(text:gsub("\r\n", "\n"):gsub("\n$", ""), "\n", { plain = true })
    project.check_buffer(buf, lines)
    cli.run(root, { "edit", record.id, "--status", "closed", "--revision", record.revision })
    project.reload(buf)
    info("Closed " .. record.id)
end

local function remove(root, path, args)
    local id, dry_run
    for i = 2, #args do
        local arg = args[i]
        if arg == "--dry-run" and not dry_run then
            dry_run = true
        elseif not id and arg:match("^[a-z0-9][a-z0-9%-]*$") then
            id = arg
        else
            error("Use :Lorebin remove [local ID] [--dry-run]", 0)
        end
    end
    id = id or project.owner(path)
    if not id then error("Supply a local record ID or open a record first.", 0) end
    local preview = cli.run(root, { "remove", "--dry-run", "--", id })
    if results.show_removal_blockers(root, preview) then return end
    local label = preview.id .. "  " .. preview.title
    if dry_run then return info("Would remove " .. label .. "\nRevision: " .. preview.revision) end

    local filename = vim.fs.joinpath(root, ".lorebin", "records", preview.id, "RECORD.md")
    local buf = record_buffer(filename)
    if buf ~= -1 then project.check_buffer(buf, vim.fn.readfile(filename)) end
    if vim.fn.confirm("Permanently remove " .. label .. "?", "&Cancel\n&Remove", 1) ~= 2 then return end
    local result = cli.run(root, { "remove", "--revision", preview.revision, "--", preview.id })
    if not result.removed then return results.show_removal_blockers(root, result) end
    if buf ~= -1 then vim.api.nvim_buf_delete(buf, {}) end
    info("Removed " .. label)
end

local function review(root, sub, rest)
    local id, message = rest:match("^(%S+)%s+%-%-message%s+(.+)$")
    local args = message and { sub, "--message", message, "--", id } or { sub, "--", rest }
    local result = cli.run(root, args)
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

    if sub == "project" and vim.tbl_contains({ "list", "discover", "forget", "prefer" }, opts.fargs[2]) then
        return results.report(nil, opts.fargs)
    end
    local root, path = project.locate(sub == "search" or sub == "show")
    if sub == "project" or (sub == "show" and rest ~= "") then return results.report(root, opts.fargs) end
    if sub == "list" then
        local args, options, extra = arguments.parse(sub, rest, path)
        if extra ~= "" then error("Unexpected list argument " .. extra, 0) end
        if options["--inbox"] or options["--outbox"] then return results.report(root, args) end
        return list(root, args)
    end
    if sub == "similar" then
        local args, _, title = arguments.parse(sub, rest, path)
        return results.report(root, vim.list_extend(args, { "--", title }))
    end
    if sub == "accept" or sub == "dismiss" or sub == "withdraw" then return review(root, sub, rest) end
    if sub == "new" then return new(root, path, rest, opts) end
    if sub == "remove" then return remove(root, path, opts.fargs) end
    if sub == "todo" then return todo(root, path) end
    if sub == "find" then return find(root, rest) end
    if sub == "search" then return search(root, path, rest) end
    if sub == "doctor" then return results.locations(root, { "doctor" }) end
    if sub == "sync" then
        return cli.run(root, opts.fargs, function(counts)
            info(("%d added, %d updated, %d removed."):format(counts.added, counts.updated, counts.removed))
        end)
    end
    if sub == "query" then
        if rest == "" then error("Supply one read-only SQL statement.", 0) end
        return results.report(root, { "query", "--", rest })
    end

    local id = rest ~= "" and rest or nil
    if not id and (sub == "close" or sub == "yank") then id = project.owner(path) end
    if not id and sub ~= "close" then id = project.at_cursor(sub == "show") or project.owner(path) end
    if not id then error("Supply a record ID or open a record first.", 0) end
    if sub == "show" then return results.report(root, { "show", "--", id }) end
    if sub == "ref" then return results.locations(root, { "ref", "--", id }) end
    if sub == "close" and id:find("/") then error("Close tasks in their own checkout.", 0) end
    local checkout, record_id, project_id = project.resolve(root, id)
    local result = cli.run(checkout, { "show", "--full", "--", record_id })
    if not result.record then error("No record for " .. id, 0) end
    if sub == "close" then return close(checkout, result.record, result.text) end
    if sub == "yank" then
        local full = project_id and project_id .. "/" .. result.record.id or result.record.id
        vim.fn.setreg(config.register, full)
        return info("Copied " .. full .. " to register " .. config.register)
    end
    open(checkout, result.record.path)
end

--- Dispatch a :Lorebin invocation, reporting command failures without a traceback.
function M.command(opts)
    local ok, err = pcall(execute, opts)
    if not ok then vim.notify("lorebin: " .. err, vim.log.levels.ERROR) end
end

M.complete = arguments.complete

return M
