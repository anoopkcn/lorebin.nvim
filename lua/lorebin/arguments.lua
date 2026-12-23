local cli = require("lorebin.cli")
local project = require("lorebin.project")
local M = {}

local commands = { "add", "list", "show", "timeline", "edit", "link", "unlink", "remove", "recall", "accept",
    "dismiss", "review", "draft", "claim", "report", "finish", "reopen", "resolve", "project", "policy", "sync",
    "doctor", "query", "skill", "serve", "completion" }
local global = { "--root", "--json", "--help", "--agent", "--request-id" }
local aliases = { ["-a"] = "--append", ["-b"] = "--brief", ["-f"] = "--file",
    ["-h"] = "--help", ["-m"] = "--message", ["-n"] = "--limit", ["-r"] = "--reverse", ["-t"] = "--type",
    ["-v"] = "--version" }
local verbs = { "extends", "mandates", "assumes", "governs", "implements", "requires", "tests", "produces",
    "informs", "guides", "qualifies", "explains", "assesses", "prompts", "supports", "revisits", "source",
    "supersedes", "based-on", "constrained-by", "contradicts", "derived-from" }
local types = { "task", "note", "fact", "rule" }
local actions = {
    show = { "--references", "--history", "--evidence", "--explain", "--impact" },
    timeline = { "--verify", "--plan", "--start", "--complete", "--cancel" },
    accept = { "--automatic", "--preview" },
    dismiss = { "--withdraw" },
    review = { "--request", "--reply", "--diff", "--staged", "--commit" },
    draft = { "--submit", "--discard" },
    claim = { "--renew", "--release" },
    project = { "--init", "--status", "--list", "--discover", "--prefer", "--forget", "--connections",
        "--connect", "--disconnect", "--scope", "--join", "--leave", "--upgrade", "--fork" },
}
local body = { "--message", "--stdin", "--edit" }
local versions = { "--tool", "--dependency" }
local verification = { "--verified", "--tool", "--dependency", "--input" }
local flags = {
    add = { "--type", "--review", "--require-check", "--next", "--unit", "--producer", "--run", "--event",
        "--data", "--command", "--metric", "--evidence", "--rationale", "--tag", "--file", "--check", "--subject",
        "--context", "--scope", "--recheck", "--draft", "--slug", "--inbox", "--to", "--resubmit", "--link",
        "--source", "--based-on", "--derived-from", "--constrained-by", "--contradicts", "--supersedes",
        "--extends", "--requires", "--origin" },
    list = { "--inbox", "--outbox", "--records", "--all", "--ready", "--mine", "--blocked", "--needs-me",
        "--context", "--drafts", "--status", "--type", "--tag", "--file", "--limit", "--updated", "--reverse" },
    show = { "--brief", "--full", "--handoff", "--revision", "--format", "--relation", "--depth", "--limit",
        "--context" },
    timeline = { "--input", "--changed", "--closed", "--due", "--context", "--outcome", "--note", "--data",
        "--revision" },
    edit = { "--slug", "--remove-slug", "--add-tag", "--remove-tag", "--draft", "--title", "--revision",
        "--append", "--replace", "--message", "--stdin", "--clear", "--subject", "--remove-subject", "--context",
        "--remove-context", "--data", "--remove-data", "--command", "--remove-command", "--add-file",
        "--remove-file" },
    link = { "--dry-run", "--revision" },
    unlink = { "--dry-run", "--revision" },
    remove = { "--dry-run", "--revision" },
    recall = { "--similar", "--broad", "--brief", "--titles", "--full", "--file", "--line", "--subject",
        "--type", "--status", "--tag", "--local", "--connected", "--depth", "--project", "--global", "--limit",
        "--max-bytes", "--context", "--producer", "--run", "--metric", "--event", "--from", "--to" },
    ["recall --similar"] = { "--id", "--file", "--type", "--limit", "--local", "--worktrees", "--connected",
        "--project", "--global" },
    accept = { "--type", "--revision", "--into" },
    ["accept --into"] = { "--preview", "--revision" },
    ["accept --automatic"] = { "--dry-run" },
    dismiss = { "--message" },
    review = { "--message", "--stdin", "--revision", "--section", "--reviewer", "--limit", "--max-bytes" },
    draft = { "--inbox" },
    claim = { "--review", "--tag", "--lease", "--reason" },
    report = { "--title", "--subject", "--context", "--data", "--command", "--metric", "--unit", "--check" },
    finish = { "--commit", "--revision" },
    reopen = { "--revision" },
    resolve = { "--context" },
    project = {},
    policy = { "--acceptance", "--from", "--type", "--require", "--checks", "--offline", "--grant", "--role",
        "--revoke" },
    doctor = { "--advice", "--stale" },
    ["doctor --stale"] = { "--since", "--limit", "--tool", "--dependency" },
    query = { "--stdin" },
    skill = { "--setup", "--status", "--remove", "--hook", "--agent", "--project", "--no-hook", "--dry-run",
        "--force" },
    serve = { "--listen", "--restore" },
    completion = {},
}
for name, shared in pairs({
    add = { body, verification },
    edit = { verification },
    report = { body },
    finish = { body, verification },
    list = { versions },
    show = { versions },
    timeline = { versions },
    recall = { versions },
    review = { versions },
    resolve = { versions },
}) do
    for _, list in ipairs(shared) do vim.list_extend(flags[name], list) end
