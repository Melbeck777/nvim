-- spec/table_cell_wrap_spec.lua
-- ウィンドウより広い Markdown の表がセルの中で折り返して描画されることの確認（render-markdown.nvim の pipe_table.wrap）。docs/adr/0011
-- 設定一式（init.lua）を読み込んだ状態で実行する。worktree の設定を試すときは XDG_CONFIG_HOME で差し替える（docs/testRule.md）:
--   nvim --headless "+luafile spec/table_cell_wrap_spec.lua"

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

local ns = vim.api.nvim_create_namespace("render-markdown.nvim")

local function marks(buf)
	return vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })
end

-- virtual lines を「付いている行（0 始まり）→ 行の文字列の一覧」で返す
local function virt_lines(buf)
	local rows = {}
	for _, m in ipairs(marks(buf)) do
		for _, chunks in ipairs(m[4].virt_lines or {}) do
			local text = ""
			for _, c in ipairs(chunks) do
				text = text .. c[1]
			end
			rows[m[2]] = rows[m[2]] or {}
			table.insert(rows[m[2]], text)
		end
	end
	return rows
end

-- conceal_lines で隠された行（0 始まり）
local function concealed(buf)
	local rows = {}
	for _, m in ipairs(marks(buf)) do
		if m[4].conceal_lines then
			rows[m[2]] = true
		end
	end
	return rows
end

-- 0 始まりで 2〜5 行目が表。5 行目（2 つ目の本文行）だけがウィンドウ幅（40）を超える
local lines = {
	"BEFORE",
	"",
	"| Name | Description |",
	"| --- | --- |",
	"| a | short |",
	"| b | Another very long description which should wrap into several lines neatly. |",
	"",
	"AFTER",
}

vim.o.columns = 40
vim.o.lines = 40

local md = vim.fn.tempname() .. ".md"
vim.fn.writefile(lines, md)
vim.cmd.edit(md)
local buf = vim.api.nvim_get_current_buf()
vim.wait(1000, function()
	return plugin("render-markdown.nvim")._.loaded ~= nil
end)
-- カーソル行は生のテキストに戻る（anti_conceal）ので、表の外に置く
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.opt_local.number = false
vim.opt_local.relativenumber = false
vim.opt_local.signcolumn = "no"
vim.opt_local.foldcolumn = "0"
vim.opt_local.wrap = true
vim.cmd("doautocmd CursorMoved")
-- 描画（デバウンスあり）が終わるまで待つ
vim.wait(2000, function()
	return concealed(buf)[5] ~= nil
end, 20)

it("設定で pipe_table.wrap が有効・grid は無効", function()
	local cfg = require("render-markdown.state").get(buf).pipe_table
	eq(cfg.wrap, true)
	eq(cfg.grid, false)
end)

it("幅を超える本文行は元の行を隠し、セル内で折り返した複数行を次の行の上に描く", function()
	eq(concealed(buf)[5], true)
	local vl = virt_lines(buf)[6]
	assert(vl and #vl >= 2, "折り返し行が 2 行以上ない: " .. vim.inspect(virt_lines(buf)))
	-- 1 行目にセルの先頭、2 行目以降は 1 列目が空（セルの中での折り返し）
	assert(vl[1]:find("│ b", 1, true), "1 行目に 1 列目の内容がない: " .. vl[1])
	assert(vl[1]:find("Another", 1, true), "1 行目に 2 列目の先頭がない: " .. vl[1])
	for i = 2, #vl do
		assert(vl[i]:match("^│%s+│"), ("%d 行目の 1 列目が空でない: %s"):format(i, vl[i]))
	end
end)

it("折り返した各行の罫線の位置がそろう（ウィンドウ幅に収まる）", function()
	local vl = virt_lines(buf)[6]
	local width = vim.fn.strdisplaywidth(vl[1])
	assert(width <= 40, "ウィンドウ幅を超えている: " .. width)
	for i, l in ipairs(vl) do
		eq({ i, vim.fn.strdisplaywidth(l) }, { i, width })
		-- 2 本目の罫線（列の境目）の表示位置が 1 行目と同じ
		local first = vim.fn.strdisplaywidth(vl[1]:match("^│[^│]*"))
		eq({ i, vim.fn.strdisplaywidth(l:match("^│[^│]*")) }, { i, first })
	end
end)

it("幅に収まる本文行（a | short）は隠さない", function()
	eq(concealed(buf)[4], nil)
	eq(virt_lines(buf)[5], nil)
end)

it("<leader>mw で wrap を切っても、表はセル内で折り返したまま（上流の仕様。変わるのは表以外の文章の折り返し）", function()
	local m = vim.fn.maparg(vim.keycode("<leader>mw"), "n", false, true)
	m.callback()
	eq(vim.wo.wrap, false)
	-- 描き直しを起こす（文字の変更なしでも再解析させる）
	require("render-markdown").render({ buf = buf })
	vim.wait(300)
	eq(concealed(buf)[5], true)
	local vl = virt_lines(buf)[6]
	assert(vl and #vl >= 2, "wrap OFF で折り返しが消えた: " .. vim.inspect(virt_lines(buf)))
	m.callback()
	eq(vim.wo.wrap, true)
end)

it("ファイルの中身（表のテキスト）は変わらない", function()
	eq(vim.api.nvim_buf_get_lines(buf, 0, -1, false), lines)
	eq(vim.bo[buf].modified, false)
end)

vim.fn.delete(md)
io.stdout:write(("table_cell_wrap_spec: %d passed, %d failed\n"):format(passed, failed))
if failed > 0 then
	vim.cmd("cq!")
else
	vim.cmd("qa!")
end
