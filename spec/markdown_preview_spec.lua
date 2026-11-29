-- spec/markdown_preview_spec.lua
-- Markdown プレビュー設定（render-markdown.nvim / snacks.nvim image / markdown-preview.nvim）の起動確認。docs/adr/0003, 0004
-- 設定一式（init.lua）を読み込んだ状態で実行する。worktree の設定を試すときは XDG_CONFIG_HOME で差し替える（docs/testRule.md）:
--   nvim --headless "+luafile spec/markdown_preview_spec.lua"

local passed, failed = 0, 0
local function it(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		io.stderr:write("FAIL: " .. name .. "\n  " .. tostring(err) .. "\n")
	end
end

local function eq(actual, expected)
	if not vim.deep_equal(actual, expected) then
		error(("\nexpected: %s\n  actual: %s"):format(vim.inspect(expected), vim.inspect(actual)), 2)
	end
end

local function plugin(name)
	return require("lazy.core.config").plugins[name]
end

local function maparg(lhs)
	return vim.fn.maparg(vim.keycode(lhs), "n", false, true)
end

-- Markdown ファイルを開いて ft で遅延読み込みされるプラグインを読ませる
local md = vim.fn.tempname() .. ".md"
vim.fn.writefile({ "# t", "", "| a | b |", "| --- | --- |", "| 1 | 2 |", "", "![img](assets/x.png)" }, md)
vim.cmd.edit(md)
vim.wait(1000, function()
	return plugin("render-markdown.nvim")._.loaded ~= nil
end)

it("Markdown を開くと render-markdown.nvim が読み込まれる", function()
	assert(plugin("render-markdown.nvim")._.loaded, "render-markdown.nvim が未読み込み")
	eq(vim.fn.exists(":RenderMarkdown"), 2)
end)

it("<leader>mp は Markdown バッファで render-markdown の切り替えになる", function()
	local m = maparg("<leader>mp")
	eq(m.buffer, 1)
	eq(m.rhs:lower(), "<cmd>rendermarkdown toggle<cr>")
end)

it("<leader>mw で wrap が切り替わる", function()
	vim.wo.wrap = true
	local m = maparg("<leader>mw")
	eq(m.buffer, 1)
	m.callback()
	eq(vim.wo.wrap, false)
	m.callback()
	eq(vim.wo.wrap, true)
end)

it("wrap は既定 ON のまま", function()
	vim.cmd.new()
	eq(vim.wo.wrap, true)
	vim.cmd.close()
end)

it("markdown-preview.nvim（ブラウザ）は残り、<leader>mp は持たない", function()
	assert(plugin("markdown-preview.nvim"), "markdown-preview.nvim が spec から消えている")
	eq(vim.fn.exists(":MarkdownPreview"), 2)
	for _, k in ipairs(plugin("markdown-preview.nvim").keys or {}) do
		assert(k[1] ~= "<leader>mp", "markdown-preview.nvim に <leader>mp が残っている")
	end
	local ms = maparg("<leader>ms")
	eq(ms.rhs ~= nil, true)
end)

it("snacks.nvim の image が有効で、Markdown は浮動ウィンドウ表示", function()
	assert(plugin("snacks.nvim")._.loaded, "snacks.nvim が未読み込み")
	local cfg = Snacks.config.get("image", {})
	eq(cfg.enabled, true)
	eq(cfg.doc.enabled, true)
	eq(cfg.doc.inline, false)
	eq(cfg.doc.float, true)
end)

vim.fn.delete(md)
print(("%d passed, %d failed"):format(passed, failed))
vim.cmd(failed == 0 and "qa!" or "cq!")
