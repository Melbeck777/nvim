-- lua/config/drawio.lua
--
-- .drawio / .drawio.svg を Neovim で図として表示する。docs/adr/0005, 0006
--   draw.io デスクトップの CLI で PNG に書き出し、snacks.nvim の image で表示する。
--
-- 図は元ファイルのバッファではなく、別のスクラッチバッファ（ビューア）に出す。
-- snacks の画像表示は貼ったバッファの行を消すため、元のバッファに貼ると XML が消えて保存で壊れる危険がある。
--
-- キー（ビューア / .drawio のバッファ）:
--   <leader>dx  図 ⇔ XML の切り替え
--   ]p / [p     次 / 前のページ
--   <leader>dp  ページ名から選ぶ
--   <leader>de  draw.io アプリで開いて編集（.drawio.png でも有効）

local M = {}

M.config = {
	scale = 2, -- 端末で縮小されてもつぶれにくいように
	border = 10,
	cache_dir = vim.fn.stdpath("cache") .. "/drawio",
	exe = nil, -- draw.io の実行ファイルを明示する場合
}

-- テストで差し替えるための入口
M.system = vim.system

local NS = "drawio"

local function notify(msg, level)
	vim.notify(msg, level or vim.log.levels.INFO, { title = NS })
end

-- 純粋関数 --------------------------------------------------------------

---@param path string
function M.is_target(path)
	return path:match("%.drawio$") ~= nil or path:match("%.drawio%.svg$") ~= nil
end

local entities = { lt = "<", gt = ">", quot = '"', apos = "'", amp = "&" }

---@param s string
function M.unescape(s)
	s = s:gsub("&#x(%x+);", function(h)
		return vim.fn.nr2char(tonumber(h, 16))
	end)
	s = s:gsub("&#(%d+);", function(d)
		return vim.fn.nr2char(tonumber(d))
	end)
	return (s:gsub("&(%a+);", function(name)
		return entities[name] or ("&" .. name .. ";")
	end))
end

--- ページ名の一覧を返す。.drawio.svg は content 属性にエスケープされた XML が入っているので戻してから探す。
---@param text string
---@return string[]
function M.parse_pages(text)
	if not text:find("<diagram", 1, true) and text:find("&lt;diagram", 1, true) then
		text = M.unescape(text)
	end
	local pages = {}
	for attrs in text:gmatch("<diagram([^>]*)>") do
		local name = attrs:match('%sname="([^"]*)"')
		pages[#pages + 1] = name and M.unescape(name) or ("Page-" .. (#pages + 1))
	end
	if #pages == 0 then
		pages[1] = "Page-1"
	end
	return pages
end

--- draw.io の実行ファイルを探す。
---@param o? { exe?: string, executable?: fun(p: string): boolean, exepath?: fun(n: string): string, env?: table, os?: "mac"|"win"|"linux" }
---@return string?
function M.find_exe(o)
	o = o or {}
	local executable = o.executable or function(p)
		return vim.fn.executable(p) == 1
	end
	local exepath = o.exepath or vim.fn.exepath
	local env = o.env or vim.env
	local os = o.os
		or (vim.fn.has("win32") == 1 and "win")
		or (vim.fn.has("mac") == 1 and "mac")
		or "linux"

	local candidates = {}
	if o.exe then
		candidates[#candidates + 1] = o.exe
	end
	for _, name in ipairs({ "drawio", "draw.io" }) do
		local p = exepath(name)
		if p and p ~= "" then
			candidates[#candidates + 1] = p
		end
	end
	if os == "mac" then
		candidates[#candidates + 1] = "/Applications/draw.io.app/Contents/MacOS/draw.io"
		if env.HOME then
			candidates[#candidates + 1] = env.HOME .. "/Applications/draw.io.app/Contents/MacOS/draw.io"
		end
	elseif os == "win" then
		if env.ProgramFiles then
			candidates[#candidates + 1] = env.ProgramFiles .. "\\draw.io\\draw.io.exe"
		end
		if env.LOCALAPPDATA then
			candidates[#candidates + 1] = env.LOCALAPPDATA .. "\\Programs\\draw.io\\draw.io.exe"
		end
	else
		candidates[#candidates + 1] = "/opt/drawio/drawio"
	end
	for _, c in ipairs(candidates) do
		if executable(c) then
			return c
		end
	end
	return nil
end

--- 書き出し先。元ファイルの更新時刻を名前に含め、更新されたら別名になるようにする
--- （snacks が同じパスの画像をキャッシュするため、上書きでは表示が更新されない）。
---@param src string 絶対パス
---@param page integer 1 始まり
---@param mtime integer
---@param cache_dir string
function M.cache_path(src, page, mtime, cache_dir)
	return ("%s/%s-p%d-%d.png"):format(cache_dir, M.cache_prefix(src), page, mtime)
end

---@param src string
function M.cache_prefix(src)
	return vim.fn.sha256(src):sub(1, 16)
end

--- PNG の幅・高さ（IHDR）を読む。PNG でなければ nil
---@param data string ファイルの先頭 24 バイト以上
---@return integer?, integer?
function M.png_size(data)
	if #data < 24 or data:sub(1, 8) ~= "\137PNG\r\n\26\n" or data:sub(13, 16) ~= "IHDR" then
		return nil
	end
	local function u32(i)
		local a, b, c, d = data:byte(i, i + 3)
		return ((a * 256 + b) * 256 + c) * 256 + d
	end
	return u32(17), u32(21)
end

--- 空のページか（書き出した PNG が余白だけの大きさ）
---@param w integer
---@param h integer
---@param cfg { scale: number, border: number }
function M.is_blank_size(w, h, cfg)
	local limit = (cfg.border * 2 + 2) * cfg.scale
	return w <= limit and h <= limit
end

---@param exe string
---@param src string
---@param page integer 1 始まり
---@param out string
---@param cfg { scale: number, border: number }
---@return string[]
function M.export_args(exe, src, page, out, cfg)
	return {
		exe,
		"--export",
		"--format",
		"png",
		"--page-index",
		tostring(page),
		"--scale",
		tostring(cfg.scale),
		"--border",
		tostring(cfg.border),
		"--output",
		out,
		src,
	}
end

-- 書き出し --------------------------------------------------------------

local function mtime_of(path)
	local st = vim.uv.fs_stat(path)
	return st and st.mtime.sec or nil
end

local function exists(path)
	return vim.uv.fs_stat(path) ~= nil
end

--- 同じファイル・ページの古い書き出しを消す
local function remove_old(src, page, keep)
	local pattern = M.cache_prefix(src) .. "-p" .. page .. "-*.png"
	for _, f in ipairs(vim.fn.glob(M.config.cache_dir .. "/" .. pattern, true, true)) do
		if f ~= keep then
			vim.fn.delete(f)
		end
	end
end

--- 書き出し先ディレクトリを作る。図の中身（研究・会社の資料）が画像で残るので、本人以外は読めない 0700 にする。
--- 既にあるディレクトリも 0700 に直す（以前の版は umask 任せで 0755 だった）。
---@param dir string
function M.ensure_cache_dir(dir)
	vim.fn.mkdir(dir, "p", tonumber("700", 8))
	vim.uv.fs_chmod(dir, tonumber("700", 8))
end

--- PNG に書き出して cb(out, err) を呼ぶ。書き出し済みなら再利用する。
---@param src string
---@param page integer
---@param cb fun(out?: string, err?: string)
function M.export(src, page, cb)
	local exe = M.find_exe({ exe = M.config.exe })
	if not exe then
		return cb(nil, "draw.io デスクトップが見つからない（macOS: brew install --cask drawio）")
	end
	local mtime = mtime_of(src)
	if not mtime then
		return cb(nil, "ファイルが見つからない: " .. src)
	end
	-- 書き出し済みを再利用するときも権限を直すため、先に呼ぶ
	M.ensure_cache_dir(M.config.cache_dir)
	local out = M.cache_path(src, page, mtime, M.config.cache_dir)
	if exists(out) then
		return cb(out)
	end
	M.system(M.export_args(exe, src, page, out, M.config), { text = true }, function(res)
		vim.schedule(function()
			if res.code ~= 0 or not exists(out) then
				return cb(nil, ("書き出しに失敗した (code %d)\n%s"):format(res.code, vim.trim((res.stderr or "") .. (res.stdout or ""))))
			end
			remove_old(src, page, out)
			cb(out)
		end)
	end)
end

-- ビューア --------------------------------------------------------------

-- 元バッファ番号 -> { viewer, page, pages, xml }
local states = {}
M._states = states

local hide_image

local function src_path(buf)
	return vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":p")
end

local function set_lines(buf, lines)
	vim.bo[buf].modifiable = true
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].modifiable = false
	vim.bo[buf].modified = false
end

local function render(src_buf)
	local st = states[src_buf]
	if not st or not vim.api.nvim_buf_is_valid(st.viewer) then
		return
	end
	local path = src_path(src_buf)
	st.pages = M.parse_pages(table.concat(vim.fn.readfile(path), "\n"))
	st.page = math.min(st.page, #st.pages)
	local label = ("%d/%d %s"):format(st.page, #st.pages, st.pages[st.page])
	vim.b[st.viewer].drawio_page = label
	-- show と BufEnter から続けて呼ばれるので、同じ書き出しを二重に走らせない
	local key = ("%s:%d:%s"):format(path, st.page, tostring(mtime_of(path)))
	if st.pending == key then
		return
	end
	st.pending = key
	M.export(path, st.page, function(out, err)
		st.pending = nil
		if not vim.api.nvim_buf_is_valid(st.viewer) then
			return
		end
		if not out then
			notify(err, vim.log.levels.ERROR)
			set_lines(st.viewer, vim.split("# draw.io\n\n" .. err .. "\n\n<leader>dx で XML を表示", "\n"))
			return
		end
		if st.shown == out then
			return
		end
		st.shown = out
		if #st.pages > 1 then
			notify("ページ " .. label)
		end
		-- 中身の無いページは余白だけの小さな画像になり、何が起きたかわかりにくいので文字で出す
		local fd = io.open(out, "rb")
		local w, h = M.png_size(fd and fd:read(24) or "")
		if fd then
			fd:close()
		end
		if w and M.is_blank_size(w, h, M.config) then
			pcall(function()
				Snacks.image.placement.clean(st.viewer)
			end)
			set_lines(st.viewer, { ("ページ %s は空です（図がありません）"):format(label), "", "]p / [p / <leader>dp でページを移動" })
			return
		end
		local ok, snacks_err = pcall(function()
			M.patch_snacks_placement()
			Snacks.image.buf.attach(st.viewer, { src = out })
		end)
		if not ok then
			set_lines(st.viewer, { "snacks.nvim の画像表示に失敗した", tostring(snacks_err), "", "書き出した画像: " .. out })
		end
	end)
end

local function show_in_current_win(buf)
	if vim.api.nvim_win_get_buf(0) ~= buf then
		vim.api.nvim_win_set_buf(0, buf)
	end
end

--- ビューアの画像を端末から消す。
--- snacks はバッファがウィンドウから外れたとき（WezTerm などの fallback 描画）に placement を hidden にするだけで
--- 端末の画像を消さないため、XML に切り替えると画像が文字に重なって残る。placement を閉じて明示的に消す。
--- 次にビューアを表示したときは render で貼り直す。
hide_image = function(src_buf)
	local st = states[src_buf]
	if not st then
		return
	end
	st.shown = nil
	if vim.api.nvim_buf_is_valid(st.viewer) then
		pcall(function()
			Snacks.image.placement.clean(st.viewer)
		end)
	end
end

local set_keys

local function ensure_viewer(src_buf)
	local st = states[src_buf]
	if st and vim.api.nvim_buf_is_valid(st.viewer) then
		return st
	end
	local viewer = vim.api.nvim_create_buf(false, true)
	vim.bo[viewer].bufhidden = "hide"
	vim.bo[viewer].swapfile = false
	vim.api.nvim_buf_set_name(viewer, "drawio://" .. src_path(src_buf))
	vim.b[viewer].drawio_src = src_buf
	set_lines(viewer, { "draw.io で書き出し中…" })
	st = { viewer = viewer, page = st and st.page or 1, pages = {}, xml = false }
	states[src_buf] = st
	set_keys(viewer, src_buf)
	vim.api.nvim_create_autocmd({ "BufEnter", "FocusGained" }, {
		buffer = viewer,
		callback = function()
			vim.cmd("silent! checktime " .. src_buf)
			render(src_buf)
		end,
	})
	-- :bnext などでビューアが外れたときも画像を残さない
	vim.api.nvim_create_autocmd("BufWinLeave", {
		buffer = viewer,
		callback = function()
			hide_image(src_buf)
			vim.schedule(function()
				vim.cmd("redraw!")
			end)
		end,
	})
	return st
end

--- 元バッファを図の表示に切り替える（現在のウィンドウ）
function M.show(src_buf)
	src_buf = src_buf or vim.api.nvim_get_current_buf()
	src_buf = vim.b[src_buf].drawio_src or src_buf
	local st = ensure_viewer(src_buf)
	st.xml = false
	show_in_current_win(st.viewer)
	render(src_buf)
end

--- 図 ⇔ XML
function M.toggle(buf)
	buf = buf or vim.api.nvim_get_current_buf()
	local src_buf = vim.b[buf].drawio_src
	if src_buf then
		states[src_buf].xml = true
		hide_image(src_buf)
		show_in_current_win(src_buf)
		vim.cmd("redraw!")
	else
		M.show(buf)
	end
end

--- ページ移動（delta）または指定（page）
function M.goto_page(buf, opts)
	local src_buf = vim.b[buf].drawio_src or buf
	local st = states[src_buf]
	if not st or #st.pages == 0 then
		return
	end
	local page = opts.page or ((st.page - 1 + opts.delta) % #st.pages + 1)
	st.page = page
	M.show(src_buf)
end

function M.select_page(buf)
	local src_buf = vim.b[buf].drawio_src or buf
	local st = states[src_buf]
	if not st then
		return
	end
	local items = {}
	for i, name in ipairs(st.pages) do
		items[i] = { i = i, name = name }
	end
	vim.ui.select(items, {
		prompt = "draw.io のページ",
		format_item = function(it)
			return ("%d. %s"):format(it.i, it.name)
		end,
	}, function(choice)
		if choice then
			M.goto_page(buf, { page = choice.i })
		end
	end)
end

--- draw.io アプリで開く
function M.edit(buf)
	buf = buf or vim.api.nvim_get_current_buf()
	local src_buf = vim.b[buf].drawio_src or buf
	local exe = M.find_exe({ exe = M.config.exe })
	if not exe then
		return notify("draw.io デスクトップが見つからない（macOS: brew install --cask drawio）", vim.log.levels.ERROR)
	end
	M.system({ exe, src_path(src_buf) }, { detach = true })
	notify("draw.io で開いた。保存して Neovim に戻ると表示を更新する")
end

set_keys = function(buf, src_buf)
	local function map(lhs, fn, desc)
		vim.keymap.set("n", lhs, function()
			fn(buf)
		end, { buffer = buf, desc = "drawio: " .. desc })
	end
	map("<leader>dx", M.toggle, "図 / XML の切り替え")
	map("<leader>de", M.edit, "draw.io アプリで編集")
	if src_buf then
		map("]p", function(b)
			M.goto_page(b, { delta = 1 })
		end, "次のページ")
		map("[p", function(b)
			M.goto_page(b, { delta = -1 })
		end, "前のページ")
		map("<leader>dp", M.select_page, "ページを選ぶ")
	end
end

--- snacks の画像位置のずれを、drawio ビューアに限って補正する。
--- snacks の render_fallback（WezTerm など placeholder 非対応端末での描画）は、タブラインがあると
--- （showtabline=2 か、1 でタブが複数）「浮動ウィンドウ用」の計算でカーソルを 1 行上に置く。
--- 普通のウィンドウだと画像がタブラインの行から始まり、タブラインの再描画で画像の一番上の 1 行が消える。
--- style.relative == "editor" のときは正しい計算になるので、ビューアの描画中だけ一時的にそうする。
function M.patch_snacks_placement()
	local ok, P = pcall(require, "snacks.image.placement")
	if not ok or type(P.render_fallback) ~= "function" or P._drawio_patched then
		return
	end
	P._drawio_patched = true
	local orig = P.render_fallback
	P.render_fallback = function(self, ...)
		local style = vim.tbl_get(Snacks or {}, "config", "styles", "snacks_image")
		if not style or not vim.api.nvim_buf_is_valid(self.buf) or vim.b[self.buf].drawio_src == nil then
			return orig(self, ...)
		end
		local rel = style.relative
		style.relative = "editor"
		local ok2, err = pcall(orig, self, ...)
		style.relative = rel
		if not ok2 then
			error(err, 0)
		end
	end
end

function M.setup(opts)
	M.config = vim.tbl_extend("force", M.config, opts or {})
	local group = vim.api.nvim_create_augroup("config.drawio", { clear = true })

	-- 元バッファがウィンドウに表示されたら、XML モードでなければビューアに差し替える
	vim.api.nvim_create_autocmd("BufWinEnter", {
		group = group,
		pattern = { "*.drawio", "*.drawio.svg" },
		callback = function(ev)
			if not states[ev.buf] then
				set_keys(ev.buf, ev.buf)
			end
			if states[ev.buf] and states[ev.buf].xml then
				return
			end
			if not M.find_exe({ exe = M.config.exe }) then
				if not vim.b[ev.buf].drawio_warned then
					vim.b[ev.buf].drawio_warned = true
					notify("draw.io デスクトップが無いので XML のまま表示する（macOS: brew install --cask drawio）", vim.log.levels.WARN)
				end
				return
			end
			vim.schedule(function()
				if vim.api.nvim_buf_is_valid(ev.buf) and vim.api.nvim_get_current_buf() == ev.buf then
					M.show(ev.buf)
				end
			end)
		end,
	})

	-- .drawio.png はただの PNG なので表示は snacks に任せ、編集キーだけ付ける
	vim.api.nvim_create_autocmd("BufWinEnter", {
		group = group,
		pattern = "*.drawio.png",
		callback = function(ev)
			set_keys(ev.buf, nil)
		end,
	})

	vim.api.nvim_create_autocmd("BufWipeout", {
		group = group,
		pattern = { "*.drawio", "*.drawio.svg" },
		callback = function(ev)
			local st = states[ev.buf]
			states[ev.buf] = nil
			if st and vim.api.nvim_buf_is_valid(st.viewer) then
				vim.schedule(function()
					pcall(vim.api.nvim_buf_delete, st.viewer, { force = true })
				end)
			end
		end,
	})
end

return M
