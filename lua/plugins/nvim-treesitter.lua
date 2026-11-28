return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      -- ★ install() にはパーサ名のリストを直接渡す
      require("nvim-treesitter").install({
        "lua", "vim", "vimdoc", "query",
        "markdown", "markdown_inline"
      })

      -- ★ highlight は自前でON（旧 highlight={enable=true} の代替）
      vim.api.nvim_create_autocmd("FileType", {
        callback = function(args)
          local ft = vim.bo[args.buf].filetype
          local lang = vim.treesitter.language.get_lang(ft)
          if not lang then return end
          pcall(vim.treesitter.start, args.buf, lang)
        end,
      })
    end,
  },
}
