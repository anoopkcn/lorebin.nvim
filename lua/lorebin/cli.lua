local M = { executable = "lorebin" }

local function decode(result, command, plain)
    -- Doctor returns 2 with a valid list of issues.
    local issues = command == "doctor" and result.code == 2 and result.stdout ~= ""
    local message = vim.trim(result.stderr or "")
    if result.code ~= 0 and not issues then
        error(message ~= "" and message or "lorebin exited with code " .. result.code, 0)
    end
    -- A successful search can skip a checkout, and a save can leave the index stale.
    if message ~= "" then vim.notify("lorebin: " .. message, vim.log.levels.WARN) end
    if plain then return result.stdout end
    return vim.json.decode(result.stdout).result
end

function M.run(root, args, callback, opts)
    opts = opts or {}
    local argv = { M.executable }
    local system_opts = { text = true, stdin = opts.stdin }
    if root then vim.list_extend(argv, { "--root", root }) end
    if not opts.plain then table.insert(argv, "--json") end
    vim.list_extend(argv, args)
    if not callback then
        return decode(vim.system(argv, system_opts):wait(), args[1], opts.plain)
    end
    vim.system(argv, system_opts, vim.schedule_wrap(function(result)
        local ok, err = pcall(function() callback(decode(result, args[1], opts.plain)) end)
        if not ok then vim.notify("lorebin: " .. err, vim.log.levels.ERROR) end
    end))
end

return M
