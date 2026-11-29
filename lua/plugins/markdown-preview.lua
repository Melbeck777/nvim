-- plugins/markdown-preview.lua
-- ブラウザでのプレビュー（予備）。普段は render-markdown.nvim のバッファ内描画を使う（docs/adr/0003）。
-- 開くときは :MarkdownPreview。<leader>mp は render-markdown 側に譲った。
return {
    "iamcco/markdown-preview.nvim",
    ft = { "markdown", "md", "markdown.mdx", "rmarkdown" },
    cmd = { "MarkdownPreview", "MarkdownPreviewStop", "MarkdownPreviewToggle" },

    init = function()
        vim.g.mkdp_auto_start = 0
        vim.g.mkdp_auto_close = 1
        vim.g.mkdp_refresh_slow = 0
        vim.g.mkdp_command_for_global = 1
        vim.g.mkdp_open_to_the_world = false
        vim.g.mkdp_browser = "" -- 既定ブラウザに任せる
        vim.g.mkdp_port = ""
        vim.g.mkdp_theme = "system"
        vim.g.mkdp_filetypes = { "markdown" }
    end,

    -- yarn install → 失敗したら npm install にフォールバック
    build = function()
        local app = vim.fn.stdpath("data") .. "/lazy/markdown-preview.nvim/app"

        local function run(cmd, args)
            -- コマンドが存在しなければ即失敗扱い（例外を防ぐ）
            if vim.fn.executable(cmd) ~= 1 then
                return false, cmd .. " not found"
            end
            -- vim.system が無い/失敗しても落ちないよう pcall で包む
            local ok, res = pcall(function()
                return vim.system(vim.list_extend({ cmd }, args), { cwd = app }):wait()
            end)
            if not ok then
                return false, tostring(res)
            end
            return res.code == 0, res.stderr or ""
        end

        -- まず yarn、ダメなら npm にフォールバック
        local ok, err = run("yarn", { "install" })
        if not ok then
            ok, err = run("npm", { "install", "--no-audit", "--no-fund" })
        end
        if not ok then
            error("markdown-preview.nvim: dependency install failed:\n" .. err)
        end
    end,

    keys = {
        { "<leader>ms", "<cmd>MarkdownPreviewStop<cr>",   desc = "Markdown Preview Stop",   mode = "n" },
        { "<leader>mt", "<cmd>MarkdownPreviewToggle<cr>", desc = "Markdown Preview Toggle", mode = "n" },
    },
}
