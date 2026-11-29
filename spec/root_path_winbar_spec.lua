-- spec/root_path_winbar_spec.lua
-- winbar にルートディレクトリ名を出す設定（lua/config/root_path.lua）の確認。
-- 設定一式（init.lua）を読み込んだ状態で実行する。worktree の設定を試すときは XDG_CONFIG_HOME で差し替える（docs/testRule.md）:
--   nvim --headless "+luafile spec/root_path_winbar_spec.lua"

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

local rp = require("config.root_path")

-- +luafile は VimEnter より前に走り、その間は OptionSet が発火しない。
-- 実際の操作に合わせるため、VimEnter 後に（ネストした autocmd を有効にして）本体を実行する。
local function run()
	-- winbar を描画したときの文字列（そのウィンドウの文脈で評価）
	local function rendered(win)
		win = win or vim.api.nvim_get_current_win()
		local wb = vim.wo[win].winbar
		if wb == "" then
			return ""
		end
		return vim.api.nvim_eval_statusline(wb, { winid = win, use_winbar = true }).str
	end

	local base = vim.fn.resolve(vim.fn.tempname())
	local proj = base .. "/myproj"
	local other = base .. "/other"
	vim.fn.mkdir(proj, "p")
	vim.fn.mkdir(other, "p")
	local file = proj .. "/a.txt"
	vim.fn.writefile({ "x" }, file)

	vim.cmd.cd(proj)
	vim.cmd.edit(file)
	local main_win = vim.api.nvim_get_current_win()

	it("通常のファイルを開くと winbar に cwd の名前が出る", function()
		eq(vim.wo.winbar, rp.WINBAR)
		eq(vim.trim(rendered()), "myproj")
	end)

	it(":cd すると表示が追従する", function()
		vim.cmd.cd(other)
		eq(vim.trim(rendered()), "other")
		vim.cmd.cd(proj)
	end)

	it(":lcd したウィンドウだけ表示が変わる", function()
		vim.cmd.split()
		local w2 = vim.api.nvim_get_current_win()
		vim.cmd.lcd(other)
		eq(vim.trim(rendered(w2)), "other")
		eq(vim.trim(rendered(main_win)), "myproj")
		vim.cmd.close()
	end)

	it("ヘルプには出ない", function()
		vim.cmd.help("winbar")
		eq(vim.wo.winbar, "")
		vim.cmd.close()
	end)

	it("ターミナルには出ない", function()
		vim.cmd.new()
		vim.cmd.terminal()
		eq(vim.bo.buftype, "terminal")
		eq(vim.wo.winbar, "")
		vim.cmd("bwipeout!")
	end)

	it("nofile のスクラッチバッファには出ない", function()
		vim.cmd.new()
		vim.bo.buftype = "nofile"
		eq(vim.wo.winbar, "")
		vim.cmd.close()
	end)

	it("oil（ファイル一覧）にも出る", function()
		vim.cmd.split()
		vim.cmd("Oil " .. vim.fn.fnameescape(proj))
		vim.wait(1000, function()
			return vim.bo.filetype == "oil"
		end)
		eq(vim.bo.filetype, "oil")
		eq(vim.wo.winbar, rp.WINBAR)
		eq(vim.trim(rendered()), "myproj")
		vim.cmd.close()
	end)

	-- 別の nvim を `nvim <dir>` / `nvim .` などで起動し、起動後の cwd・filetype・winbar の描画を見る
	local function launch(args, cwd)
		local out = vim.fn.tempname()
		local probe = (
			[[au VimEnter * ++once ++nested lua vim.wait(1000, function() return vim.bo.filetype == "oil" end); ]]
			.. [[local w = vim.api.nvim_get_current_win(); local wb = vim.wo[w].winbar; ]]
			.. [[vim.fn.writefile({ vim.fn.getcwd(), vim.bo.filetype, ]]
			.. [[wb ~= "" and vim.api.nvim_eval_statusline(wb, { winid = w, use_winbar = true }).str or "" }, %q); ]]
			.. [[vim.cmd("qa!")]]
		):format(out)
		local cmd = { vim.v.progpath, "--headless", "-c", probe }
		vim.list_extend(cmd, args)
		vim.system(cmd, { cwd = cwd }):wait(10000)
		return vim.fn.filereadable(out) == 1 and vim.fn.readfile(out) or {}
	end

	it("別の場所から nvim <dir> で起動すると、そのディレクトリに cd して oil に名前が出る", function()
		local r = launch({ proj }, other)
		eq(r[1], proj)
		eq(r[2], "oil")
		eq(vim.trim(r[3] or ""), "myproj")
	end)

	it("相対パスの nvim <dir> でも同じ", function()
		local r = launch({ "myproj" }, base)
		eq(r[1], proj)
		eq(vim.trim(r[3] or ""), "myproj")
	end)

	it("nvim . はその場所のまま", function()
		local r = launch({ "." }, proj)
		eq(r[1], proj)
		eq(vim.trim(r[3] or ""), "myproj")
	end)

	it("nvim <file> では cd しない", function()
		local r = launch({ file }, other)
		eq(r[1], other)
		eq(vim.trim(r[3] or ""), "other")
	end)

	it("フロートには出ない", function()
		local buf = vim.api.nvim_create_buf(false, false)
		local fw = vim.api.nvim_open_win(buf, true, { relative = "editor", row = 1, col = 1, width = 10, height = 2 })
		vim.cmd.edit(file)
		eq(vim.wo[fw].winbar, "")
		vim.api.nvim_win_close(fw, true)
	end)

	it("通常ファイルのウィンドウには出たまま", function()
		eq(vim.wo[main_win].winbar, rp.WINBAR)
	end)

	print(("%d passed, %d failed"):format(passed, failed))
	vim.fn.delete(base, "rf")
	if failed > 0 then
		vim.cmd("cq!")
	else
		vim.cmd("qa!")
	end
end

if vim.v.vim_did_enter == 1 then
	run()
else
	vim.api.nvim_create_autocmd("VimEnter", { once = true, nested = true, callback = run })
end
