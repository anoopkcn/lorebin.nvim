local cli = require("lorebin.cli")
local project = require("lorebin.project")
local M = {}

local commands = { "init", "project", "skill", "new", "list", "ls", "show", "edit", "remove", "suggestion",
    "search", "similar", "why", "ref", "todo", "sync", "doctor", "query", "help", "version" }
local global = { "--root", "--json", "--help" }
local aliases = { ["-a"] = "--all", ["-e"] = "--edit", ["-f"] = "--file", ["-h"] = "--help",
    ["-m"] = "--message", ["-n"] = "--limit", ["-r"] = "--reverse", ["-t"] = "--type" }
local flags = {
    project = { "list", "connections", "scope", "acceptance", "connect", "disconnect",
        "discover", "prefer", "forget", "upgrade", "fork" },
    skill = { "setup", "status", "remove", "show" },
    ["skill setup"] = { "--agent", "--project", "--dry-run", "--force" },
    ["skill status"] = { "--agent", "--project" },
    ["skill remove"] = { "--agent", "--project", "--dry-run" },
    ["skill show"] = { "records", "handoff", "suggestions", "connections", "query" },
    list = { "--all", "--reverse", "--current", "--updated", "--type", "--status", "--tag", "--file",
        "--limit", "--ready" },
    new = { "--check", "--type", "--file", "--tag", "--source", "--depends-on", "--supersedes", "--origin",
        "--slug", "--message", "--edit", "--stdin" },
    edit = { "--title", "--status", "--add-file", "--remove-file", "--add-source", "--remove-source",
        "--add-dependency", "--remove-dependency", "--append", "--replace", "--clear", "--message",
        "--stdin", "--revision" },
    show = { "--brief", "--full", "--evidence", "--stale" },
    remove = { "--dry-run", "--revision" },
    suggestion = { "new", "send", "list", "edit", "history", "review", "request", "reply", "accept",
        "dismiss", "withdraw" },
    ["suggestion new"] = { "--check", "--type", "--file", "--tag", "--source", "--resubmit", "--message",
        "--edit", "--stdin" },
    ["suggestion send"] = { "--type", "--source", "--resubmit", "--message", "--edit", "--stdin" },
    ["suggestion list"] = { "--all", "--reverse", "--type", "--status", "--tag", "--file", "--limit" },
    ["suggestion edit"] = { "--slug", "--remove-slug", "--add-tag", "--remove-tag" },
    ["suggestion review"] = { "--section", "--reviewer", "--message", "--stdin" },
    ["suggestion request"] = { "--reviewer", "--message", "--stdin" },
    ["suggestion reply"] = { "--section", "--reviewer", "--message", "--stdin" },
    ["suggestion accept"] = { "--into", "--preview", "--revision" },
    ["suggestion dismiss"] = { "--message" },
    ["suggestion withdraw"] = { "--message" },
    search = { "--brief", "--local", "--connected", "--depth", "--project", "--global", "--file",
        "--max-bytes", "--type", "--status", "--tag", "--limit" },
    similar = { "--id", "--type", "--file", "--limit", "--local", "--worktrees", "--connected", "--project", "--global" },
    why = { "--file", "--line", "--diff", "--staged", "--limit", "--max-bytes", "--tool", "--dependency" },
    todo = { "--file", "--line", "--apply", "--revision" },
    query = { "--stdin" },
}
local verification = { "--verified", "--tool", "--dependency", "--input" }
vim.list_extend(flags.new, verification)
vim.list_extend(flags.edit, verification)
vim.list_extend(flags.edit, flags["suggestion edit"])

local paths = { "--file", "--add-file", "--remove-file", "--input" }
local references = { "--id", "--into", "--source", "--depends-on", "--supersedes", "--add-source",
    "--remove-source", "--add-dependency", "--remove-dependency" }
local switches = { "--all", "--reverse", "--local", "--worktrees", "--connected", "--global", "--resubmit",
    "--check", "--preview", "--ready", "--current", "--updated", "--brief", "--full", "--stale",
    "--evidence", "--diff", "--staged", "--remove-slug", "--dry-run", "--apply", "--stdin", "--edit" }

