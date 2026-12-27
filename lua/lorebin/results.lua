local cli = require("lorebin.cli")
local project = require("lorebin.project")
local M = {}

local function quickfix(root, title, items, omitted)
    if omitted and omitted > 0 then
        title = ("%s (%d %s omitted)"):format(title, omitted, omitted == 1 and "passage" or "passages")
    end
    vim.fn.setqflist({}, " ", {
        title = "Lorebin " .. title, items = items, context = { lorebin_root = root },
    })
    if #items == 0 then
        local message = vim.startswith(title, "doctor") and "No issues found." or "No matches for " .. title
        if omitted and omitted > 0 then message = title .. ". Increase --max-bytes to see more." end
        vim.notify("lorebin: " .. message, vim.log.levels.INFO)
        return
    end
    vim.cmd("botright copen")
end

local function item(root, path, line, text)
    return { filename = vim.fs.joinpath(root, path), lnum = line, text = text }
end

function M.records(root, title, list, updated, response)
    local items, claims, phases = {}, {}, {}
    for _, claim in ipairs(response.claims or {}) do claims[claim.task] = claim end
    for _, entry in ipairs(response.workflows or {}) do
        local phase = project.phase(entry.workflow)
        if phase ~= "implementation" then phases[entry.id] = phase:gsub("_", " ") end
    end
    for _, record in ipairs(list) do
        local label = phases[record.id] or (type(record.status) == "string" and record.status:lower()) or record.type
        local text = ("[%s] %s"):format(label, record.title)
        if updated then text = (record.updated or record.created) .. "  " .. text end
        local claim = claims[record.id]
        if claim then text = ("%s  Claimed as %s by %s"):format(text, claim.id, claim.actor) end
        if type(record.conflicts_with) == "string" then text = text .. "  Conflicts with " .. record.conflicts_with end
        items[#items + 1] = item(root, record.path, 1, text)
    end
    quickfix(root, title, items)
end

function M.locations(root, args, hits)
    local items = {}
    local expanded = vim.tbl_contains(args, "--all")
    local title = table.concat(args, " ")
    if hits.omitted and hits.omitted > 0 then title = title .. " (" .. hits.omitted .. " omitted)" end
    for _, hit in ipairs(hits.findings or hits) do
        local text = hit.text or hit.reason
        if type(hit.target) == "string" then text = text .. " " .. hit.target end
        if hit.level then
            text = "[" .. hit.level .. "] " .. text
            if expanded then text = text .. "  " .. hit.action end
        end
        items[#items + 1] = item(root, hit.path, hit.line, text)
    end
    quickfix(root, title, items)
end

function M.show_removal_blockers(root, report, json)
    local items = {}
    for _, ref in ipairs(report.references) do
        items[#items + 1] = item(root, ref.path, ref.line, "Reference to " .. report.id)
    end
    for _, name in ipairs(report.attachments) do
        local path = vim.fs.joinpath(".lorebin", "records", report.id, name)
        items[#items + 1] = item(root, path, 1, "Attachment of " .. report.id)
    end
    for _, id in ipairs(report.replaces) do
        items[#items + 1] = item(root, project.record_path(id), 1, report.id .. " replaces " .. id)
    end
    if #items == 0 then return false end
    if json then
        M.display(root, json, true)
    else
        quickfix(root, "Cannot remove " .. report.id .. "  " .. report.title, items)
    end
    return true
end

local function titles(request, title, matches)
    local root = request.root
    local items, checkouts = {}, {}
    for _, match in ipairs(matches) do
        local checkout, id = root, match.id
        if type(match.project) == "string" then
            id = match.project .. "/" .. id
            if not checkouts[match.project] then
                checkouts[match.project] = cli.lookup(request, { "show", match.project }).path
            end
            checkout = checkouts[match.project]
        end
        items[#items + 1] = item(checkout, project.record_path(match.id), 1, id .. "  " .. match.title)
    end
    quickfix(root, title, items)
end

local function evidence(root, match, query)
    local record, items = match.record, {}
    local checkout, label = root, record.title
    if match.reasons then
        label = label .. " [" .. table.concat(match.reasons, ", ") .. "]"
    else
        label = "[" .. record.type .. "] " .. label
    end
    if type(match.superseded_by) == "table" and #match.superseded_by > 0 then
        label = label .. "  Superseded by " .. table.concat(match.superseded_by, ", ")
    end
    if type(record.conflicts_with) == "string" then
        label = label .. "  Conflicts with " .. record.conflicts_with
    end
    if type(match.project) == "table" then
        checkout = match.project.root
        if not match.project["local"] then
            label = (type(match.project.id) == "string" and match.project.id or checkout) .. "  " .. label
        end
    end
    for _, passage in ipairs(match.passages or {}) do
        local line, text = passage.line, label
        if passage.heading ~= "" then text = text .. " / " .. passage.heading end
        if line ~= 1 then
            text = text .. "  " .. passage.text:gsub("%s+", " ")
            local pos = passage.text:lower():find(query, 1, true)
            if pos then line = line + vim.fn.count(passage.text:sub(1, pos - 1), "\n") end
        end
        items[#items + 1] = item(checkout, record.path, line, text)
    end
    if #items == 0 then
        local summary = type(match.summary) == "string" and "  " .. match.summary:gsub("%s+", " ") or ""
        items[1] = item(checkout, record.path, 1, label .. summary)
    end
    return items
end

local function notices(result)
    local lines = {}
    if type(result.correction) == "table" then
        lines[#lines + 1] = "Spelling: " .. result.correction.from .. " -> " .. result.correction.to
    end
    if result.weak then lines[#lines + 1] = "Weak matches. Try other words." end
    if type(result.resolution) == "table" then
        local resolution = result.resolution
        lines[#lines + 1] = ("Subject %s is %s. Run :Lorebin resolve %s to see the choice."):format(
            resolution.subject, resolution.status, resolution.subject)
    end
    if #(result.attention or {}) > 0 then
        lines[#lines + 1] = "Planned checks may need attention. Run :Lorebin list --needs-me."
    end
    local coverage = result.coverage
    for _, skipped in ipairs(type(coverage) == "table" and coverage.skipped or {}) do
        lines[#lines + 1] = ("Skipped project %s (%s)"):format(skipped.project, skipped.reason:gsub("_", " "))
    end
    if #lines > 0 then vim.notify("lorebin: " .. table.concat(lines, "\n"), vim.log.levels.INFO) end
end

local function link_text(link, source)
    local properties, names = link.properties or {}, {}
    local text = ("%s %s %s"):format(source or link.source, link.relation, link.target)
    if properties.revision then text = text .. "@" .. properties.revision end
    for name, value in pairs(properties) do
        if value == true then table.insert(names, name) end
    end
    table.sort(names)
    if #names > 0 then text = text .. " (" .. table.concat(names, ", ") .. ")" end
    return text
end

function M.link_changes(source, response)
    local labels = { link = "Linked", unlink = "Unlinked", update = "Updated" }
    local lines, changed = {}, false
    for _, link in ipairs(response.links) do
        changed = changed or link.changed
        local label = labels[link.operation]
        if not link.changed then
            label = link.operation == "link" and "Already linked" or "Unchanged"
        elseif response.dry_run then
            label = "Would " .. link.operation
        end
        lines[#lines + 1] = label .. ": " .. link_text(link, source)
    end
    if response.changed and not changed then
        table.insert(lines, 1, (response.dry_run and "Would update " or "Updated ") .. source)
    end
    return table.concat(lines, "\n")
end

function M.recall(request, title)
    local root = request.root
    local query = (request.values[1] or ""):lower()
    cli.run(root, request.args, function(result)
        if request.options["--titles"] then
            titles(request, title, result.matches)
            return notices(result)
        end
        local items = {}
        for _, match in ipairs(result.matches) do vim.list_extend(items, evidence(root, match, query)) end
        for _, match in ipairs(result.linked or {}) do
            local text = ("Linked  %s  (%s)"):format(match.record.title, link_text(match.via))
            items[#items + 1] = item(root, match.record.path, 1, text)
        end
        for _, lead in ipairs(result.leads or {}) do
            local text = ("Text lead  %s  (%s)"):format(lead.record.title, table.concat(lead.terms, ", "))
            items[#items + 1] = item(root, lead.record.path, lead.passage.line, text)
        end
        quickfix(root, title, items, result.omitted)
        notices(result)
    end)
end

function M.display(root, text, json)
    vim.cmd("new")
    vim.b.lorebin_root = root
    vim.bo.buftype, vim.bo.bufhidden, vim.bo.swapfile = "nofile", "wipe", false
    vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(text:gsub("\n$", ""), "\n", { plain = true }))
    vim.bo.filetype, vim.bo.modifiable = json and "json" or "text", false
    vim.keymap.set("n", "q", "<Cmd>close<CR>", { buffer = true, desc = "Close Lorebin report" })
    vim.keymap.set("n", "<CR>", function() require("lorebin").follow() end, {
        buffer = true, desc = "Open the Lorebin item on this line",
    })
end

function M.report(request)
    cli.run(request.root, request.args, function(text, raw)
        if text == "" then return vim.notify("lorebin: No results for " .. table.concat(request.args, " ")) end
        M.display(request.root, raw or text, request.json)
    end, { plain = not request.json, stdin = request.stdin })
end

return M
