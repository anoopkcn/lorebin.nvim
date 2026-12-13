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

--- Show a list of record summaries in quickfix.
function M.records(root, title, list)
    local items = {}
    for _, record in ipairs(list) do
        local label = record.type == "task" and record.status or record.type
        items[#items + 1] = item(root, record.path, 1, ("[%s] %s"):format(label, record.title))
    end
    quickfix(root, title, items)
end

--- List task references or doctor diagnostics, including issues without a target.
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

-- Match whole lines so a short paragraph isn't mistaken for part of the title.
local function locate(lines, start, text, query)
    local body = vim.split(text, "\n", { plain = true })
    local function matches(first)
        for i, line in ipairs(body) do
            if vim.trim(lines[first + i - 1]) ~= vim.trim(line) then return false end
        end
        return true
    end
    for first = start, #lines - #body + 1 do
        if matches(first) then
            local next_line = first + #body
            for i, line in ipairs(body) do
                if line:lower():find(query, 1, true) then return first + i - 1, next_line end
            end
            return first, next_line
        end
    end
    return 1, start
end

local function passages(items, root, match, label, query)
    local first = match.passages[1]
    if #match.passages == 1 and first.heading == "" and first.text == match.record.title then
        items[#items + 1] = item(root, match.record.path, 1, label)
        return
    end
    local filename = vim.fs.joinpath(root, match.record.path)
    local ok, lines = pcall(vim.fn.readfile, filename)
    if not ok then lines = {} end
    -- Lorebin emits passages in reading order, including repeated paragraphs.
    local line, start = 1, 1
    for _, passage in ipairs(match.passages) do
        local text = passage.text
        line, start = locate(lines, start, text, query)
        local heading = passage.heading ~= "" and " / " .. passage.heading or ""
        local preview = "  " .. text:gsub("%s+", " ")
        items[#items + 1] = item(root, match.record.path, line, label .. heading .. preview)
    end
end

--- Show ranked passages in quickfix. If a passage cannot be located in the
--- saved Markdown, its entry points to the start of the record.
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
            passages(items, checkout, match, label, query)
        end
        quickfix(root, title, items, result.omitted)
    end)
end

--- Open a disposable report while keeping Lorebin commands in its checkout.
function M.report(root, lines, path, filetype)
    vim.cmd("new")
    vim.b.lorebin_root, vim.b.lorebin_record = root, path
    vim.bo.buftype, vim.bo.bufhidden, vim.bo.swapfile = "nofile", "wipe", false
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    vim.bo.filetype, vim.bo.modifiable = filetype or "text", false
    vim.keymap.set("n", "q", "<Cmd>close<CR>", { buffer = true, desc = "Close Lorebin report" })
end

return M
