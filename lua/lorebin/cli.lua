local M = { executable = "lorebin" }

local function decode(result, args, plain)
    local command = table.concat(args, " ", 1, math.min(2, #args))
    local issues = result.code == 2 and (args[1] == "doctor" or command == "record remove")
        or result.code == 4 and args[1] == "skill"
    local check = result.code == 4 and (args[1] == "remember" or command == "work add")
    local message = vim.trim(result.stderr or "")
    if result.code ~= 0 and (result.stdout == "" or not (issues or check)) then
        error(message ~= "" and message or "lorebin exited with code " .. result.code, 0)
    end
    if message ~= "" then vim.notify("lorebin: " .. message, vim.log.levels.WARN) end
    if plain then return result.stdout end
    local response = vim.json.decode(result.stdout)
    if type(response) ~= "table" or response.version ~= 1 or response.result == nil then
        error("Unsupported Lorebin JSON response. Check the CLI version.", 0)
    end
    if check and not response.result.duplicates then error("Lorebin reported a conflict.", 0) end
    return response.result, result.stdout, response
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
