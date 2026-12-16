local ts = vim.treesitter
local M = {}

local function destination()
    local line = vim.api.nvim_get_current_line()
    if not line:find("%]%(%s*<?/") then return end
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local tree = ts.get_string_parser(line, "markdown_inline"):parse()[1]
    local node = tree:root():named_descendant_for_range(0, col, 0, col + 1)
    if not node or node:type() ~= "link_destination" then return end
    local url = ts.get_node_text(node, line):gsub("^<(.*)>$", "%1")
    if not url:match("^/[^/]") then return end
    local path, fragment = url:match("^([^#]+)#?(.*)$")
    return vim.uri_decode(path), vim.uri_decode(fragment)
end

local function heading_slug(title)
    title = title:gsub("%s+#+%s*$", ""):gsub("%[([^%]]*)%]%b()", "%1")
    return vim.fn.tolower(vim.trim(title)):gsub("[^%w%s_%-\128-\255]", ""):gsub("%s", "-")
end

local function heading_line(fragment)
    local tree = ts.get_parser(0, "markdown"):parse()[1]
    local query = ts.query.parse("markdown", [[
        (atx_heading (inline) @title)
        (setext_heading (paragraph (inline) @title))
    ]])
    local used = {}
    for _, node in query:iter_captures(tree:root(), 0) do
        local base = heading_slug(ts.get_node_text(node, 0))
        local slug = base
        while used[slug] do
            used[base] = used[base] + 1
            slug = base .. "-" .. used[base]
        end
        if slug == fragment then return node:start() + 1 end
        used[slug] = 0
    end
end

function M.follow()
    local path, fragment = destination()
    local root = path and vim.fs.root(0, ".git")
    if not root then
        vim.cmd.normal({ args = { vim.v.count1 .. "gf" }, bang = true })
        return
    end

    local file = not path:find("%c") and vim.uv.fs_realpath(root .. path)
    local prefix = vim.uv.fs_realpath(root) .. "/"
    if not file or not vim.startswith(file, prefix) or vim.fn.filereadable(file) == 0 then
        vim.notify("lorebin: No file in this checkout at " .. path, vim.log.levels.WARN)
        return
    end
    vim.cmd.edit(vim.fn.fnameescape(file))
    if fragment == "" then return end
    local line = heading_line(fragment)
    if line then
        vim.api.nvim_win_set_cursor(0, { line, 0 })
        vim.cmd("normal! zv")
    else
        vim.notify("lorebin: No heading for #" .. fragment .. " in " .. path, vim.log.levels.WARN)
    end
end

return M
