local cli = require("lorebin.cli")
local project = require("lorebin.project")
local M = {}

local commands = { "add", "list", "show", "tree", "context", "timeline", "edit", "remove", "recall", "accept",
    "dismiss", "review", "claim", "finish", "reopen", "resolve", "project", "policy", "sync",
    "doctor", "query", "skill", "serve", "completion", "help" }
local global = { "--root", "--json", "--help", "--read-only", "--agent", "--request-id" }
local aliases = { ["-a"] = "--append", ["-b"] = "--brief", ["-f"] = "--file",
    ["-h"] = "--help", ["-m"] = "--message", ["-n"] = "--limit", ["-r"] = "--reverse", ["-t"] = "--type",
    ["-v"] = "--version" }
local verbs = { "extends", "mandates", "assumes", "governs", "implements", "requires", "tests", "produces",
    "informs", "guides", "qualifies", "explains", "assesses", "prompts", "supports", "revisits", "source",
    "based-on", "derived-from" }
local links = { "--source", "--based-on", "--derived-from", "--extends", "--requires",
    "--constraint", "--contradicts", "--supersedes" }
local clear_properties = { "--remove-constraint", "--remove-contradicts", "--remove-supersedes" }
local types = { "task", "note", "fact", "rule" }
local actions = {
    show = { "--references", "--history", "--evidence" },
    timeline = { "--verify", "--plan", "--start", "--complete", "--cancel", "--assess", "--withdraw",
        "--hold", "--release" },
    accept = { "--automatic", "--preview" },
    dismiss = { "--withdraw" },
    review = { "--request", "--reply", "--diff", "--staged", "--commit" },
    claim = { "--renew", "--release" },
    project = { "--init", "--status", "--list", "--discover", "--prefer", "--forget", "--connections",
        "--connect", "--disconnect", "--scope", "--join", "--leave", "--fork", "--prune" },
}
local body = { "--message", "--stdin", "--edit" }
local versions = { "--tool", "--dependency" }
local verification = { "--verified", "--tool", "--dependency", "--input" }
local flags = {
    add = { "--type", "--claim", "--check", "--revision", "--review", "--require-check", "--next", "--unit",
        "--producer", "--run", "--event", "--data", "--command", "--metric", "--evidence", "--rationale",
        "--tag", "--file", "--unique", "--subject", "--context", "--scope", "--recheck", "--draft", "--publish",
        "--slug", "--inbox", "--to", "--resubmit", "--link", "--origin" },
    list = { "--inbox", "--outbox", "--records", "--all", "--ready", "--mine", "--blocked", "--needs-me",
        "--context", "--drafts", "--status", "--type", "--tag", "--file", "--limit", "--updated", "--reverse" },
    show = { "--brief", "--full", "--revision", "--format" },
    ["show --evidence"] = versions,
    tree = { "--all", "--type", "--brief", "--follow", "--leads", "--relation", "--depth", "--limit", "--context" },
    context = { "--file", "--context", "--all" },
    timeline = { "--input", "--changed", "--closed", "--due", "--context", "--outcome", "--note", "--data",
        "--revision", "--assessment", "--fallback", "--reason" },
    edit = { "--slug", "--remove-slug", "--add-tag", "--remove-tag", "--draft", "--publish", "--title",
        "--revision", "--append", "--replace", "--message", "--stdin", "--clear", "--subject", "--remove-subject",
        "--context", "--remove-context", "--data", "--remove-data", "--command", "--remove-command", "--add-file",
        "--remove-file", "--link", "--unlink", "--dry-run" },
    ["edit --link"] = { "--unlink", "--relation", "--dry-run", "--revision" },
    remove = { "--dry-run", "--revision" },
    recall = { "--similar", "--expand", "--broad", "--brief", "--titles", "--full", "--file", "--line", "--subject",
        "--type", "--status", "--tag", "--local", "--connected", "--depth", "--project", "--global", "--limit",
        "--max-bytes", "--context", "--producer", "--run", "--metric", "--event", "--from", "--to" },
    ["recall --similar"] = { "--id", "--file", "--type", "--limit", "--local", "--worktrees", "--connected",
        "--project", "--global" },
    accept = { "--type", "--revision", "--into" },
    ["accept --into"] = { "--preview", "--revision" },
    ["accept --automatic"] = { "--dry-run" },
    dismiss = { "--message" },
    review = { "--message", "--stdin", "--revision", "--section", "--reviewer", "--limit", "--max-bytes" },
    claim = { "--review", "--tag", "--lease", "--reason", "--revision" },
    finish = { "--commit", "--revision", "--result" },
    reopen = { "--revision" },
    resolve = { "--context" },
    project = { "--message", "--slug", "--remove-slug", "--dry-run" },
    policy = { "--acceptance", "--from", "--type", "--require", "--checks", "--offline", "--grant", "--role",
        "--revoke" },
    sync = { "--upgrade", "--dry-run" },
    doctor = { "--all", "--since", "--limit" },
    query = { "--stdin" },
    skill = { "--setup", "--status", "--remove", "--hook", "--agent", "--project", "--no-hook", "--dry-run" },
    serve = { "--listen", "--restore" },
    completion = { "--line" },
}
for name, shared in pairs({
    add = { body, links, verification },
    edit = { verification },
    ["edit --link"] = { links, clear_properties },
    finish = { body, verification },
    list = { versions },
    tree = { versions },
    timeline = { versions },
    recall = { versions },
    review = { versions },
    resolve = { versions },
    doctor = { versions },
}) do
    for _, list in ipairs(shared) do vim.list_extend(flags[name], list) end