end
for name, list in pairs(actions) do vim.list_extend(flags[name], list) end

local references = { "--id", "--into", "--link", "--source", "--based-on", "--derived-from", "--constrained-by",
    "--contradicts", "--supersedes", "--extends", "--requires", "--closed", "--note" }
local paths = { "--file", "--add-file", "--remove-file", "--input", "--line" }
local switches = { "--all", "--reverse", "--local", "--worktrees", "--connected", "--global", "--resubmit",
    "--check", "--draft", "--inbox", "--outbox", "--records", "--drafts", "--require-check", "--ready", "--mine",
    "--blocked", "--needs-me", "--updated", "--brief", "--titles", "--full", "--broad", "--handoff", "--similar",
    "--stale", "--advice", "--review", "--remove-slug", "--remove-subject", "--remove-data", "--remove-command",
    "--dry-run", "--stdin", "--edit", "--restore" }
local valued = { "--plan", "--start", "--complete", "--cancel", "--commit" }
for _, list in pairs(actions) do
    for _, flag in ipairs(list) do
        if not vim.tbl_contains(valued, flag) then table.insert(switches, flag) end
    end
end
local overloaded = {
    add = { "--review", "--evidence", "--scope" },
    report = { "--check" },
}
local values = {
    ["--verified"] = { "now" },
    ["--format"] = { "markdown" },
    ["--relation"] = vim.list_extend({ "origin" }, verbs),
    ["--outcome"] = { "succeeded", "failed" },
    ["--plan"] = { "verify" },
    ["--role"] = { "reader", "worker", "editor", "owner" },
    ["--require"] = { "none", "metric", "command", "subject" },
    ["--acceptance"] = { "manual", "automatic", "disabled" },
    ["--checks"] = { "optional", "required" },
    ["--commit"] = { "HEAD" },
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
    local i = 2
    local literal = false
    while i <= #args do
        local word = args[i]
        if literal or not vim.startswith(word, "-") then
            table.insert(request.values, word)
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
    local args, root, json, help = globals(tokenize(opts.args))
    local sub = args[1]
    local request = { args = args, root = root, json = json, sub = sub, options = {}, values = {} }
    if not sub or help or sub == "--version" or sub == "skill" or sub == "completion" then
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
    open = function(item) return item.group == "tasks" end,
    closed = function(item) return item.group == "records" and item.type == "task" end,
    submitted = function(item) return item.group == "tasks" and item.status == "submitted" end,
    draft = function(item) return item.group == "drafts" end,
    suggestion = function(item) return item.group == "suggestions" end,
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

local function projects()
    local ok, result = pcall(cli.run, nil, { "project", "--list" })
    return choose(ok and result)
end

local function claims(root, ...)
    local args = { "list", ... }
    local ok, _, _, response = pcall(function() return cli.run(root or project.locate(), args) end)
    return choose(ok and response.attempts)
end

local function ids(root, ...)
    local ok, overview = pcall(function() return cli.run(root or project.locate(), { "list", "--all" }) end)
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

local function identified(args, lead, root)
    local sub, prev = args[1], args[#args]
    local function has(flag) return vim.tbl_contains(args, flag) end
    if (prev == "--project" and sub ~= "skill") or prev == "--to" or prev == "--connect" or prev == "--disconnect"
        or (sub == "show" and vim.startswith(lead, "p-")) then
        return projects()
    elseif vim.tbl_contains(references, prev) or sub == "sync" then
        if prev == "--id" and vim.startswith(lead, "s-") then return ids(root, "suggestion") end
        return ids(root, "record")
    elseif #args > 1 and not is_switch(sub, prev) then
        if #args > 3 or (sub ~= "link" and sub ~= "unlink") then return {} end
        return vim.list_extend(#args == 2 and vim.list_slice(verbs) or {}, ids(root, "record"))
    elseif sub == "show" and vim.startswith(lead, "a-") then
        return claims(root, "--type", "task")
    elseif sub == "report" or sub == "finish" or (sub == "claim" and (has("--renew") or has("--release"))) then
        return claims(root, "--mine")
    elseif sub == "claim" then
        return ids(root, "open")
    elseif sub == "reopen" then
        return ids(root, "closed")
    elseif sub == "draft" then
        return ids(root, "draft")
    elseif sub == "accept" then
        return ids(root, "received", "interrupted", "submitted")
    elseif sub == "dismiss" then
        return ids(root, has("--withdraw") and "sent" or "received")
    elseif sub == "review" then
        if has("--reply") then return ids(root, "sent") end
        return has("--request") and ids(root, "received", "submitted") or ids(root, "received")
    elseif sub == "show" or sub == "edit" then
        if vim.startswith(lead, "s-") then return ids(root, sub == "edit" and "received" or "suggestion") end
        return ids(root, vim.startswith(lead, "d-") and "draft" or "record")
    elseif vim.tbl_contains({ "link", "unlink", "remove", "timeline" }, sub) then
        return ids(root, "record")
    end
    return {}
end

local function candidates(args, lead, root)
    local sub, prev = args[1], args[#args]
    if not sub then return vim.list_extend({ "--version" }, commands) end
    local function has(flag) return vim.tbl_contains(args, flag) end
    if values[prev] then
        return values[prev]
    elseif sub == "completion" and #args == 1 and not vim.startswith(lead, "-") then
        return { "bash", "zsh", "fish" }
    elseif prev == "--type" then
        return sub == "policy" and { "task", "note" } or types
    elseif prev == "--status" and sub ~= "project" and sub ~= "skill" then
        return sub == "list" and { "pending", "accepting", "accepted", "dismissed", "withdrawn" }
            or { "open", "closed" }
    elseif prev == "--agent" then
        return sub == "skill" and { "codex", "claude", "pi", "antigravity", "opencode" } or {}
    elseif prev == "--check" and sub == "report" then
        return { "passed", "failed" }
    elseif prev == "--review" and sub == "add" then
        return { "human", "independent", "both" }
    elseif prev == "--scope" and sub == "project" then
        return { "local", "connected" }
    elseif vim.tbl_contains(paths, prev) then
        return { "%" }
    elseif not vim.startswith(lead, "-") then
        local found = identified(args, lead, root)
        if #found > 0 or lead ~= "" then return found end
    end
    for _, variant in ipairs({ "--similar", "--stale", "--into", "--automatic" }) do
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
    local ok, args, root = pcall(globals, words)
    if not ok then return {} end
    local choices = candidates(args, lead, root)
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

M.commands, M.aliases = commands, aliases

return M
