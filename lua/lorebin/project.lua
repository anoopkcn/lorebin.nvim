local cli = require("lorebin.cli")
local M = {}
local id_char = "[0-9a-hjkmnp-tv-z]"
local id_pattern = id_char:rep(12)
local project_pattern = "p%-" .. id_char:rep(16)
local record_dir = "%.lorebin/records/(" .. id_pattern .. ")/"
local qualified = project_pattern .. "/" .. id_pattern

--- Return the nearest checkout and relative buffer path. A missing checkout
--- raises an error unless the command also works outside a project.
function M.locate(optional)
    if vim.b.lorebin_root then return vim.b.lorebin_root end
    local name = vim.api.nvim_buf_get_name(0)
    local directory = vim.fn.isdirectory(name) == 1
    local file = vim.bo.buftype == "" and name ~= "" and not directory
    local start = directory and name or file and vim.fs.dirname(name) or vim.fn.getcwd()
    if vim.bo.buftype == "quickfix" then
        local context = vim.fn.getqflist({ context = 0 }).context
        if type(context) == "table" and context.lorebin_root then start = context.lorebin_root end
    end
    local root = vim.fs.root(start, ".lorebin")
    if not root and optional then return nil end
    if not root then error("No .lorebin directory found from " .. start .. ". Run :Lorebin init at the project root.", 0) end
    local prefix = vim.endswith(root, "/") and root or root .. "/"
    return root, file and name:sub(#prefix + 1) or nil
end

--- Resolve a qualified record ID in Lorebin's chosen checkout. Propagate
--- unavailable or ambiguous project errors instead of guessing a path.
function M.resolve(root, id)
    local target, record = id:match("^([a-z0-9%-]+)/([a-z0-9%-]+)$")
    if not target then return root, id end
    local checkout = cli.run(root, { "show", "--", target })
    if not checkout.path then error("Use the full project ID for " .. target, 0) end
    return checkout.path, record, checkout.id
end

--- Return the full ID of the record containing this project-relative file.
function M.owner(path)
    return (path or ""):match("^" .. record_dir)
end

function M.sync_record(path)
    local root, id = path:match("^(.*/)" .. record_dir .. "RECORD%.md$")
    if not id then return end
    local ok, err = pcall(cli.run, root, { "sync", id })
    if not ok then vim.notify("lorebin: Saved " .. id .. " but sync failed. " .. err, vim.log.levels.ERROR) end
end

--- Find the ID at the cursor, falling back to a TASK reference on this line.
function M.at_cursor(include_projects_and_suggestions)
    local line = vim.api.nvim_get_current_line()
    local col = vim.api.nvim_win_get_cursor(0)[2] + 1
    local function match(pattern)
        for start, id, after in line:gmatch("()%f[%w_](" .. pattern .. ")%f[^%w_]()") do
            if start <= col and col < after then return id, start end
        end
    end
    local target = match(qualified)
    if target then return target end
    if include_projects_and_suggestions then
        local other = match("s%-" .. id_pattern) or match(project_pattern)
        if other then return other end
    end
    local record, at = match(id_pattern)
    if record and not line:sub(1, at - 1):match("%f[%w_][sp]%-$") then return record end
    local previous
    for start, id in line:gmatch("()TASK%((" .. id_pattern .. ")%)") do
        if start > col then return previous or id end
        previous = id
    end
    return previous
end

--- Refuse CLI writes when the loaded copy is protected or differs from disk.
function M.check_buffer(buf, disk)
    if not vim.api.nvim_buf_is_loaded(buf) then return end
    local options = vim.bo[buf]
    if options.modified then error("Save your changes before updating this file.", 0) end
    if options.readonly or not options.modifiable then error("This buffer is read-only.", 0) end
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    if not vim.deep_equal(lines, disk) then error("File changed on disk. Reload it before continuing.", 0) end
end

--- Refresh a clean buffer after the CLI replaces the file, preserving its view.
function M.reload(buf)
    if not vim.api.nvim_buf_is_loaded(buf) then return end
    vim.api.nvim_buf_call(buf, function()
        local view = vim.fn.winsaveview()
        vim.cmd("keepalt keepjumps edit")
        vim.fn.winrestview(view)
    end)
end

return M