local function tokenize(text, partial)
    local words, quote, word = {}, nil, nil
    local i = 1
    while i <= #text do
        local c = text:sub(i, i)
        local next_char = text:sub(i + 1, i + 1)
        if not quote and c:match("%s") then
            if word then table.insert(words, word) end
            word = nil
        elseif c == quote then
            quote = nil
        elseif not quote and (c == "'" or c == '"') then
            quote, word = c, word or ""
        elseif c == "\\" and quote ~= "'" and (not quote or next_char:match('[\\"$`]')) then
            if next_char == "" and not partial then error("Missing character after backslash.", 0) end
            word = (word or "") .. next_char
            i = i + 1
        else
            word = (word or "") .. c
        end
        i = i + 1
    end
    if quote and not partial then error("Unclosed " .. quote .. " quote.", 0) end
    if word then table.insert(words, word) end
    return words
end

local function globals(words)
    local args, root, json, help = {}, nil, false, false
    local literal = false
    local i = 1
    while i <= #words do
        local word = words[i]
        if literal then
            table.insert(args, word)
        elseif word == "--root" then
            if root then error("Supply --root only once.", 0) end
            i = i + 1
            local dir = words[i]
            if not dir or dir == "" or vim.startswith(dir, "--") or aliases[dir] then
                error("Supply a directory for --root.", 0)
            end
            root = vim.fs.normalize(vim.fn.fnamemodify(dir, ":p"))
        elseif word == "--json" then
            if json then error("Supply --json only once.", 0) end
            json = true
        else
            word = aliases[word] or word
            if word == "--help" then help = true end
            literal = word == "--"
            table.insert(args, word)
        end
        i = i + 1
    end
    return args, root, json, help
end

local function parse_options(request, path)
    local args, options = request.args, request.options
    local i = args[1] == "suggestion" and 3 or 2
    local literal = false
    while i <= #args do
        local word = args[i]
        if literal or not vim.startswith(word, "-") then
            table.insert(request.values, word)
        elseif word == "--" then
            literal = true
        elseif vim.tbl_contains(switches, word) then
            if options[word] then error("Supply " .. word .. " only once.", 0) end
            options[word] = true
        else
            if word == "--revision" and options[word] then error("Supply --revision only once.", 0) end
            i = i + 1
            local value = args[i]
            if not value or vim.startswith(value, "--") then error("Supply a value for " .. word, 0) end
            if value == "%" and vim.tbl_contains(paths, word) then
                if not path then error("Open a file in this checkout to use " .. word .. " %.", 0) end
                value = vim.startswith(path, "-") and "./" .. path or path
                args[i] = value
            end
            options[word] = value
        end
        i = i + 1
    end
end

function M.command(opts)
    local args, root, json, help = globals(tokenize(opts.args))
    local sub = args[1]
    local request = { args = args, root = root, json = json, sub = sub, options = {}, values = {} }
    if not sub or help or sub == "help" or sub == "version" or sub == "--version"
        or sub == "skill" or (sub == "suggestion" and not args[2]) then
        request.report = true
        return request
    end
    if not vim.tbl_contains(commands, sub) then error("Unknown command. Run :Lorebin help.", 0) end
    local path
    if sub == "init" then
        request.root = root or vim.fn.getcwd()
    elseif sub ~= "project" or not vim.tbl_contains({ "list", "discover", "forget", "prefer" }, args[2]) then
        request.root, path = project.locate(sub == "search" or sub == "show" or sub == "similar", root)
    end
    if sub == "suggestion" then request.sub = sub .. " " .. args[2] end
    if sub == "why" and #args == 1 then
        vim.list_extend(args, { "--file", "%", "--line", tostring(vim.fn.line(".")) })
    end
    parse_options(request, path)
    local options = request.options
    if options["--stdin"] then
        if options["--message"] or options["--edit"] then error("Choose one body input.", 0) end
        local first, last = 0, -1
        if opts.range > 0 then first, last = opts.line1 - 1, opts.line2 end
        request.stdin = table.concat(vim.api.nvim_buf_get_lines(0, first, last, false), "\n") .. "\n"
    elseif opts.range > 0 then
        error("Use --stdin to read a line range.", 0)
    end
    return request
end

local function available(item, action, here)
    if action == "reply" or action == "withdraw" then
        return item.sender == here and item.recipient ~= here and item.status == "pending"
    end
    return item.recipient == here and (item.status == "pending" or (action == "accept" and item.status == "accepting"))
end

