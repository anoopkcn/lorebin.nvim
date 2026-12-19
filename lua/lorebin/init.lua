local arguments = require("lorebin.arguments")
local cli = require("lorebin.cli")
local project = require("lorebin.project")
local results = require("lorebin.results")
local M = {}
local open_cmd = "split"

function M.setup(opts)
    opts = opts or {}
    cli.executable = opts.lorebin_cmd or "lorebin"
    open_cmd = opts.open_cmd or "split"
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
    vim.cmd(open_cmd .. " " .. vim.fn.fnameescape(filename))
end

local function local_record(root, id)
    local owner = id:match("^([^/]+)/")
    if owner then
        local here = cli.run(root, { "project", "show" })
        if owner ~= here.id and owner ~= here.slug then error("Supply a local record ID.", 0) end
    end
    local result = cli.run(root, { "show", "--full", "--", id })
    if type(result.record) ~= "table" then error("No record for " .. id, 0) end
    return result.record
end

local function edit(request)
    local root, args, options = request.root, request.args, request.options
    if #request.values ~= 1 then error("Use :Lorebin " .. request.sub .. " ID [flags].", 0) end
    local record = local_record(root, request.values[1])
    if options["--revision"] and options["--revision"] ~= record.revision then
        error("Revision changed. Read the record again before updating it.", 0)
    end
    if not next(options) or (options["--revision"] and vim.tbl_count(options) == 1) then
        return open(root, record.path)
    end
    local buf = project.checked_buffer(root, record.path)
    if not options["--revision"] then
        table.insert(args, 3, "--revision")
        table.insert(args, 4, record.revision)
    end
    local updated, raw = cli.run(root, args, nil, { stdin = request.stdin })
    project.reload(buf)
    if request.json then return results.display(root, raw, true) end
    info((options["--draft"] and "Saved draft " or "Updated ") .. updated.id)
end

