-- spec/table_comment_spec.lua
-- 実行: nvim --headless -u NONE -l spec/table_comment_spec.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
package.path = root .. "/lua/?.lua;" .. package.path

local tc = require("config.table_comment")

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

local base = {
	"| 案 | 速さ |",
	"| --- | --- |",
	"| A案 | 速い |",
	"| B案 | 普通 |",
}

-- split_row / join_row -------------------------------------------------
it("split_row: セルに分けて前後の空白を除く", function()
	eq(tc.split_row("| a | b c |  d|"), { "a", "b c", "d" })
end)
it("split_row: \\| は区切りにしない", function()
	eq(tc.split_row([[| a\|b | c |]]), { [[a\|b]], "c" })
end)
it("split_row: 表の行でなければ nil", function()
	eq(tc.split_row("text | a |"), nil)
end)
it("split_row: 行頭インデントを返す", function()
	local cells, indent = tc.split_row("  | a |")
	eq(cells, { "a" })
	eq(indent, "  ")
end)
it("is_separator: アラインメント記号も区切り行として扱う", function()
	eq(tc.is_separator({ "---", ":--:", "--:" }), true)
	eq(tc.is_separator({ "---", "a" }), false)
end)

-- find_table / cell_index_at -------------------------------------------
it("find_table: 連続する | 行の範囲を返す", function()
	local lines = { "# t", "", "| a |", "|---|", "| 1 |", "", "| x |" }
	eq({ tc.find_table(lines, 4) }, { 3, 5 })
	eq(tc.find_table(lines, 2), nil)
	eq({ tc.find_table(lines, 7) }, { 7, 7 })
end)
it("cell_index_at: カーソルのあるセル番号", function()
	local line = [[| ab | c\|d | e |]]
	eq(tc.cell_index_at(line, 0), 1) -- 先頭の |
	eq(tc.cell_index_at(line, 2), 1)
	eq(tc.cell_index_at(line, 7), 2)
	eq(tc.cell_index_at(line, 9), 2) -- \| の後ろもまだ 2 列目
	eq(tc.cell_index_at(line, 14), 3)
end)

-- 行コメント ------------------------------------------------------------
it("set_row_comment: コメント列が無ければ右端に追加する", function()
	eq(tc.set_row_comment(base, 3, "却下"), {
		"| 案 | 速さ | コメント |",
		"|---|---|---|",
		"| A案 | 速い | 却下 |",
		"| B案 | 普通 |  |",
	})
end)
it("set_row_comment: 既存のコメント列に書き、上書きもできる", function()
	local t = tc.set_row_comment(base, 3, "却下")
	t = tc.set_row_comment(t, 4, "採用")
	t = tc.set_row_comment(t, 3, "保留")
	eq(t[3], "| A案 | 速い | 保留 |")
	eq(t[4], "| B案 | 普通 | 採用 |")
	eq(tc.get_row_comment(t, 4), "採用")
end)
it("set_row_comment: 列が途中にあってもその列に書く", function()
	local t = { "| 案 | コメント | 速さ |", "|---|---|---|", "| A | | 速い |" }
	eq(tc.set_row_comment(t, 3, "x")[3], "| A | x | 速い |")
end)
it("set_row_comment: 空で確定すると削除し、全部空になったら列ごと消す", function()
	local t = tc.set_row_comment(base, 3, "却下")
	t = tc.set_row_comment(t, 4, "採用")
	t = tc.set_row_comment(t, 3, "")
	eq(t[1], "| 案 | 速さ | コメント |")
	eq(t[3], "| A案 | 速い |  |")
	t = tc.set_row_comment(t, 4, "  ")
	eq(t, {
		"| 案 | 速さ |",
		"|---|---|",
		"| A案 | 速い |",
		"| B案 | 普通 |",
	})
end)
it("set_row_comment: コメント列が無い状態で空入力なら何も変えない", function()
	eq(tc.set_row_comment(base, 3, ""), base)
end)
it("set_row_comment: | をエスケープし、改行は空白にする", function()
	local t = tc.set_row_comment(base, 3, "a|b\nc")
	eq(t[3], [[| A案 | 速い | a\|b c |]])
	eq(tc.get_row_comment(t, 3), "a|b c")
end)
it("set_row_comment: 区切り行のアラインメントとインデントを保つ", function()
	local t = { "  | a | b |", "  |:--|--:|", "  | 1 | 2 |" }
	eq(tc.set_row_comment(t, 3, "x"), { "  | a | b | コメント |", "  |:--|--:|---|", "  | 1 | 2 | x |" })
end)
it("is_data_row: 見出し・区切り行は対象外", function()
	eq(tc.is_data_row(base, 1), false)
	eq(tc.is_data_row(base, 2), false)
	eq(tc.is_data_row(base, 3), true)
end)

