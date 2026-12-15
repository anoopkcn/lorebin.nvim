if vim.g.loaded_lorebin then return end
vim.g.loaded_lorebin = true

vim.api.nvim_create_autocmd("BufWritePost", {
    pattern = "*/.lorebin/records/*/RECORD.md",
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
    desc = "Create, find and update Lorebin records",
})