local function remove(request)
    local root, args = request.root, request.args
    local dry_run = request.options["--dry-run"]
    if not dry_run then table.insert(args, 3, "--dry-run") end
    local preview, raw = cli.run(root, args)
    if request.json and (dry_run or #preview.references > 0 or #preview.attachments > 0) then
        return results.display(root, raw, true)
    end
    if results.show_removal_blockers(root, preview) then return end
    local label = preview.id .. "  " .. preview.title
    if dry_run then return info("Would remove " .. label .. "\nRevision: " .. preview.revision) end

    local buf = project.checked_buffer(root, project.record_path(preview.id))
    if vim.fn.confirm("Permanently remove " .. label .. "?", "&Cancel\n&Remove", 1) ~= 2 then return end
    local result, output = cli.run(root, { "record", "remove", "--revision", preview.revision, "--", preview.id })
    if result.removed and buf ~= -1 then vim.api.nvim_buf_delete(buf, {}) end
    if request.json then return results.display(root, output, true) end
    if not result.removed then return results.show_removal_blockers(root, result) end
    info("Removed " .. label)
end

local rewrites = { ["proposal accept"] = true, ["work finish"] = true, ["work reopen"] = true, ["draft submit"] = true }

local function target(request)
    local id = request.values[1]
    if request.sub == "proposal accept" then id = request.options["--into"] end
    if not rewrites[request.sub] or not id then return end
    local ok, item = pcall(cli.run, request.root, { "show", "--", id })
    if not ok then return end
    if type(item.record) == "table" then return item.record.path end
    if type(item.target) == "string" then return project.record_path(item.target) end
end

local function save(request)
    local root = request.root
    local path = target(request)
    local buf = path and project.checked_buffer(root, path)
    local item, raw = cli.run(root, request.args, nil, { stdin = request.stdin })
    if buf then project.reload(buf) end
    if request.json then
        results.display(root, raw, true)
        return not item.duplicates
    end
    if item.duplicates then
        local lines = { "Possible duplicates. Nothing saved. Review with :Lorebin show ID." }
        for _, match in ipairs(item.duplicates) do
            table.insert(lines, match.id .. "  " .. match.title)
        end
        vim.notify("lorebin: " .. table.concat(lines, "\n"), vim.log.levels.WARN)
        return false
    end
    if request.sub == "init" then return info("Initialized " .. root .. "/.lorebin") end
    if item.empty == true then return info("No task is ready to claim.") end
    local attempt = item.attempt
    if type(attempt) == "table" then
        if type(item.record) == "table" then open(root, item.record.path) end
        project.relock(root, attempt.task)
        return info(("Claim %s on %s is %s"):format(attempt.id, attempt.task, attempt.status))
    end
    if type(item.path) == "string" then return open(root, item.path) end
    if type(item.record_id) == "string" then return open(root, project.record_path(item.record_id)) end
    if type(item.status) == "string" then return info("Proposal " .. item.id .. " is " .. item.status) end
    info((request.sub == "draft discard" and "Discarded " or "Saved ") .. item.id)
end

local drafted = { remember = 1, ["work add"] = 1, ["work report"] = 1, ["work finish"] = 1, ["proposal send"] = 2 }

local function draft(request)
    if request.options["--message"] then error("Choose one body input.", 0) end
    local sourced = request.sub ~= "proposal send" or request.options["--source"]
    if #request.values ~= drafted[request.sub] or not sourced then
        error("Invalid arguments. Run :Lorebin help " .. request.sub .. " for usage.", 0)
    end
    request.args[vim.fn.index(request.args, "--edit") + 1] = "--stdin"
    vim.cmd("new")
    local buf = vim.api.nvim_get_current_buf()
    vim.api.nvim_buf_set_name(buf, "lorebin://draft/" .. buf)
    vim.bo.buftype, vim.bo.bufhidden, vim.bo.swapfile = "acwrite", "hide", false
    vim.bo.filetype = "markdown"
    vim.b.lorebin_root = request.root
    vim.api.nvim_create_autocmd("BufWriteCmd", {
        buffer = buf,
        callback = function()
            request.stdin = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n") .. "\n"
            local ok, saved = pcall(save, request)
            if not ok then return vim.notify("lorebin: " .. saved, vim.log.levels.ERROR) end
            if saved ~= false then vim.api.nvim_buf_delete(buf, { force = true }) end
        end,
    })
end

local writes = { "init", "remember", "work add", "work claim", "work renew", "work report", "work release",
    "work finish", "work reopen", "proposal send", "proposal edit", "proposal review", "proposal request",
    "proposal reply", "proposal accept", "proposal dismiss", "proposal withdraw", "draft edit", "draft submit",
    "draft discard" }

local function execute(opts)
    local request = arguments.command(opts)
    local root, args, sub, options = request.root, request.args, request.sub, request.options
    if request.report then return results.report(request) end
    if sub == "record edit" or (sub == "record verify" and options["--now"]) then return edit(request) end
    if sub == "record remove" then return remove(request) end
    if vim.tbl_contains(writes, sub) and not options["--preview"] then
        if drafted[sub] and options["--edit"] then return draft(request) end
        return save(request)
    end
    if request.json then return results.report(request) end
    if sub == "record list" or sub == "work list" then
        return cli.run(root, args, function(records, _, response)
            results.records(root, table.concat(args, " "), records, options["--updated"], response.attempts)
        end)
    end
    if sub == "search" and not options["--similar"] then
        return results.search(root, args, table.concat(args, " "), request.values[1] or "", options["--brief"])
    end
    if sub == "ref" or sub == "doctor" then
        return cli.run(root, args, function(hits) results.locations(root, args, hits) end)
    end
    if sub == "sync" then
        return cli.run(root, args, function(text) info(vim.trim(text)) end, { plain = true })
    end
    return results.report(request)
end

function M.command(opts)
    local ok, err = pcall(execute, opts)
    if not ok then vim.notify("lorebin: " .. err, vim.log.levels.ERROR) end
end

M.complete = arguments.complete

return M
