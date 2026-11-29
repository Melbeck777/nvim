-- lua/config/root_path.lua
--
-- 各ウィンドウの winbar（一番上の 1 行）に、開いているルートディレクトリの名前を出す。
--
--   ルート   : そのウィンドウのカレントディレクトリ（getcwd）。:cd / :lcd / :tcd に追従する。
--              `nvim <ディレクトリ>` で起動したときは、起動時にそのディレクトリへ :cd する
--              （表示と Telescope・grep の起点をそろえるため）
--   書き方   : 末尾のディレクトリ名だけ（例 ~/ghq/github.com/Melbeck777/nvim → nvim）
--   出す場所 : 通常のファイルと oil（ファイル一覧）のウィンドウ。
--              ターミナル・ヘルプ・nofile・oil 以外のスキーム付きバッファ・フロートには出さない
--
-- グローバルの 'winbar' は使わず、ウィンドウローカルの値を autocmd で付け外しする
-- （グローバルに入れると特殊バッファにも出てしまい、ローカルの空文字では打ち消せないため）。
-- 文字列処理は純粋関数として M に公開し、spec/root_path_spec.lua から直接テストする。

local M = {}

M.WINBAR = "%{v:lua.require'config.root_path'.render()}"

--- パスから表示用のディレクトリ名を作る。
--- @param cwd string 絶対パス
--- @param home string|nil ホームディレクトリ（一致したら "~" を返す）
--- @return string
function M.label(cwd, home)
	if cwd == nil or cwd == "" then
		return ""
	end
	local path = cwd:gsub("[/\\]+$", "")
	if path == "" then
		return "/"
	end
	if home and home ~= "" and path == home:gsub("[/\\]+$", "") then
		return "~"
	end
	return path:match("([^/\\]+)$") or path
end

--- そのバッファ・ウィンドウに winbar を出すか。
--- oil は buftype が acwrite（読み込み中は空）なので、名前 oil:// で見分けて出す。
--- @param buftype string
--- @param bufname string
--- @param is_float boolean
--- @return boolean
function M.should_show(buftype, bufname, is_float)
	if is_float then
		return false
	end
	if bufname:match("^oil://") then
		return true
	end
	if buftype ~= "" then
		return false
	end
	return not bufname:match("^%a[%w+.-]*://")
end

--- 起動引数から、起動時に :cd するディレクトリを決める。
--- 引数がちょうど 1 つでディレクトリのときだけ、その絶対パスを返す。
--- @param argv string[] vim.fn.argv()
--- @param isdir fun(path: string): boolean
--- @param abspath fun(path: string): string
--- @return string|nil
function M.startup_dir(argv, isdir, abspath)
	if #argv ~= 1 or not isdir(argv[1]) then
		return nil
	end
	return abspath(argv[1])
end

--- winbar の式から呼ばれる。描画中のウィンドウの cwd の名前を返す。
function M.render()
	local win = vim.g.statusline_winid or 0
	return " " .. M.label(vim.fn.getcwd(win), vim.env.HOME) .. " "
end

local function update(win)
	if not vim.api.nvim_win_is_valid(win) then
		return
	end
	local buf = vim.api.nvim_win_get_buf(win)
	local is_float = vim.api.nvim_win_get_config(win).relative ~= ""
	local value = M.should_show(vim.bo[buf].buftype, vim.api.nvim_buf_get_name(buf), is_float) and M.WINBAR or ""
	if vim.wo[win].winbar ~= value then
		vim.api.nvim_set_option_value("winbar", value, { scope = "local", win = win })
	end
end

function M.setup()
	local group = vim.api.nvim_create_augroup("RootPathWinbar", { clear = true })
	-- 起動引数は oil が setup の時点で oil:// へ書き換えるので、それより前に読む
	-- （init.lua でプラグインより先にこの setup を呼んでいる）。
	-- :cd は引数の相対パスでのバッファ読み込みを崩さないよう、VimEnter で行う
	local dir = M.startup_dir(vim.fn.argv(), function(p)
		return vim.fn.isdirectory(p) == 1
	end, function(p)
		return vim.fn.fnamemodify(p, ":p")
	end)
	if dir and vim.v.vim_did_enter == 0 then
		vim.api.nvim_create_autocmd("VimEnter", {
			group = group,
			once = true,
			callback = function()
				vim.cmd.cd(vim.fn.fnameescape(dir))
			end,
		})
	end
	vim.api.nvim_create_autocmd("BufWinEnter", {
		group = group,
		callback = function()
			update(vim.api.nvim_get_current_win())
		end,
	})
	-- buftype は表示後に設定されることがある（ターミナル・プラグインのバッファ）
	vim.api.nvim_create_autocmd({ "FileType", "TermOpen", "OptionSet" }, {
		group = group,
		callback = function(ev)
			local buf = ev.buf
			if ev.event == "OptionSet" then
				-- OptionSet の <abuf> は対象バッファではないので、カレントバッファを見る
				if ev.match ~= "buftype" then
					return
				end
				buf = vim.api.nvim_get_current_buf()
			end
			for _, win in ipairs(vim.fn.win_findbuf(buf)) do
				update(win)
			end
		end,
	})
	for _, win in ipairs(vim.api.nvim_list_wins()) do
		update(win)
	end
end

return M
