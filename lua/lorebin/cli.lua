local M = { executable = "lorebin" }
local host_errors = { "Offline", "AccessDenied", "HostVersion", "InvalidResponse", "GenerationChanged",
    "RefreshRequired" }

local function diagnostic(stderr)
    local message = vim.trim(stderr or "")
    if vim.startswith(message, "{") then
        local ok, response = pcall(vim.json.decode, message)
        if ok and type(response.error) == "table" and type(response.error.message) == "string" then
            local err = response.error
            local text = err.message:gsub("^lorebin: ", "")
            if text == err.code and type(err.recovery) == "string" then return text .. ". " .. err.recovery end
            return text
        end
    end
    return (message:gsub("^lorebin: ", ""))
end

local function decode(result, args, plain)
    local issues = result.code == 2 and (args[1] == "doctor" or args[1] == "remove")
        or result.code == 4 and args[1] == "skill"
    local duplicate = result.code == 4 and args[1] == "add"
    local message = diagnostic(result.stderr)
    if result.code ~= 0 and (result.stdout == "" or not (issues or duplicate)) then
        error(message ~= "" and message or "lorebin exited with code " .. result.code, 0)
    end
    if message ~= "" and not (issues or duplicate) then vim.notify("lorebin: " .. message, vim.log.levels.WARN) end
    if plain then return result.stdout end
    local response = vim.json.decode(result.stdout)
    if type(response) ~= "table" or response.version ~= 4 or response.result == nil then
        error("Expected Lorebin JSON version 4. Check the CLI version.", 0)
    end
    if duplicate and not response.result.duplicates then error("Lorebin reported a conflict.", 0) end
    return response.result, result.stdout, response
end

function M.read_only()
    return vim.env.LOREBIN_READ_ONLY ~= nil and vim.env.LOREBIN_READ_ONLY ~= "0"
end

function M.joined(root)
    local argv = { M.executable, "--root", root, "--json", "--read-only", "project", "--status" }
    local started, process = pcall(vim.system, argv, { text = true, timeout = 3000 })
    if not started then return false end
    local result = process:wait()
    if result.code == 124 then return true end
    local ok, response = pcall(vim.json.decode, result.code == 0 and result.stdout or result.stderr)
    if not ok then return false end
    if response.error then return vim.tbl_contains(host_errors, response.error.code) end
    return response.result.mode == "joined"
end

function M.lookup(request, args)
    if request.read_only then table.insert(args, 2, "--read-only") end
    return M.run(request.root, args)
end

function M.run(root, args, callback, opts)
    opts = opts or {}
    local argv = { M.executable }
    local system_opts = { text = true, stdin = opts.stdin }
    if root then vim.list_extend(argv, { "--root", root }) end
    if not opts.plain then table.insert(argv, "--json") end
    vim.list_extend(argv, args)
    if not callback then
        return decode(vim.system(argv, system_opts):wait(), args, opts.plain)
    end
    vim.system(argv, system_opts, vim.schedule_wrap(function(result)
        local ok, err = pcall(function() callback(decode(result, args, opts.plain)) end)
        if not ok then vim.notify("lorebin: " .. err, vim.log.levels.ERROR) end
    end))
end

return M