end
for name, list in pairs(actions) do vim.list_extend(flags[name], list) end

local references = { "--id", "--into", "--link", "--unlink", "--closed", "--note" }
vim.list_extend(references, links)
vim.list_extend(references, clear_properties)
local paths = { "--file", "--add-file", "--remove-file", "--input", "--line" }
local switches = { "--all", "--reverse", "--local", "--worktrees", "--connected", "--global", "--resubmit",
    "--unique", "--draft", "--publish", "--inbox", "--outbox", "--records", "--drafts", "--require-check", "--ready",
    "--mine", "--blocked", "--needs-me", "--updated", "--brief", "--titles", "--full", "--broad", "--similar",
    "--expand", "--upgrade", "--review", "--remove-slug", "--remove-subject", "--remove-data", "--remove-command",
    "--dry-run", "--stdin", "--edit", "--restore" }
local valued = { "--plan", "--start", "--complete", "--cancel", "--commit", "--assess" }
for _, list in pairs(actions) do
    for _, flag in ipairs(list) do
        if not vim.tbl_contains(valued, flag) then table.insert(switches, flag) end
    end
end
local overloaded = {
    add = { "--review", "--evidence", "--scope" },
    timeline = { "--release" },
    list = { "--status" },
    recall = { "--status" },
}
local statuses = { "pending", "accepting", "accepted", "dismissed", "withdrawn" }
local values = {
    ["--verified"] = { "now" },
    ["--format"] = { "markdown" },
    ["--relation"] = vim.list_extend({ "origin" }, verbs),
    ["--follow"] = { "reasons", "effects" },
    ["--assess"] = { "consistent", "contrary", "inconclusive" },
    ["--check"] = { "passed", "failed" },
    ["--result"] = { "completed", "cancelled" },
    ["--outcome"] = { "succeeded", "failed" },
    ["--plan"] = { "verify" },
    ["--role"] = { "reader", "worker", "editor", "owner" },
    ["--require"] = { "none", "metric", "command", "subject" },
    ["--acceptance"] = { "manual", "automatic", "disabled" },
    ["--checks"] = { "optional", "required" },
    ["--commit"] = { "HEAD" },
    ["--listen"] = { "unix" },
    ["--join"] = { "unix:" },
}

local function is_switch(sub, word)
    return vim.tbl_contains(switches, word) and not vim.tbl_contains(overloaded[sub] or {}, word)
end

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
    local args, root, json, help, read_only = {}, nil, false, false, false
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
        elseif word == "--read-only" then
            if read_only then error("Supply --read-only only once.", 0) end
            read_only = true
        elseif word ~= "--quiet" then
            word = aliases[word] or word
            if word == "--help" then help = true end
            literal = word == "--"
            table.insert(args, word)
        end
        i = i + 1
    end
    if args[1] == "ls" then args[1] = "list" end
    return { args = args, sub = args[1], root = root, json = json, help = help, read_only = read_only }
end

