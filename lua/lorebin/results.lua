local cli = require("lorebin.cli")
local M = {}

local function quickfix(root, title, items, omitted)
    if omitted and omitted > 0 then
        title = ("%s (%d %s omitted)"):format(title, omitted, omitted == 1 and "passage" or "passages")
    end
    vim.fn.setqflist({}, " ", {
        title = "Lorebin " .. title, items = items, context = { lorebin_root = root },
    })
    if #items == 0 then
        local message = title == "doctor" and "No issues found." or "No matches for " .. title
        if omitted and omitted > 0 then message = title .. ". Increase --max-bytes to see more." end
        vim.notify("lorebin: " .. message, vim.log.levels.INFO)
        return
    end
    vim.cmd("botright copen")
end

local function item(root, path, line, text)
    return { filename = vim.fs.joinpath(root, path), lnum = line, text = text }
end

function M.records(root, title, list)
    local items = {}
    for _, record in ipairs(list) do
        local label = record.type == "task" and record.status or record.type
        items[#items + 1] = item(root, record.path, 1, ("[%s] %s"):format(label, record.title))
    end
    quickfix(root, title, items)
end

function M.locations(root, args)
    cli.run(root, args, function(hits)
        local items = {}
        for _, hit in ipairs(hits) do
            local text = hit.text or hit.reason
            if type(hit.target) == "string" then text = text .. " " .. hit.target end
            items[#items + 1] = item(root, hit.path, hit.line, text)
        end
        quickfix(root, table.concat(args, " "), items)
    end)
end

function M.show_removal_blockers(root, report)
    local items = {}
    for _, ref in ipairs(report.references) do
        items[#items + 1] = item(root, ref.path, ref.line, "Reference to " .. report.id)
    end
    for _, name in ipairs(report.attachments) do
        local path = vim.fs.joinpath(".lorebin", "records", report.id, name)
        items[#items + 1] = item(root, path, 1, "Attachment of " .. report.id)
    end
    if #items == 0 then return false end
    quickfix(root, "Cannot remove " .. report.id .. "  " .. report.title, items)
    return true
end

function M.search(root, args, title, query)
    query = query:lower()
    cli.run(root, args, function(result)
        local items = {}
        for _, match in ipairs(result.matches) do
            local checkout = match.project and match.project.root or root
            local label = match.record.title .. " [" .. table.concat(match.reasons, ", ") .. "]"
            if match.project and not match.project["local"] then
                local name = type(match.project.id) == "string" and match.project.id or checkout
                label = name .. "  " .. label
            end
            for _, passage in ipairs(match.passages) do
                local line, text = passage.line, label
                if passage.heading ~= "" then text = text .. " / " .. passage.heading end
                if line ~= 1 then
                    text = text .. "  " .. passage.text:gsub("%s+", " ")
                    local pos = passage.text:lower():find(query, 1, true)
                    if pos then line = line + vim.fn.count(passage.text:sub(1, pos - 1), "\n") end
                end
                items[#items + 1] = item(checkout, match.record.path, line, text)
            end
        end
        quickfix(root, title, items, result.omitted)
    end)
end

function M.report(root, args)
    cli.run(root, args, function(text)
        if text == "" then return vim.notify("lorebin: No results for " .. table.concat(args, " ")) end
        vim.cmd("new")
        vim.b.lorebin_root = root
        vim.bo.buftype, vim.bo.bufhidden, vim.bo.swapfile = "nofile", "wipe", false
        vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(text:gsub("\n$", ""), "\n", { plain = true }))
        vim.bo.filetype, vim.bo.modifiable = "text", false
        vim.keymap.set("n", "q", "<Cmd>close<CR>", { buffer = true, desc = "Close Lorebin report" })
    end, { plain = true })
end

return M
