-- spec/git_hunk_setup_spec.lua
-- git の変更箇所への移動（gitsigns.nvim + config.git_hunk）の確認。docs/adr/0007
-- 設定一式（init.lua）を読み込んだ状態で実行する。worktree の設定を試すときは XDG_CONFIG_HOME で差し替える（docs/testRule.md）:
--   nvim --headless "+luafile spec/git_hunk_setup_spec.lua"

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

local function maparg(lhs)
	return vim.fn.maparg(vim.keycode(lhs), "n", false, true)
end

-- 一時リポジトリ: main に 20 行のファイル → feature ブランチで 3 行目をコミット、
-- 10 行目をステージ、15 行目を未ステージで変更
local dir = vim.fn.resolve(vim.fn.tempname())
vim.fn.mkdir(dir, "p")
local function git(...)
	local r = vim.system({ "git", "-C", dir, "-c", "user.name=t", "-c", "user.email=t@example.com", ... }):wait()
	assert(r.code == 0, r.stderr)
end
local file = dir .. "/a.txt"
local lines = {}
for i = 1, 20 do
	lines[i] = "line " .. i
end
git("init", "-q", "-b", "main")
vim.fn.writefile(lines, file)
git("add", ".")
git("commit", "-q", "-m", "init")
git("switch", "-q", "-c", "feature")
lines[3] = "committed on feature"
vim.fn.writefile(lines, file)
git("commit", "-q", "-am", "feature")
lines[10] = "staged"
vim.fn.writefile(lines, file)
git("add", ".")
lines[15] = "unstaged"
vim.fn.writefile(lines, file)

vim.cmd.cd(dir)
vim.cmd.edit(file)
local buf = vim.api.nvim_get_current_buf()

-- gitsigns が計算した hunk の開始行（未ステージ / ステージ済み）。計算中は nil
local function starts(staged)
	local c = require("gitsigns.cache").cache[vim.api.nvim_get_current_buf()]
	local hunks = c and (staged and c.hunks_staged or c.hunks)
	if not hunks then
		return nil
	end
	local r = {}
	for _, h in ipairs(hunks) do
		table.insert(r, h.added.start)
	end
	table.sort(r)
	return r
end

-- 差分の計算が期待どおりになるまで待つ（staged が nil ならステージ済みは見ない）
local function wait_hunks(unstaged, staged)
	return vim.wait(5000, function()
		return vim.deep_equal(starts(false), unstaged) and (staged == nil or vim.deep_equal(starts(true), staged))
	end)
end

local attached = wait_hunks({ 15 }, { 10 })

-- キーの callback を呼び、カーソル行が変わるまで待つ
local function press(lhs, from)
	vim.api.nvim_win_set_cursor(0, { from, 0 })
	maparg(lhs).callback()
	vim.wait(2000, function()
		return vim.fn.line(".") ~= from
	end)
	return vim.fn.line(".")
end

it("git 管理下のファイルを開くと gitsigns が attach する", function()
	assert(vim.b.gitsigns_status_dict and attached, "gitsigns が attach しない / hunk が取れない")
end)

it("]c / [c・<Space>gl・<Space>gm がバッファローカルに設定される", function()
	for _, lhs in ipairs({ "]c", "[c", "<Space>gl", "<Space>gm" }) do
		local m = maparg(lhs)
		eq(m.buffer, 1)
		assert(m.desc and m.desc:find("^Git:"), lhs .. " の desc が無い")
	end
end)

it("既定（未コミットの変更）ではステージ済みも含めて ]c で順に移動する", function()
	eq(press("]c", 1), 10)
	eq(press("]c", 10), 15)
end)

it("[c で前の変更箇所へ戻る", function()
	eq(press("[c", 15), 10)
end)

it("<Space>gl でリポジトリ全体の変更箇所が quickfix に入る", function()
	vim.fn.setqflist({}, "r")
	maparg("<Space>gl").callback()
	vim.wait(3000, function()
		return #vim.fn.getqflist() > 0
	end)
	local qf = vim.fn.getqflist()
	assert(#qf > 0, "quickfix が空")
	eq(vim.fn.fnamemodify(vim.fn.bufname(qf[1].bufnr), ":t"), "a.txt")
	-- :edit し直すと gitsigns が付け直しになるので、バッファを切り替えるだけにする
	vim.cmd.cclose()
	vim.api.nvim_set_current_buf(buf)
end)

it("<Space>gm で main との差分になり、ブランチでコミットした 3 行目にも飛べる", function()
	maparg("<Space>gm").callback()
	eq(require("config.git_hunk").state.base, "main")
	assert(wait_hunks({ 3, 10, 15 }), "main との差分にならない: " .. vim.inspect(starts(false)))
	eq(press("]c", 1), 3)
end)

it("もう一度 <Space>gm で既定に戻る", function()
	maparg("<Space>gm").callback()
	eq(require("config.git_hunk").state.base, nil)
	assert(wait_hunks({ 15 }, { 10 }), "既定の差分に戻らない: " .. vim.inspect(starts(false)))
	eq(press("]c", 1), 10)
end)

it("diff モードでは Vim 標準の ]c に任せる（gitsigns の hunk 移動をしない）", function()
	local called = false
	local gs = require("gitsigns")
	local orig = gs.nav_hunk
	gs.nav_hunk = function()
		called = true
	end
	vim.wo.diff = true
	pcall(maparg("]c").callback)
	vim.wo.diff = false
	gs.nav_hunk = orig
	eq(called, false)
end)

vim.fn.delete(dir, "rf")
print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then
	vim.cmd("cq!")
else
	vim.cmd("qa!")
end
