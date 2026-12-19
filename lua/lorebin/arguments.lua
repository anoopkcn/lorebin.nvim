local cli = require("lorebin.cli")
local project = require("lorebin.project")
local M = {}

local commands = { "remember", "recall", "search", "list", "show", "resolve", "explain", "status", "work",
    "proposal", "draft", "record", "init", "project", "policy", "sync", "doctor", "review", "ref", "query",
    "skill", "help", "version" }
local global = { "--root", "--json", "--help", "--agent", "--request-id" }
local aliases = { ["-a"] = "--all", ["-e"] = "--edit", ["-f"] = "--file", ["-h"] = "--help",
    ["-m"] = "--message", ["-n"] = "--limit", ["-r"] = "--reverse", ["-t"] = "--type" }
local links = { "based-on", "constrained-by", "contradicts", "derived-from", "supports", "informs", "produces" }
local body = { "--message", "--stdin", "--edit" }
local verification = { "--verified", "--tool", "--dependency", "--input" }
local creation = { "--tag", "--file", "--check", "--subject", "--when", "--scope", "--recheck", "--draft",
    "--slug", "--propose", "--resubmit", "--source", "--source-revision", "--origin" }
local review = { "--message", "--stdin", "--reviewer", "--section" }
local groups = {
    work = { "add", "list", "inspect", "claim", "renew", "report", "release", "finish", "reopen" },
    proposal = { "list", "send", "edit", "history", "review", "request", "reply", "accept", "dismiss",
        "withdraw", "process" },
    draft = { "list", "edit", "submit", "discard" },
    record = { "list", "edit", "history", "verify", "remove" },
    project = { "show", "list", "join", "leave", "connections", "connect", "disconnect", "scope", "discover",
        "prefer", "forget", "fork", "upgrade" },
    policy = { "show", "set", "grant", "revoke" },
    skill = { "setup", "status", "remove", "show" },
}
local flags = {
    remember = { "--type", "--unit", "--producer", "--run", "--event", "--value", "--command", "--metric",
        "--evidence", "--rationale", "--overrides", "--supersedes" },
    recall = { "--producer", "--run", "--metric", "--event", "--from", "--to", "--connected", "--file",
        "--line", "--subject", "--when", "--brief", "--limit", "--max-bytes", "--tool", "--dependency" },
    search = { "--similar", "--local", "--connected", "--depth", "--project", "--global", "--brief", "--full",
        "--max-bytes", "--type", "--status", "--tag", "--limit", "--file" },
    ["search --similar"] = { "--id", "--file", "--type", "--limit", "--local", "--worktrees", "--connected",
        "--project", "--global" },
    list = { "--all", "--limit", "--updated", "--type" },
    show = { "--brief", "--full", "--revision", "--format" },
    resolve = { "--when", "--tool", "--dependency" },
    explain = { "--reverse", "--depth", "--limit", "--when", "--tool", "--dependency" },
    review = { "--diff", "--staged", "--commit", "--limit", "--max-bytes", "--tool", "--dependency" },
    query = { "--stdin" },
    ["work add"] = { "--require-check", "--next", "--depends-on" },
    ["work list"] = { "--ready", "--mine", "--all", "--tag", "--file", "--updated", "--reverse", "--limit" },
    ["work claim"] = { "--lease", "--tag" },
    ["work renew"] = { "--lease" },
    ["work report"] = { "--title", "--metric", "--check" },
    ["work release"] = { "--reason" },
    ["work finish"] = { "--revision" },
    ["work reopen"] = { "--revision" },
    ["proposal list"] = { "--sent", "--both", "--all", "--status", "--type", "--tag", "--file", "--limit",
        "--reverse" },
    ["proposal send"] = { "--source", "--type", "--next", "--resubmit", "--value", "--command", "--metric",
        "--evidence", "--rationale", "--subject", "--when", "--scope", "--recheck" },
    ["proposal edit"] = { "--slug", "--remove-slug", "--add-tag", "--remove-tag" },
    ["proposal review"] = review,
    ["proposal request"] = { "--message", "--stdin", "--reviewer" },
    ["proposal reply"] = review,
    ["proposal accept"] = { "--type", "--into", "--preview", "--revision" },
    ["proposal dismiss"] = { "--message" },
    ["proposal withdraw"] = { "--message" },
    ["proposal process"] = { "--dry-run" },
    ["draft edit"] = { "--title", "--message" },
    ["draft submit"] = { "--propose" },
    ["record list"] = { "--all", "--status", "--type", "--tag", "--file", "--limit", "--updated", "--reverse" },
    ["record edit"] = { "--slug", "--remove-slug", "--add-tag", "--remove-tag", "--draft", "--title",
        "--revision", "--append", "--replace", "--message", "--stdin", "--clear", "--subject",
        "--remove-subject", "--when", "--remove-when", "--value", "--remove-value", "--command",
        "--remove-command", "--metric", "--remove-metric", "--add-file", "--remove-file" },
    ["record verify"] = { "--now", "--input", "--revision", "--tool", "--dependency" },
    ["record verify --stale"] = { "--since", "--limit", "--tool", "--dependency" },
    ["record remove"] = { "--dry-run", "--revision" },
    ["policy set"] = { "--from", "--type", "--require" },
    ["policy grant"] = { "--role" },
    ["skill setup"] = { "--agent", "--project", "--dry-run", "--force" },
    ["skill status"] = { "--agent", "--project" },
    ["skill remove"] = { "--agent", "--project", "--dry-run" },
}
local references = { "--id", "--into", "--source", "--depends-on", "--overrides", "--supersedes" }
for _, kind in ipairs(links) do
    vim.list_extend(creation, { "--" .. kind })
    vim.list_extend(references, { "--" .. kind })
