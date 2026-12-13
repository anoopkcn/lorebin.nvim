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
    local ok, response = pcall(vim.json.decode, result.stdout)
    if not ok or type(response) ~= "table" or response.version ~= 1 or type(response.result) ~= "table" then
        error("Unexpected JSON response from lorebin " .. command, 0)
    end
    return response.result
end

local function invoke(root, args, callback, plain, stdin)
    if vim.fn.executable(M.executable) == 0 then
        error("Cannot find executable " .. M.executable .. ". Set lorebin_cmd in setup().", 0)
    end
    local argv = { M.executable }
    local opts = { text = true, stdin = stdin }
    -- Registry lookups need the checkout as cwd. An explicit --root pins project info to it.
    if args[1] == "project" then
        opts.cwd = root
    elseif root then
        vim.list_extend(argv, { "--root", root })
    end
    if not plain then table.insert(argv, "--json") end
    vim.list_extend(argv, args)
    if not callback then
        return decode(vim.system(argv, opts):wait(), args[1], plain)
    end
    vim.system(argv, opts, vim.schedule_wrap(function(result)
        local ok, err = pcall(function() callback(decode(result, args[1], plain)) end)
        if not ok then vim.notify("lorebin: " .. err, vim.log.levels.ERROR) end
    end))
end

--- Return the JSON result or raise the CLI diagnostic. Pass a callback to run
--- asynchronously and report errors in Neovim. Optional stdin supplies Markdown.
function M.run(root, args, callback, stdin)
    return invoke(root, args, callback, false, stdin)
end

--- Return the CLI's formatted report, with the same error handling as run.
function M.report(root, args, callback)
    return invoke(root, args, callback, true)
end

return M
