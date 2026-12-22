if vim.g.loaded_lorebin then return end
vim.g.loaded_lorebin = true

local record = "*/.lorebin/records/*/RECORD.md"

vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
    pattern = record,
    callback = function(event)
        vim.keymap.set("n", "gf", require("lorebin.links").follow, {
            buffer = event.buf,
            desc = "Open a repository link or file under the cursor",
        })
        require("lorebin.project").protect(event.buf)
    end,
})

vim.api.nvim_create_autocmd("BufWritePost", {
    pattern = record,
    callback = function(event)
        require("lorebin.project").sync_record(event.match)
    end,
    desc = "Update the Lorebin index for the saved record",
})

vim.api.nvim_create_user_command("Lorebin", function(opts)
    require("lorebin").command(opts)
end, {
    nargs = "*",
    range = true,
    complete = function(...)
        return require("lorebin").complete(...)
    end,
    desc = "Save, find and update Lorebin memories and tasks",
})
