-- lua/config/git_hunk.lua
-- git の変更箇所（hunk）への移動・全体一覧・比較対象の切替。docs/adr/0007
-- gitsigns.nvim の on_attach から M.attach(bufnr) を呼ぶ。
local M = {}

-- 比較対象の候補（先にあるものを優先）
M.BASE_CANDIDATES = { "main", "master", "origin/main", "origin/master" }

-- 現在の比較対象。nil は gitsigns の既定（インデックス＝未コミットの変更）
M.state = { base = nil }

--- 候補のうち最初に存在する ref を返す（純粋関数）
---@param exists fun(ref: string): boolean
---@return string?
function M.pick_base(exists)
	for _, ref in ipairs(M.BASE_CANDIDATES) do
		if exists(ref) then
			return ref
		end
	end
	return nil
end

--- dir のリポジトリに ref があるか
---@param ref string
---@param dir string
---@return boolean
function M.ref_exists(ref, dir)
	local r = vim.system({ "git", "-C", dir, "rev-parse", "--verify", "--quiet", ref .. "^{commit}" }):wait()
	return r.code == 0
end

local function current_dir()
	local name = vim.api.nvim_buf_get_name(0)
	if name ~= "" and vim.fn.isdirectory(vim.fn.fnamemodify(name, ":p:h")) == 1 then
		return vim.fn.fnamemodify(name, ":p:h")
	end
	return vim.fn.getcwd()
end

--- 比較対象を「既定」↔「main（なければ master）」でトグルする（全バッファ共通）
---@param deps? { gitsigns?: table, exists?: fun(ref: string): boolean, notify?: fun(msg: string, level?: integer) }
---@return string? base 切替後の比較対象（既定に戻したら nil）
function M.toggle_base(deps)
	deps = deps or {}
	local gs = deps.gitsigns or require("gitsigns")
	local notify = deps.notify or vim.notify
	if M.state.base then
		gs.change_base(nil, true)
		M.state.base = nil
		notify("git 比較対象: 既定（未コミットの変更）")
		return nil
	end
	local dir = current_dir()
	local exists = deps.exists or function(ref)
		return M.ref_exists(ref, dir)
	end
	local base = M.pick_base(exists)
	if not base then
		notify("git 比較対象: main / master が見つかりません", vim.log.levels.WARN)
		return nil
	end
	M.state.base = base
	notify("git 比較対象: " .. base)
	-- 別リポジトリ（base が無い）のバッファも開いていると gitsigns 側で失敗しうるので、そのときは状態を戻す
	gs.change_base(base, true, function(err)
		if err then
			M.state.base = nil
			gs.change_base(nil, true)
			notify("git 比較対象の切替に失敗: " .. tostring(err), vim.log.levels.ERROR)
		end
	end)
	return base
end

--- hunk 移動。diff モードでは Vim 標準の ]c / [c に任せる
---@param direction "next"|"prev"
function M.nav(direction)
	if vim.wo.diff then
		vim.cmd.normal({ direction == "next" and "]c" or "[c", bang = true })
		return
	end
	-- ステージ済みも「未コミットの変更」として移動先に含める
	require("gitsigns").nav_hunk(direction, { target = "all" })
end

--- gitsigns が attach したバッファにキーを設定する
---@param bufnr integer
function M.attach(bufnr)
	local function map(lhs, rhs, desc)
		vim.keymap.set("n", lhs, rhs, { buffer = bufnr, silent = true, desc = desc })
	end
	map("]c", function()
		M.nav("next")
	end, "Git: 次の変更箇所へ")
	map("[c", function()
		M.nav("prev")
	end, "Git: 前の変更箇所へ")
	map("<Space>gl", function()
		require("gitsigns").setqflist("all")
	end, "Git: リポジトリ全体の変更箇所を quickfix に一覧")
	map("<Space>gm", function()
		M.toggle_base()
	end, "Git: 比較対象を 既定 ↔ main でトグル")
end

return M