local function parse_options(request, path)
    local args, options = request.args, request.options
    local i = 2
    local literal = false
    while i <= #args do
        local word = args[i]
        if literal or not vim.startswith(word, "-") then
            table.insert(request.values, word)
            if request.sub == "add" and not literal and vim.startswith(word, "d-") then
                request.publish = true
            end
        elseif word == "--" then
            literal = true
        elseif is_switch(request.sub, word) then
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

local function has_any(list, words)
    return vim.iter(list):any(function(word) return vim.tbl_contains(words, word) end)
end

function M.command(opts)
    local request = globals(tokenize(opts.args))
    local args, root, sub = request.args, request.root, request.sub or "tree"
    args[1], request.sub = sub, sub
    request.options, request.values = {}, {}
    if request.help or sub == "--version" or sub == "help" or sub == "skill" or sub == "completion" then
        request.report = true
        return request
    end
    if not vim.tbl_contains(commands, sub) then error("Unknown command. Run :Lorebin --help.", 0) end
    local path
    if sub == "project" and has_any({ "--init", "--join" }, args) then
        request.root = root or vim.fn.getcwd()
    elseif sub ~= "project" or not has_any({ "--list", "--discover", "--forget", "--prefer" }, args) then
        request.root, path = project.locate(sub == "recall" or sub == "show", root)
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

local selectors = {
    record = function(item) return item.group == "tasks" or item.group == "records" end,
    rule = function(item) return item.group == "records" and item.type == "rule" end,
    open = function(item) return item.group == "tasks" end,
    closed = function(item) return item.group == "records" and item.type == "task" end,
    submitted = function(item) return item.group == "tasks" and item.status == "submitted" end,
    draft = function(item) return item.group == "drafts" end,
    received = function(item)
        return item.group == "suggestions" and item.direction == "received" and item.status == "pending"
    end,
    interrupted = function(item)
        return item.group == "suggestions" and item.direction == "received" and item.status == "accepting"
    end,
    sent = function(item)
        return item.group == "suggestions" and item.direction == "sent" and item.status == "pending"
    end,
}