local function ids(root, args, action)
    local ok, result = pcall(function()
        if args[1] == "project" then return cli.run(nil, args) end
        root = root or project.locate()
        local records = cli.run(root, args)
        if not action or action == "history" or action == "edit" then return records end
        local here = cli.run(root, { "project" }).id
        return vim.tbl_filter(function(item) return available(item, action, here) end, records)
    end)
    if not ok then return {} end
    local candidates, seen = {}, {}
    for _, record in ipairs(result) do
        local id = record.id
        if not seen[id] then
            seen[id] = true
            candidates[#candidates + 1] = { word = id, menu = record.title or record.path }
        end
    end
    return candidates
end

local function candidates(args, lead, root)
    local sub, prev, n = args[1], args[#args], #args
    if n == 0 then return vim.list_extend({ "--version" }, commands) end
    if sub == "ls" then sub = "list" end
    local action = sub == "suggestion" and args[2] or nil
    local flag = vim.startswith(lead, "-")
    if prev == "--type" then
        return action and { "task", "note" } or { "task", "note", "decision" }
    elseif prev == "--status" then
        return action and { "pending", "accepting", "accepted", "dismissed", "withdrawn" } or { "open", "closed" }
    elseif prev == "--agent" then
        return { "codex", "claude", "pi", "antigravity", "opencode" }
    elseif prev == "--verified" then
        return { "now" }
    elseif vim.tbl_contains(paths, prev) then
        return { "%" }
    elseif sub == "skill" and n > 1 then
        return flags["skill " .. args[2]] or {}
    elseif sub == "project" and n > 1 then
        if prev == "connect" or prev == "disconnect" then return ids(root, { "project", "list" }) end
        if prev == "scope" then return { "local", "connected" } end
        if prev == "acceptance" then return { "agent", "manual", "disabled" } end
        return {}
    elseif prev == "--project" or (sub == "show" and vim.startswith(lead, "p-")) then
        return ids(root, { "project", "list" })
    elseif (sub == "show" or prev == "--id") and vim.startswith(lead, "s-") then
        return ids(root, { "suggestion", "list", "--all" })
    elseif not flag and action and n == 2 and action ~= "new" and action ~= "list" then
        if action == "send" then return ids(root, { "project", "list" }) end
        return ids(root, { "suggestion", "list", "--all" }, action)
    elseif not flag and (sub == "sync" or vim.tbl_contains(references, prev)
        or (n == 1 and vim.tbl_contains({ "edit", "remove", "show", "ref" }, sub))
        or (sub == "remove" and prev == "--dry-run")) then
        return ids(root, { "list", "--all" })
    elseif sub == "show" then
        if vim.tbl_contains(args, "--stale") then return { "--since", "--limit", "--tool", "--dependency" } end
        if vim.tbl_contains(args, "--evidence") then return { "--tool", "--dependency" } end
        if vim.tbl_contains(args, "--brief") or vim.tbl_contains(args, "--full") then return {} end
        if n == 1 then return flags.show end
        if vim.startswith(args[2], "s-") then return { "--full" } end
        return { "--brief", "--full", "--evidence" }
    elseif action == "accept" then
        return vim.tbl_contains(args, "--into") and { "--preview", "--revision" } or { "--into" }
    elseif sub == "why" and n == 1 then
        return vim.list_extend({ "HEAD" }, flags.why)
    end
    return flags[action and "suggestion " .. action or sub] or {}
end

function M.complete(lead, line, pos)
    local text = line:sub(1, pos - #lead):gsub("^.-Lorebin%s*", "")
    local words = tokenize(text, true)
    if vim.tbl_contains(words, "--") then return {} end
    if words[#words] == "--root" then return vim.fn.getcompletion(lead, "dir") end
    local ok, args, root = pcall(globals, words)
    if not ok then return {} end
    local choices
    if args[1] == "help" then
        if #args == 1 then
            choices = commands
        elseif #args == 2 and vim.tbl_contains({ "project", "skill", "suggestion", "show" }, args[2]) then
            choices = flags[args[2]]
        else
            return {}
        end
    else
        choices = candidates(args, lead, root)
    end
    if vim.startswith(lead, "-") then
        choices = vim.list_extend(vim.list_extend({}, choices), global)
        for short, long in pairs(aliases) do
            if vim.tbl_contains(choices, long) then table.insert(choices, short) end
        end
    end
    return vim.tbl_filter(function(word)
        return vim.startswith(type(word) == "table" and word.word or word, lead)
    end, choices)
end

return M
