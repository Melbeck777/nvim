-- lua/config/table_comment.lua
--
-- Markdown の表にコメントを書き込む（docs/adr/0001, 0002）。
--
--   行コメント   : 見出しが「コメント」の列（なければ右端に追加）の、カーソル行のセルに書く。
--                  空で確定すると削除し、列が全部空になったら列ごと消す。
--   セルコメント : カーソルのあるセルの末尾に「（※コメント）」を付ける。空で確定すると削除。
--
-- 書き込み後の整形は vim-table-mode の :TableModeRealign に任せる（無ければ整形しない）。
-- 文字列処理は純粋関数として M に公開し、spec/table_comment_spec.lua から直接テストする。

local M = {}

M.COMMENT_HEADER = "コメント"
local CELL_OPEN = "（※"
local CELL_CLOSE = "）"

local function trim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

--- 表の行（| で始まる行）をセルに分ける。`\|` は区切りとして扱わない。
--- @param line string
--- @return string[]|nil cells 前後の空白を除いたセル。表の行でなければ nil
--- @return string|nil indent 行頭の空白
function M.split_row(line)
	local indent, body = line:match("^(%s*)(|.*)$")
	if not body then
		return nil
	end
	local cells = {}
	local buf = {}
	local i = 2 -- 先頭の | を飛ばす
	local n = #body
	while i <= n do
		local c = body:sub(i, i)
		if c == "\\" and i < n then
			buf[#buf + 1] = body:sub(i, i + 1)
			i = i + 2
		elseif c == "|" then
			cells[#cells + 1] = trim(table.concat(buf))
			buf = {}
			i = i + 1
		else
			buf[#buf + 1] = c
			i = i + 1
		end
	end
	-- 末尾の | が無い行も許す
	local rest = trim(table.concat(buf))
	if rest ~= "" then
		cells[#cells + 1] = rest
	end
	return cells, indent
end

--- 区切り行（|---|:--:|）かどうか
function M.is_separator(cells)
	if not cells or #cells == 0 then
		return false
	end
	for _, c in ipairs(cells) do
		if not c:match("^:?%-+:?$") then
			return false
		end
	end
	return true
end

--- セルを表の行に組み立てる。区切り行は空白なしの |---|---| にする
--- （vim-table-mode は空白入りの区切り行を区切りとして認識せず整形が崩れるため）
function M.join_row(cells, indent)
	if M.is_separator(cells) then
		return (indent or "") .. "|" .. table.concat(cells, "|") .. "|"
	end
	return (indent or "") .. "| " .. table.concat(cells, " | ") .. " |"
end

--- lnum を含む表の範囲（連続する | 行）を返す。表の中でなければ nil
--- @param lines string[]
--- @param lnum integer 1 始まり
--- @return integer|nil first, integer|nil last
function M.find_table(lines, lnum)
	if not lines[lnum] or not M.split_row(lines[lnum]) then
		return nil
	end
	local first, last = lnum, lnum
	while first > 1 and M.split_row(lines[first - 1]) do
		first = first - 1
	end
	while last < #lines and M.split_row(lines[last + 1]) do
		last = last + 1
	end
	return first, last
end

--- コメント中の改行を空白にし、エスケープされていない | を \| にする
function M.escape(text)
	text = text:gsub("[\r\n]+", " ")
	local out = text:gsub("\\?|", function(m)
		return m == "|" and "\\|" or m
	end)
	return out
end

function M.unescape(text)
	return (text:gsub("\\|", "|"))
end

--- line の中で byte 位置 col（0 始まり）が何番目のセルか（1 始まり）
function M.cell_index_at(line, col)
	local idx = 0
	local i = 1
	local n = math.min(#line, col + 1)
	while i <= n do
		local c = line:sub(i, i)
		if c == "\\" then
			i = i + 2
		else
			if c == "|" and i <= col then
				idx = idx + 1
			end
			i = i + 1
		end
	end
	return math.max(idx, 1)
end

local function parse_table(lines)
	local rows, indent = {}, nil
	for i, l in ipairs(lines) do
		local cells, ind = M.split_row(l)
		rows[i] = cells or {}
		indent = indent or ind
	end
	return rows, indent or ""
end

local function comment_col(rows)
	for i, c in ipairs(rows[1] or {}) do
		if c == M.COMMENT_HEADER then
			return i
		end
	end
	return nil
end

--- データ行（見出し・区切り行以外）か
function M.is_data_row(lines, idx)
	if idx <= 1 then
		return false
	end
	return not M.is_separator(M.split_row(lines[idx] or ""))
end

--- 行コメントを取得する（エスケープを戻した状態）
--- @param lines string[] 表の行
--- @param idx integer 表の中での行番号（1 始まり）
function M.get_row_comment(lines, idx)
	local rows = parse_table(lines)
	local col = comment_col(rows)
	if not col then
		return ""
	end
	return M.unescape(rows[idx][col] or "")
end

--- 行コメントを書き込んだ表の行を返す（未整形）
--- @param lines string[] 表の行（1 行目が見出し）
--- @param idx integer 書き込むデータ行（表の中での行番号）
--- @param text string 空なら削除
--- @return string[]
function M.set_row_comment(lines, idx, text)
	local rows, indent = parse_table(lines)
	text = M.escape(trim(text))
	local col = comment_col(rows)
	if not col then
		if text == "" then
			return vim.deepcopy(lines)
		end
		col = 1
		for _, r in ipairs(rows) do
			col = math.max(col, #r + 1)
		end
		rows[1][col] = M.COMMENT_HEADER
	end

	local width = math.max(col, #rows[1])
	-- 列数をそろえる。区切り行の追加分は --- で埋める
	for i, r in ipairs(rows) do
		local sep = i == 2 and M.is_separator(r)
		for c = #r + 1, width do
			r[c] = sep and "---" or ""
		end
	end
	rows[idx][col] = text

	-- コメント列が全部空なら列ごと消す
	local empty = true
	for i = 2, #rows do
		if not M.is_separator(rows[i]) and rows[i][col] ~= "" then
			empty = false
			break
		end
	end
	if empty then
		for _, r in ipairs(rows) do
			table.remove(r, col)
		end
	end

	local out = {}
	for i, r in ipairs(rows) do
		out[i] = M.join_row(r, indent)
	end
	return out
end

--- セルを本体とセルコメントに分ける
--- @return string body, string comment（エスケープを戻した状態。無ければ ""）
function M.split_cell_comment(cell)
	local body, comment = cell:match("^(.-)%s*" .. CELL_OPEN .. "(.*)" .. CELL_CLOSE .. "$")
	if not body then
		return cell, ""
	end
	return body, M.unescape(comment)
end

--- セルにセルコメントを付けた文字列を返す。text が空ならコメントを外す
function M.set_cell_comment(cell, text)
	local body = M.split_cell_comment(cell)
	text = M.escape(trim(text))
	if text == "" then
		return body
	end
	return body .. CELL_OPEN .. text .. CELL_CLOSE
end

--- 表の 1 セルを書き換えた行を返す（未整形）
function M.replace_cell(line, cell_idx, new_cell)
	local cells, indent = M.split_row(line)
	for c = #cells + 1, cell_idx do
		cells[c] = ""
	end
	cells[cell_idx] = new_cell
	return M.join_row(cells, indent)
end

-- ここから下はバッファ操作 -----------------------------------------------

local function notify(msg, level)
	vim.notify(msg, level or vim.log.levels.INFO, { title = "TableComment" })
end

local function realign(bufnr, lnum)
	if vim.fn.exists(":TableModeRealign") ~= 2 then
		return
	end
	vim.api.nvim_buf_call(bufnr, function()
		local view = vim.fn.winsaveview()
		vim.api.nvim_win_set_cursor(0, { lnum, 0 })
		vim.cmd("silent TableModeRealign")
		vim.fn.winrestview(view)
	end)
end

--- カーソル位置の表とデータ行を取得する。対象外なら通知して nil
local function current_target()
	local bufnr = vim.api.nvim_get_current_buf()
	local lnum, col = unpack(vim.api.nvim_win_get_cursor(0))
	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local first, last = M.find_table(lines, lnum)
	if not first then
		notify("カーソルが表の中にない", vim.log.levels.WARN)
		return nil
	end
	local tbl = vim.list_slice(lines, first, last)
	local idx = lnum - first + 1
	if not M.is_data_row(tbl, idx) then
		notify("見出し行・区切り行にはコメントを付けられない", vim.log.levels.WARN)
		return nil
	end
	return { bufnr = bufnr, lnum = lnum, col = col, first = first, last = last, tbl = tbl, idx = idx }
end

--- カーソル行に行コメントを書く（<leader>cr）
function M.row_comment()
	local t = current_target()
	if not t then
		return
	end
	vim.ui.input({ prompt = "行コメント: ", default = M.get_row_comment(t.tbl, t.idx) }, function(input)
		if input == nil then
			return -- キャンセル
		end
		local new = M.set_row_comment(t.tbl, t.idx, input)
		vim.api.nvim_buf_set_lines(t.bufnr, t.first - 1, t.last, false, new)
		realign(t.bufnr, t.lnum)
	end)
end

--- カーソルのあるセルにセルコメントを付ける（<leader>ce）
function M.cell_comment()
	local t = current_target()
	if not t then
		return
	end
	local line = t.tbl[t.idx]
	local cells = M.split_row(line)
	local cidx = M.cell_index_at(line, t.col)
	local cell = cells[cidx] or ""
	local _, existing = M.split_cell_comment(cell)
	vim.ui.input({ prompt = "セルコメント: ", default = existing }, function(input)
		if input == nil then
			return
		end
		local new = M.replace_cell(line, cidx, M.set_cell_comment(cell, input))
		vim.api.nvim_buf_set_lines(t.bufnr, t.lnum - 1, t.lnum, false, { new })
		realign(t.bufnr, t.lnum)
	end)
end

--- markdown バッファにキーマップを張る
function M.attach(bufnr)
	vim.keymap.set("n", "<leader>cr", M.row_comment, { buffer = bufnr, desc = "表: 行コメント" })
	vim.keymap.set("n", "<leader>ce", M.cell_comment, { buffer = bufnr, desc = "表: セルコメント" })
end

return M
