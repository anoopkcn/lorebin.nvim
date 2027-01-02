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

local function local_item(request, id)
    local owner = id:match("^([^/]+)/")
    if owner then
        local here = cli.lookup(request, { "project" })
        if owner ~= here.id and owner ~= here.slug then error("Supply a local record ID.", 0) end
    end
    return cli.lookup(request, { "show", "--full", "--", id })
end

local function local_record(request, id)
    local item = local_item(request, id)
    if type(item.record) ~= "table" then error("No record for " .. id, 0) end
    return item.record
end

local function check_revision(request, record)
    local revision = request.options["--revision"]
    if revision and revision ~= record.revision then
        error("Revision changed. Read the record again before updating it.", 0)
    end
end

local function revise(request, record, describe)
    local root, args, options = request.root, request.args, request.options
    check_revision(request, record)
    local buf = options["--dry-run"] and -1 or project.checked_buffer(root, record.path)
    if not options["--revision"] then
        table.insert(args, 2, "--revision")
        table.insert(args, 3, record.revision)
    end
    local updated, raw, response = cli.run(root, args, nil, { stdin = request.stdin })
    if buf ~= -1 then project.reload(buf) end
    if request.json then return results.display(root, raw, true) end
    info(describe(updated, response))
end

local function opens_file(options)
    for flag in pairs(options) do
        if flag ~= "--revision" and flag ~= "--publish" then return false end
    end
    return true
end

local function edit(request)
    local root, options = request.root, request.options
    if #request.values ~= 1 then error("Use :Lorebin edit ID [flags].", 0) end
    local item = local_item(request, request.values[1])
    if type(item.record) ~= "table" then
        if opens_file(options) then error("Supply --title, --message or --stdin to edit " .. item.id .. ".", 0) end
        local updated, raw = cli.run(root, request.args, nil, { stdin = request.stdin })
        if request.json then return results.display(root, raw, true) end
        return info("Updated " .. updated.id)
    end
    if opens_file(options) then
        check_revision(request, item.record)
        return open(root, item.record.path)
    end
    revise(request, item.record, function(updated, response)
        if project.is_draft(updated.id) then return "Saved draft " .. updated.id end
        if response.links and #response.links > 0 then return results.link_changes(updated.id, response) end
        if response.changed == false then return "Unchanged " .. updated.id end
        return (response.dry_run and "Would update " or "Updated ") .. updated.id
    end)
end

local timeline_actions = { ["--verify"] = "Verified", ["--plan"] = "Planned", ["--start"] = "Started",
    ["--complete"] = "Completed", ["--cancel"] = "Cancelled", ["--assess"] = "Assessed",
    ["--withdraw"] = "Withdrew", ["--hold"] = "Held", ["--release"] = "Released" }

local function timeline_action(options)
    for flag, label in pairs(timeline_actions) do
        if options[flag] then return label end
    end
end

local function timeline(request)
    if #request.values ~= 1 then error("Use :Lorebin timeline ID [flags].", 0) end
    revise(request, local_record(request, request.values[1]), function(result)
        return timeline_action(request.options) .. " " .. result.id
    end)
end

local function remove(request)
    local root, args = request.root, request.args
    if request.values[1] and project.is_draft(request.values[1]) then
        local draft, raw = cli.run(root, args)
        if request.json then return results.display(root, raw, true) end
        return info("Discarded " .. draft.id)
    end
    local dry_run = request.options["--dry-run"]
    if not dry_run then table.insert(args, 2, "--dry-run") end
    local preview, raw = cli.run(root, args)
    if request.json and dry_run then return results.display(root, raw, true) end
    if results.show_removal_blockers(root, preview, request.json and raw) then return end
    local label = preview.id .. "  " .. preview.title
    local attachments = ""
    if #preview.attachments > 0 then
        attachments = "\nAttachments to delete:\n  " .. table.concat(preview.attachments, "\n  ")
    end
    if dry_run then return info("Would remove " .. label .. "\nRevision: " .. preview.revision .. attachments) end

    local buf = project.checked_buffer(root, project.record_path(preview.id))
    if vim.fn.confirm("Permanently remove " .. label .. "?" .. attachments, "&Cancel\n&Remove", 1) ~= 2 then return end
    local result, output = cli.run(root, { "remove", "--revision", preview.revision, "--", preview.id })
    if result.removed and buf ~= -1 then vim.api.nvim_buf_delete(buf, {}) end
    if request.json then return results.display(root, output, true) end
    if not result.removed then
        if results.show_removal_blockers(root, result) then return end
        error("Lorebin did not remove " .. result.id .. ". Check the CLI version.", 0)
    end
    info("Removed " .. label)
end

local function target(request)
    local sub, options = request.sub, request.options
    local id = options["--into"] or request.values[1]
    local rewrites = sub == "accept" or sub == "finish" or sub == "reopen" or request.publish
        or (sub == "review" and options["--request"]) or (sub == "claim" and options["--release"])
    if not rewrites or not id then return end
    local ok, item = pcall(cli.lookup, request, { "show", "--", id })
    if not ok then return end
    if type(item.record) == "table" then return item.record.path end
    if type(item.target) == "string" then return project.record_path(item.target) end
    if sub == "accept" and type(item.edit_target) == "string" then return project.record_path(item.edit_target) end
    if type(item.record_id) == "string" then return project.record_path(item.record_id) end