end
for _, kind in ipairs(vim.list_extend({ "dependency", "source", "overrides", "supersedes" }, links)) do
    local pair = { "--add-" .. kind, "--remove-" .. kind }
    vim.list_extend(flags["record edit"], pair)
    vim.list_extend(references, pair)
end
for name, shared in pairs({
    remember = { body, creation, verification },
    ["work add"] = { body, creation, verification },
    ["work report"] = { body },
    ["work finish"] = { body, verification },
    ["proposal send"] = { body },
    ["record edit"] = { verification },
}) do
    for _, list in ipairs(shared) do vim.list_extend(flags[name], list) end
end

local paths = { "--file", "--add-file", "--remove-file", "--input", "--line" }
local switches = { "--all", "--reverse", "--local", "--worktrees", "--connected", "--global", "--resubmit",
    "--check", "--draft", "--propose", "--require-check", "--ready", "--mine", "--updated", "--brief", "--full",
    "--similar", "--stale", "--now", "--diff", "--staged", "--sent", "--both", "--preview", "--remove-slug",
    "--remove-subject", "--remove-value", "--remove-command", "--dry-run", "--stdin", "--edit" }
local values = {
    ["--verified"] = { "now" },
    ["--format"] = { "markdown" },
    ["--role"] = { "reader", "worker", "editor", "owner" },
    ["--require"] = { "metric", "command", "subject" },
    ["--commit"] = { "HEAD" },
}
local identified = { "show", "ref", "explain", "record edit", "record history", "record verify", "record remove" }
local claimed = { "work renew", "work report", "work release", "work finish" }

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
        elseif word ~= "--quiet" then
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
    local i = groups[args[1]] and 3 or 2
    local literal = false
    while i <= #args do
        local word = args[i]
        if literal or not vim.startswith(word, "-") then
            table.insert(request.values, word)
        elseif word == "--" then
            literal = true
        elseif vim.tbl_contains(switches, word) and not (word == "--check" and request.sub == "work report") then
            if options[word] then error("Supply " .. word .. " only once.", 0) end
            options[word] = true
        else
            if word == "--revision" and options[word] then error("Supply --revision only once.", 0) end
            i = i + 1
            local value = args[i]
            if not value or vim.startswith(value, "--") then error("Supply a value for " .. word, 0) end
            local current = value == "%" or (word == "--line" and vim.startswith(value, "%:"))
            if current and vim.tbl_contains(paths, word) then
                if not path then error("Open a file in this checkout to use " .. word .. " %.", 0) end
                local name = vim.startswith(path, "-") and "./" .. path or path
                value = name .. value:sub(2)
                if word == "--line" and value == name then value = name .. ":" .. vim.fn.line(".") end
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
    if sub == "serve" or sub == "completion" then error("Run lorebin " .. sub .. " in a terminal.", 0) end
    if groups[sub] and not help and (not args[2] or vim.startswith(args[2], "-")) then
        request.args, help = { "help", sub }, true
    end
    if not sub or help or sub == "help" or sub == "version" or sub == "--version" or sub == "skill" then
        request.report = true
        return request
    end
    if not vim.tbl_contains(commands, sub) then error("Unknown command. Run :Lorebin help.", 0) end
    if groups[sub] then request.sub = sub .. " " .. args[2] end
    local path
    if sub == "init" or request.sub == "project join" then
        request.root = root or vim.fn.getcwd()
    elseif sub ~= "project" or not vim.tbl_contains({ "list", "discover", "forget", "prefer" }, args[2]) then
        request.root, path = project.locate(sub == "search" or sub == "show", root)
    end
    if sub == "recall" and #args == 1 then vim.list_extend(args, { "--line", "%" }) end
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
        local records, _, response = cli.run(root, args)
        if action == "claims" then return response.attempts end
        if not action or action == "history" or action == "edit" then return records end
        local here = cli.run(root, { "project", "show" }).id
        return vim.tbl_filter(function(item) return available(item, action, here) end, records)
    end)
    if not ok or type(result) ~= "table" then return {} end
    local candidates, seen = {}, {}
    for _, record in ipairs(result) do
        local id = record.id
        if not seen[id] then
            seen[id] = true
            candidates[#candidates + 1] = { word = id, menu = record.title or record.path or record.task }
        end
    end
    return candidates
end

local function candidates(args, lead, root)
    local sub, prev, n = args[1], args[#args], #args
    if n == 0 then return vim.list_extend({ "--version" }, commands) end
    local actions = groups[sub]
    if actions and n == 1 then return actions end
    local action = actions and args[2]
    local name = action and sub .. " " .. action or sub
    local flag = vim.startswith(lead, "-")
    local first = not flag and n == (action and 2 or 1)
    local proposals = { "proposal", "list", "--both", "--all" }
    if values[prev] then
        return values[prev]
    elseif prev == "--type" then
        local kinds = { "finding", "observation", "decision", "constraint" }
        return name == "remember" and kinds or vim.list_extend({ "work" }, kinds)
    elseif prev == "--status" then
        return sub == "proposal" and { "pending", "accepting", "accepted", "dismissed", "withdrawn" }
            or { "open", "closed" }
    elseif prev == "--agent" then
        return sub == "skill" and { "codex", "claude", "pi", "antigravity", "opencode" } or {}
    elseif prev == "--check" and name == "work report" then
        return { "passed", "failed" }
    elseif vim.tbl_contains(paths, prev) then
        return { "%" }
    elseif sub == "project" and not flag then
        if prev == "connect" or prev == "disconnect" then return ids(root, { "project", "list" }) end
        return prev == "scope" and { "local", "connected" } or {}
    elseif sub == "policy" and not flag then
        if prev == "set" then return { "acceptance", "checks", "offline" } end
        if prev == "acceptance" then return { "manual", "automatic", "disabled" } end
        return prev == "checks" and { "optional", "required" } or {}
    elseif prev == "--project" or (sub == "show" and vim.startswith(lead, "p-")) then
        return ids(root, { "project", "list" })
    elseif (sub == "show" or prev == "--id") and vim.startswith(lead, "s-") then
        return ids(root, proposals)
    elseif sub == "show" and vim.startswith(lead, "d-") then
        return ids(root, { "draft", "list" })
    elseif sub == "show" and vim.startswith(lead, "a-") then
        return ids(root, { "work", "list" }, "claims")
    elseif first and sub == "proposal" and action ~= "list" and action ~= "process" then
        if action == "send" then return ids(root, { "project", "list" }) end
        return ids(root, proposals, action)
    elseif first and sub == "draft" and action ~= "list" then
        return ids(root, { "draft", "list" })
    elseif first and vim.tbl_contains(claimed, name) then
        return ids(root, { "work", "list", "--mine" }, "claims")
    elseif first and name == "work reopen" then
        return ids(root, { "record", "list", "--status", "closed" })
    elseif first and (name == "work inspect" or name == "work claim") then
        return ids(root, { "work", "list" })
    elseif not flag and (sub == "sync" or vim.tbl_contains(references, prev)
        or (first and vim.tbl_contains(identified, name))
        or (name == "record remove" and prev == "--dry-run")) then
        return ids(root, { "record", "list", "--all" })
    elseif name == "search" and vim.tbl_contains(args, "--similar") then
        return flags["search --similar"]
    elseif name == "record verify" then
        if vim.tbl_contains(args, "--stale") then return flags["record verify --stale"] end
        return n == 2 and vim.list_extend({ "--stale" }, flags[name]) or flags[name]
    elseif name == "proposal accept" then
        return vim.tbl_contains(args, "--into") and { "--preview", "--revision" } or { "--type", "--into" }
    end
    return flags[name] or {}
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
            choices = vim.list_extend({ "--all" }, commands)
        elseif #args == 2 then
            choices = groups[args[2]] or {}
        else
            return {}
        end
    else
        choices = candidates(args, lead, root)
    end
    if vim.startswith(lead, "-") then
        choices = vim.list_extend({}, choices)
        for _, word in ipairs(global) do
            if not vim.tbl_contains(choices, word) then table.insert(choices, word) end
        end
        for short, long in pairs(aliases) do
            if vim.tbl_contains(choices, long) then table.insert(choices, short) end
        end
    end
    return vim.tbl_filter(function(word)
        return vim.startswith(type(word) == "table" and word.word or word, lead)
    end, choices)
end

return M
