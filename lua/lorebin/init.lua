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
        local here = cli.run(root, { "project" })
        if owner ~= here.id and owner ~= here.slug then error("Supply a local record ID.", 0) end
    end
    local result = cli.run(root, { "show", "--full", "--", id })
    if not result.record then error("No record for " .. id, 0) end
    return result.record
end

local function edit(request)
    local root, args, options = request.root, request.args, request.options
    if #request.values ~= 1 then error("Use :Lorebin edit ID [flags].", 0) end
    local record = local_record(root, request.values[1])
    if options["--revision"] and options["--revision"] ~= record.revision then
        error("Revision changed. Read the record again before updating it.", 0)
    end
    if not next(options) or (options["--revision"] and vim.tbl_count(options) == 1) then
        return open(root, record.path)
    end
    local buf = project.checked_buffer(root, record.path)
    if not options["--revision"] then
        table.insert(args, 2, "--revision")
        table.insert(args, 3, record.revision)
    end
    local updated, raw = cli.run(root, args, nil, { stdin = request.stdin })
    project.reload(buf)
    if request.json then return results.display(root, raw, true) end
    info("Updated " .. updated.id)
end

local function remove(request)
    local root, args = request.root, request.args
    local dry_run = request.options["--dry-run"]
    if not dry_run then table.insert(args, 2, "--dry-run") end
    local preview, raw = cli.run(root, args)
    if request.json and (dry_run or #preview.references > 0 or #preview.attachments > 0) then
        return results.display(root, raw, true)
    end
    if results.show_removal_blockers(root, preview) then return end
    local label = preview.id .. "  " .. preview.title
    if dry_run then return info("Would remove " .. label .. "\nRevision: " .. preview.revision) end

    local buf = project.checked_buffer(root, project.record_path(preview.id))
    if vim.fn.confirm("Permanently remove " .. label .. "?", "&Cancel\n&Remove", 1) ~= 2 then return end
    local result, output = cli.run(root, { "remove", "--revision", preview.revision, "--", preview.id })
    if result.removed and buf ~= -1 then vim.api.nvim_buf_delete(buf, {}) end
    if request.json then return results.display(root, output, true) end
    if not result.removed then return results.show_removal_blockers(root, result) end
    info("Removed " .. label)
end

local function apply_todos(request)
    local root, args = request.root, request.args
    local preview = vim.list_extend({}, args)
    table.remove(preview, vim.fn.index(preview, "--apply") + 1)
    local hits = cli.run(root, preview)
    local buffers = {}
    for _, hit in ipairs(hits) do
        if not buffers[hit.path] then buffers[hit.path] = project.checked_buffer(root, hit.path) end
    end
    if request.options["--file"] and not request.options["--revision"] and hits[1] then
        table.insert(args, 2, "--revision")
        table.insert(args, 3, hits[1].revision)
    end
    local applied, raw = cli.run(root, args)
    for _, buf in pairs(buffers) do project.reload(buf) end
    if request.json then return results.display(root, raw, true) end
    if #applied == 1 then return open(root, project.record_path(applied[1].id)) end
    results.locations(root, args, applied)
end

local function save(request)
    local root, options = request.root, request.options
    local buf
    if request.sub == "suggestion accept" and options["--into"] then
        buf = project.checked_buffer(root, local_record(root, options["--into"]).path)
    end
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
    if request.sub == "new" then return open(root, item.path) end
    if request.sub == "suggestion accept" then return open(root, project.record_path(item.record_id)) end
    info("Suggestion " .. item.id .. " is " .. item.status)
end

local function draft(request)
    if request.options["--message"] then error("Choose one body input.", 0) end
    if request.sub == "suggestion send" then
        if #request.values ~= 2 or not request.options["--source"] then
            error("Use :Lorebin suggestion send PROJECT TITLE --source ID --edit.", 0)
        end
    elseif #request.values ~= 1 then
        error("Supply one title for :Lorebin " .. request.sub .. ".", 0)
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

local function execute(opts)
    local request = arguments.command(opts)
    local root, args, sub = request.root, request.args, request.sub
    if request.report then return results.report(request) end
    if sub == "edit" then return edit(request) end
    if sub == "remove" then return remove(request) end
    if sub == "todo" and request.options["--apply"] then return apply_todos(request) end
    if sub == "suggestion list" or sub == "suggestion history"
        or (sub == "suggestion accept" and request.options["--preview"]) then
        return results.report(request)
    end
    if sub == "new" or sub == "suggestion new" or sub == "suggestion send" then
        if request.options["--edit"] then return draft(request) end
    end
    if sub == "init" or sub == "new" or vim.startswith(sub, "suggestion ") then return save(request) end
    if request.json then return results.report(request) end
    if sub == "list" or sub == "ls" then
        return cli.run(root, args, function(records)
            results.records(root, table.concat(args, " "), records, request.options["--updated"])
        end)
    end
    if sub == "search" then
        return results.search(root, args, table.concat(args, " "), request.values[1] or "", request.options["--brief"])
    end
    if sub == "ref" or sub == "doctor" or sub == "todo" then
        return cli.run(root, args, function(hits) results.locations(root, args, hits) end)
    end
    if sub == "sync" then
        return cli.run(root, args, function(counts)
            info(("%d added, %d updated, %d removed."):format(counts.added, counts.updated, counts.removed))
        end)
    end
    return results.report(request)
end

function M.command(opts)
    local ok, err = pcall(execute, opts)
    if not ok then vim.notify("lorebin: " .. err, vim.log.levels.ERROR) end
end

M.complete = arguments.complete

return M
