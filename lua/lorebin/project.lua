local cli = require("lorebin.cli")
local M = {}
local id_char = "[0-9a-hjkmnp-tv-z]"
local id_pattern = id_char:rep(12)
local record_dir = "%.lorebin/records/(" .. id_pattern .. ")/"

function M.is_record(root, id)
    return id:match("^" .. id_pattern .. "$") ~= nil and vim.uv.fs_stat(vim.fs.joinpath(root, M.record_path(id))) ~= nil
end

function M.is_reference(id)
    return id:match("^[sdca]%-" .. id_pattern .. "$") ~= nil or id:match("^[%w-]+/" .. id_pattern .. "$") ~= nil
end

function M.is_draft(id)
    return id:match("^d%-" .. id_pattern .. "$") ~= nil
end

function M.record_path(id)
    return vim.fs.joinpath(".lorebin", "records", id, "RECORD.md")
end

--- Return the nearest checkout and relative buffer path. A missing checkout
--- raises an error unless the command also works outside a project.
function M.locate(optional, explicit)
    if not explicit and vim.b.lorebin_root then return vim.b.lorebin_root end
    local name = vim.api.nvim_buf_get_name(0)
    local directory = vim.fn.isdirectory(name) == 1
    local file = vim.bo.buftype == "" and name ~= "" and not directory
    local start = directory and name or file and vim.fs.dirname(name) or vim.fn.getcwd()
    if vim.bo.buftype == "quickfix" then
        local context = vim.fn.getqflist({ context = 0 }).context
        if type(context) == "table" and context.lorebin_root then start = context.lorebin_root end
    end
    local root = explicit or vim.fs.root(start, ".lorebin")
    if not root and optional then return vim.fs.root(vim.fn.getcwd(), ".lorebin") end
    if not root then error("No .lorebin directory found from " .. start .. ". Run :Lorebin project --init at the project root.", 0) end
    local prefix = vim.endswith(root, "/") and root or root .. "/"
    return root, file and vim.startswith(name, prefix) and name:sub(#prefix + 1) or nil
end

local function joined(root)
    return vim.uv.fs_stat(vim.fs.joinpath(root, ".lorebin", "state", "joined")) ~= nil
end

function M.phase(workflow)
    return next(workflow.state)
end

local function reserved(root, id)
    local ok, _, _, response = pcall(cli.run, root, { "list", "--type", "task", "--read-only" })
    if not ok then return false end
    for _, claim in ipairs(response.claims) do
        if claim.task == id then return true end
    end
    for _, item in ipairs(response.workflows) do
        if item.id == id then
            local phase = M.phase(item.workflow)
            return phase == "submitted" or phase == "review"
        end
    end
    return false
end

function M.protect(buf)
    local root, id = vim.api.nvim_buf_get_name(buf):match("^(.*/)" .. record_dir)
    if not root then return end
    local open = vim.tbl_contains(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "- STATUS: OPEN")
    local locked = cli.read_only() or vim.env.LOREBIN_ALLOW_WRITES ~= nil or joined(root) or (open and reserved(root, id))
    if locked then
        vim.bo[buf].modifiable = false
    elseif vim.b[buf].lorebin_locked then
        vim.bo[buf].modifiable = true
    end
    vim.b[buf].lorebin_locked = locked
end

function M.sync_record(path)
    local root, id = path:match("^(.*/)" .. record_dir .. "RECORD%.md$")
    if not id or joined(root) then return end
    local ok, err = pcall(cli.run, root, { "sync", id })
    if not ok then vim.notify("lorebin: Saved " .. id .. " but sync failed. " .. err, vim.log.levels.ERROR) end
end

local function buffer(root, path)
    local filename = vim.fs.joinpath(root, path)
    local buf = vim.fn.bufnr(filename)
    if buf == -1 then return -1, filename end
    local name = vim.api.nvim_buf_get_name(buf)
    if name ~= filename then
        local real = vim.uv.fs_realpath(filename)
        if not real or vim.uv.fs_realpath(name) ~= real then return -1, filename end
    end
    return buf, filename
end

function M.relock(root, id)
    local buf = buffer(root, M.record_path(id))
    if buf ~= -1 then M.protect(buf) end
end

--- Refuse CLI writes when the loaded copy is protected or differs from disk.
function M.checked_buffer(root, path)
    local buf, filename = buffer(root, path)
    if buf == -1 or not vim.api.nvim_buf_is_loaded(buf) then return buf end
    local options = vim.bo[buf]
    if options.modified then error("Save your changes before updating this file.", 0) end
    if not vim.b[buf].lorebin_locked and (options.readonly or not options.modifiable) then
        error("This buffer is read-only.", 0)
    end
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    if not vim.deep_equal(lines, vim.fn.readfile(filename)) then
        error("File changed on disk. Reload it before continuing.", 0)
    end
    return buf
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