end

local phases = { finish = "submitted for review", review = "returned for changes" }

local function save(request)
    local root = request.root
    local path = target(request)
    local buf = path and project.checked_buffer(root, path)
    local item, raw = cli.run(root, request.args, nil, { stdin = request.stdin })
    if buf then project.reload(buf) end
    local claim = item.claim
    if type(claim) == "table" and not buf then project.relock(root, claim.task) end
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
    if request.options["--init"] then return info("Initialized " .. root .. "/.lorebin") end
    if item.empty == true then return info("No task is ready to claim.") end
    if type(claim) == "table" then
        if type(item.record) == "table" then open(root, item.record.path) end
        return info(("Claim %s on %s is %s"):format(claim.id, claim.task, claim.status))
    end
    if type(item.path) == "string" then
        open(root, item.path)
        local phase = item.status == "OPEN" and phases[request.sub]
        if phase then info(item.id .. " is " .. phase) end
        return
    end
    if type(item.record_id) == "string" then return open(root, project.record_path(item.record_id)) end
    if type(item.status) == "string" then return info("Suggestion " .. item.id .. " is " .. item.status) end
    info("Saved " .. item.id)
end

local composed = { "add", "finish" }

local function compose(request)
    if request.options["--message"] then error("Choose one body input.", 0) end
    if #request.values ~= 1 or (request.options["--to"] and not request.options["--source"]) then
        error("Invalid arguments. Run :Lorebin " .. request.sub .. " --help for usage.", 0)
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

local function writes(request)
    local sub, options = request.sub, request.options
    if sub == "accept" then return not options["--preview"] and not options["--automatic"] end
    if sub == "review" then return options["--message"] or options["--stdin"] end
    if sub == "project" then return options["--init"] end
    return vim.tbl_contains({ "add", "claim", "finish", "reopen", "dismiss" }, sub)
end

local function lists_files(options)
    if options["--drafts"] or options["--inbox"] or options["--outbox"] or options["--status"] then return false end
    return options["--records"] or options["--ready"] or options["--mine"] or options["--blocked"]
        or (options["--type"] == "task" and not options["--needs-me"])
end

local function recalls_passages(options)
    for _, flag in ipairs({ "--similar", "--line", "--subject", "--context", "--run" }) do
        if options[flag] then return false end
    end
    return true
end

local function serve(request)
    local argv = { cli.executable, "--root", request.root }
    if request.json then table.insert(argv, "--json") end
    vim.list_extend(argv, request.args)
    vim.cmd("new")
    vim.b.lorebin_root = request.root
    local ok, err = pcall(vim.fn.jobstart, argv, { term = true })
    if ok then return end
    vim.cmd("bwipeout!")
    error(err, 0)
end

local function execute(opts)
    local request = arguments.command(opts)
    local root, args, sub, options = request.root, request.args, request.sub, request.options
    if request.read_only then table.insert(args, 2, "--read-only") end
    if request.report then return results.report(request) end
    if (request.read_only or cli.read_only()) and (options["--edit"]
        or ((sub == "edit" or sub == "remove") and not options["--dry-run"])) then
        error("Read-only mode forbids this operation.", 0)
    end
    if sub == "serve" then return serve(request) end
    if sub == "edit" then return edit(request) end
    if sub == "timeline" and timeline_action(options) then return timeline(request) end
    if sub == "remove" then return remove(request) end
    if writes(request) then
        if options["--edit"] and vim.tbl_contains(composed, sub) then return compose(request) end
        return save(request)
    end
    if request.json then return results.report(request) end
    local title = table.concat(args, " ")
    if sub == "list" and lists_files(options) then
        return cli.run(root, args, function(records, _, response)
            results.records(root, title, records, options["--updated"], response)
        end)
    end
    if sub == "recall" and recalls_passages(options) then
        return results.recall(request, title)
    end
    if options["--references"] or sub == "doctor" then
        return cli.run(root, args, function(hits) results.locations(root, args, hits) end)
    end
    if sub == "sync" then
        return cli.run(root, args, function(text) info(vim.trim(text)) end, { plain = true })
    end
    return results.report(request)
end

local function item_at_cursor(root)
    local line, column = vim.api.nvim_get_current_line(), vim.fn.col(".")
    local first
    for start, word, stop in line:gmatch("()([%w/-]+)()") do
        if project.is_record(root, word) or project.is_reference(word) then
            if column >= start and column < stop then return word end
            first = first or word
        end
    end
    return first
end

function M.follow()
    local root = vim.b.lorebin_root
    local id = root and item_at_cursor(root)
    if not id then return vim.cmd("normal! \r") end
    if project.is_record(root, id) then return open(root, project.record_path(id)) end
    results.report({ root = root, args = { "show", id } })
end

function M.command(opts)
    local ok, err = pcall(execute, opts)
    if not ok then vim.notify("lorebin: " .. err, vim.log.levels.ERROR) end
end

M.complete = arguments.complete

return M