local function choose(result)
    local choices, seen = {}, {}
    for _, item in ipairs(type(result) == "table" and result or {}) do
        if not seen[item.id] then
            seen[item.id] = true
            choices[#choices + 1] = { word = item.id, menu = item.title or item.path or item.task }
        end
    end
    return choices
end

local function projects(request)
    local ok, result = pcall(cli.lookup, { read_only = request.read_only }, { "project", "--list" })
    return choose(ok and result)
end

local function listing(request, ...)
    request.root = request.root or project.locate()
    return cli.lookup(request, { "list", ... })
end

local function claims(request, ...)
    local ok, _, _, response = pcall(listing, request, ...)
    return choose(ok and response.claims)
end

local function ids(request, ...)
    local ok, overview = pcall(listing, request, "--all")
    if not ok then return {} end
    local found = {}
    for _, group in ipairs({ "tasks", "records", "suggestions", "drafts" }) do
        for _, item in ipairs(overview[group]) do
            item.group = group
            for _, kind in ipairs({ ... }) do
                if selectors[kind](item) then found[#found + 1] = item end
            end
        end
    end
    return choose(found)
end

local function suggestions(request)
    local filters = {}
    for _, status in ipairs(statuses) do vim.list_extend(filters, { "--status", status }) end
    local ok, result = pcall(listing, request, unpack(filters))
    return choose(ok and result)
end

local function identified(request, lead)
    local args, sub = request.args, request.sub
    local prev = args[#args]
    local function has(flag) return vim.tbl_contains(args, flag) end
    if (prev == "--project" and sub ~= "skill") or prev == "--to" or prev == "--connect" or prev == "--disconnect"
        or (sub == "show" and vim.startswith(lead, "p-")) then
        return projects(request)
    elseif sub == "sync" or vim.tbl_contains(references, prev) then
        if prev == "--id" and vim.startswith(lead, "s-") then return suggestions(request) end
        return ids(request, "record")
    elseif prev == "--fallback" then
        return vim.list_extend({ "block" }, ids(request, "rule"))
    elseif prev == "--claim" then
        return claims(request, "--mine")
    elseif #args > 1 and not is_switch(sub, prev) then
        return {}
    elseif sub == "show" and lead:match("^[ca]%-") then
        return claims(request, "--type", "task")
    elseif sub == "finish" or (sub == "claim" and (lead:match("^[ca]%-") or has("--renew") or has("--release"))) then
        return claims(request, "--mine")
    elseif sub == "claim" then
        return ids(request, "open")
    elseif sub == "reopen" then
        return ids(request, "closed")
    elseif sub == "add" then
        return ids(request, "draft")
    elseif sub == "accept" then
        return ids(request, "received", "interrupted", "submitted")
    elseif sub == "dismiss" then
        return ids(request, has("--withdraw") and "sent" or "received")
    elseif sub == "review" then
        if has("--reply") then return ids(request, "sent") end
        return has("--request") and ids(request, "received", "submitted") or ids(request, "received")
    elseif sub == "show" or sub == "edit" or sub == "remove" then
        if sub ~= "remove" and vim.startswith(lead, "s-") then
            return sub == "edit" and ids(request, "received") or suggestions(request)
        end
        return ids(request, vim.startswith(lead, "d-") and "draft" or "record")
    elseif sub == "context" and vim.startswith(lead, "s-") then
        return suggestions(request)
    elseif sub == "timeline" or sub == "tree" or sub == "context" then
        return ids(request, "record")
    end
    return {}
end

local function candidates(request, lead)
    local args = request.args
    local sub, prev = args[1], args[#args]
    if not sub then return vim.list_extend({ "--version" }, commands) end
    local function has(flag) return vim.tbl_contains(args, flag) end
    if values[prev] then
        return values[prev]
    elseif sub == "help" and #args == 1 and not vim.startswith(lead, "-") then
        return commands
    elseif sub == "completion" and #args == 1 and not vim.startswith(lead, "-") then
        return { "bash", "zsh", "fish" }
    elseif prev == "--type" then
        return sub == "policy" and { "task", "note" } or sub == "tree" and { "task" } or types
    elseif prev == "--status" and sub ~= "project" and sub ~= "skill" then
        return sub == "list" and statuses or { "open", "closed" }
    elseif sub == "completion" and prev == "--line" then
        return {}
    elseif prev == "--agent" then
        return sub == "skill" and { "codex", "claude", "pi", "antigravity", "opencode" } or {}
    elseif prev == "--review" and sub == "add" then
        return { "human", "independent", "both" }
    elseif prev == "--scope" and sub == "project" then
        return { "local", "connected" }
    elseif vim.tbl_contains(paths, prev) then
        return { "%" }
    elseif not vim.startswith(lead, "-") then
        local found = identified(request, lead)
        if #found > 0 or lead ~= "" then return found end
    end
    if sub == "edit" and #args > 1 then
        if prev == "--link" then return flags["edit --link"] end
        local choices = vim.list_extend(vim.list_slice(flags.edit), links)
        vim.list_extend(choices, clear_properties)
        if has("--unlink") then table.insert(choices, "--relation") end
        return choices
    end
    if sub == "remove" and project.is_draft(prev) then return {} end
    for _, variant in ipairs({ "--similar", "--into", "--automatic", "--evidence" }) do
        local name = sub .. " " .. variant
        if flags[name] and has(variant) then return flags[name] end
    end
    return flags[sub] or {}
end

function M.complete(lead, line, pos)
    local text = line:sub(1, pos - #lead):gsub("^.-Lorebin%s*", "")
    local words = tokenize(text, true)
    if vim.tbl_contains(words, "--") then return {} end
    if words[#words] == "--root" then return vim.fn.getcompletion(lead, "dir") end
    local ok, request = pcall(globals, words)
    if not ok then return {} end
    local choices = candidates(request, lead)
    if vim.startswith(lead, "-") then
        choices = vim.list_extend({}, choices)
        for _, word in ipairs(global) do
            if not (request.sub == "skill" and word == "--request-id") and not vim.tbl_contains(choices, word) then
                table.insert(choices, word)
            end
        end
        for short, long in pairs(aliases) do
            if vim.tbl_contains(choices, long) then table.insert(choices, short) end
        end
    end
    return vim.tbl_filter(function(word)
        return vim.startswith(type(word) == "table" and word.word or word, lead)
    end, choices)
end

M.commands, M.aliases = commands, aliases

return M
