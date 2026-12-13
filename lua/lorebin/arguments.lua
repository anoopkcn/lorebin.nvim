local cli = require("lorebin.cli")
local project = require("lorebin.project")
local M = {}

local box = { "-a", "--all", "--status" }
local flags = {
    search = { "--local", "--connected", "--depth", "--project", "--global", "--cached", "--file", "--max-bytes" },
    ls = { "-a", "--all", "-c", "--closed", "-r", "--reverse", "--type", "--cached" },
    ready = { "--cached" },
    new = { "--type", "--file", "--tag", "--source", "--depends-on", "--supersedes", "--origin",
        "--similar", "--inbox", "--outbox", "--resubmit" },
    inbox = box,
    outbox = box,
    dismiss = { "--reason" },
    project = { "info", "list", "connections", "scope", "acceptance", "connect", "disconnect",
        "discover", "prefer", "forget", "upgrade", "fork" },
}
local switches = { "--local", "--connected", "--global", "--cached", "--similar", "--inbox", "--resubmit" }
local id_commands = { "goto", "show", "ref", "yank", "close", "resume", "find" }
local commands = vim.list_extend({ "init", "todo", "sync", "query", "doctor", "accept", "withdraw" }, id_commands)
vim.list_extend(commands, vim.tbl_keys(flags))
table.sort(commands)

--- Split leading options from the literal title or query. Use -- to start
--- with a flag name. Reject missing values before running a write command.
function M.parse(sub, rest, path)
    local args, options = { sub }, {}
    while rest ~= "" do
        local flag, tail = rest:match("^(%S+)%s*(.*)$")
        if flag == "--" then
            rest = tail
            break
        end
        if not vim.tbl_contains(flags[sub], flag) then break end
        rest = tail
        table.insert(args, flag)
        if vim.tbl_contains(switches, flag) then
            options[flag] = true
        else
            local value
            if rest:match("^[\"']") then
                local quote = rest:sub(1, 1)
                value, rest = rest:sub(2):match("^(.-)" .. quote .. "%s*(.*)$")
            else
                value, rest = rest:match("^(%S+)%s*(.*)$")
            end
            if flag == "--file" and value == "%" then
                if not path then error("Open a project file to use --file %.", 0) end
                value = path
            end
            if not value or value == "" or vim.startswith(value, "--") or value == "-h" then
                error("Supply a value for " .. flag, 0)
            end
            options[flag] = value
            table.insert(args, value)
        end
    end
    return args, options, rest
end

--- Split a Neovim command into its subcommand and remaining text or report usage.
function M.command(opts)
    local sub, rest = opts.args:match("^%s*(%S+)%s*(.-)%s*$")
    if not vim.tbl_contains(commands, sub) then error("Use :Lorebin " .. table.concat(commands, "|"), 0) end
    if vim.tbl_contains({ "init", "todo", "doctor", "sync" }, sub) and rest ~= "" then
        error(":Lorebin " .. sub .. " takes no arguments.", 0)
    end
    if (opts.range or 0) > 0 and sub ~= "new" then error("Only :Lorebin new takes a range.", 0) end
    return sub, rest
end

local function ids(args, lead)
    local registry = args[1] == "project"
    local ok, result = pcall(function() return cli.run(project.locate(registry), args) end)
    if not ok then return {} end
    local candidates, seen = {}, {}
    local menus = vim.fn.has("nvim-0.13") == 1
    for _, record in ipairs(result) do
        local id = record.id
        if not seen[id] and (vim.startswith(id, lead) or vim.startswith(id:sub(registry and 12 or 10), lead)) then
            seen[id] = true
            candidates[#candidates + 1] = menus and { word = id, menu = record.title or record.path } or id
        end
    end
    return candidates
end

--- Complete subcommands, flags, record types and IDs for :Lorebin.
function M.complete(lead, line, pos)
    local words = vim.split(line:sub(1, pos), "%s+", { trimempty = true })
    local n = #words + (lead == "" and 1 or 0)
    local sub, prev = words[2], words[n - 1]
    local candidates = flags[sub] or {}
    if n == 2 then
        candidates = commands
    elseif (sub == "ls" or sub == "new") and prev == "--type" then
        candidates = { "task", "note", "decision" }
    elseif prev == "--file" then
        candidates = { "%" }
    elseif prev == "--status" then
        candidates = { "pending", "accepting", "accepted", "dismissed", "withdrawn" }
    elseif prev == "--project" or prev == "--outbox"
        or (sub == "project" and vim.tbl_contains({ "info", "connect", "disconnect" }, prev)) then
        return ids({ "project", "list" }, lead)
    elseif sub == "project" and n > 3 then
        local values = { scope = { "local", "connected" }, acceptance = { "agent", "manual", "disabled" } }
        candidates = values[prev] or {}
    elseif (n == 3 and vim.tbl_contains(id_commands, sub))
        or (sub == "new" and vim.tbl_contains({ "--source", "--depends-on", "--supersedes" }, prev)) then
        return ids({ "ls", "-a", "-r" }, lead)
    elseif n == 3 and (sub == "accept" or sub == "dismiss") then
        return ids({ "inbox" }, lead)
    elseif n == 3 and sub == "withdraw" then
        return ids({ "outbox", "--status", "pending" }, lead)
    elseif n == 3 and (sub == "inbox" or sub == "outbox") and not vim.startswith(lead, "-") then
        local matches = ids({ sub }, lead)
        if lead == "" then vim.list_extend(matches, box) end
        return matches
    end
    return vim.tbl_filter(function(word) return vim.startswith(word, lead) end, candidates)
end

return M