-- セルコメント ----------------------------------------------------------
it("set_cell_comment: 末尾に（※）を付け、編集・削除できる", function()
	local c = tc.set_cell_comment("多い", "本当？")
	eq(c, "多い（※本当？）")
	eq(select(2, tc.split_cell_comment(c)), "本当？")
	c = tc.set_cell_comment(c, "要計測")
	eq(c, "多い（※要計測）")
	eq(tc.set_cell_comment(c, ""), "多い")
end)
it("split_cell_comment: コメントが無ければ空文字", function()
	eq({ tc.split_cell_comment("多い") }, { "多い", "" })
end)
it("replace_cell: 指定セルだけ書き換える", function()
	eq(tc.replace_cell("| a | b |", 2, "B"), "| a | B |")
end)

-- バッファ操作（vim.ui.input を差し替え） --------------------------------
local function with_buffer(lines, cursor, answer, fn)
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_set_current_buf(buf)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.api.nvim_win_set_cursor(0, cursor)
	local orig_input = vim.ui.input
	local orig_notify = vim.notify
	local notified
	vim.ui.input = function(_, cb)
		cb(answer)
	end
	vim.notify = function(msg)
		notified = msg
	end
	local ok, err = pcall(fn)
	vim.ui.input = orig_input
	vim.notify = orig_notify
	local result = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	vim.api.nvim_buf_delete(buf, { force = true })
	if not ok then
		error(err, 0)
	end
	return result, notified
end

it("row_comment: カーソル行にコメントを書く（整形なし環境）", function()
	local lines = vim.list_extend({ "# 比較", "" }, vim.deepcopy(base))
	local out = with_buffer(lines, { 5, 2 }, "却下", tc.row_comment)
	eq(out[3], "| 案 | 速さ | コメント |")
	eq(out[5], "| A案 | 速い | 却下 |")
	eq(out[1], "# 比較")
end)
it("row_comment: キャンセルなら何も変えない", function()
	local out = with_buffer(vim.deepcopy(base), { 3, 2 }, nil, tc.row_comment)
	eq(out, base)
end)
it("row_comment: 表の外・見出し行では通知して何もしない", function()
	local out, msg = with_buffer({ "text", "| a |", "|---|" }, { 1, 0 }, "x", tc.row_comment)
	eq(out, { "text", "| a |", "|---|" })
	assert(msg and msg:find("表の中にない"))
	out, msg = with_buffer(vim.deepcopy(base), { 1, 2 }, "x", tc.row_comment)
	eq(out, base)
	assert(msg and msg:find("見出し"))
end)
it("cell_comment: カーソルのあるセルに（※）を付ける", function()
	local col = base[4]:find("普通") -- 1 始まり → カーソルは 0 始まり
	local out = with_buffer(vim.deepcopy(base), { 4, col }, "要確認", tc.cell_comment)
	eq(out[4], "| B案 | 普通（※要確認） |")
end)

print(("table_comment_spec: %d passed, %d failed"):format(passed, failed))
if failed > 0 then
	os.exit(1)
end
