-- spec/root_path_spec.lua
-- 実行: nvim --headless -u NONE -l spec/root_path_spec.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
package.path = root .. "/lua/?.lua;" .. package.path

local rp = require("config.root_path")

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

local HOME = "/Users/me"

it("label: 末尾のディレクトリ名を返す", function()
	eq(rp.label("/Users/me/ghq/github.com/Melbeck777/nvim", HOME), "nvim")
end)
it("label: 末尾のスラッシュは無視する", function()
	eq(rp.label("/Users/me/work/", HOME), "work")
end)
it("label: ルート / はそのまま", function()
	eq(rp.label("/", HOME), "/")
end)
it("label: ホームは ~", function()
	eq(rp.label("/Users/me", HOME), "~")
	eq(rp.label("/Users/me/", HOME .. "/"), "~")
end)
it("label: home 未指定ならディレクトリ名", function()
	eq(rp.label("/Users/me", nil), "me")
end)
it("label: Windows のパス", function()
	eq(rp.label([[C:\Users\me\proj]], nil), "proj")
end)
it("label: 空は空", function()
	eq(rp.label("", HOME), "")
end)
it("label: 名前に % を含んでもそのまま（winbar は %{} で再評価しない）", function()
	eq(rp.label("/tmp/100%done", HOME), "100%done")
end)
it("should_show: 通常ファイルのみ", function()
	eq(rp.should_show("", "/a/b.txt", false), true)
	eq(rp.should_show("", "", false), true) -- 無名の新規バッファ
	eq(rp.should_show("", "/a/b.txt", true), false)
	eq(rp.should_show("nofile", "", false), false)
	eq(rp.should_show("terminal", "term://~//123:zsh", false), false)
	eq(rp.should_show("help", "/x/doc/options.txt", false), false)
end)
it("should_show: oil には出す（buftype が acwrite でも空でも）。フロートの oil には出さない", function()
	eq(rp.should_show("acwrite", "oil:///a/", false), true)
	eq(rp.should_show("", "oil:///Users/me/", false), true)
	eq(rp.should_show("acwrite", "oil:///a/", true), false)
end)
it("should_show: oil 以外のスキーム付きの名前は buftype が空でも出さない", function()
	eq(rp.should_show("", "fugitive:///repo/.git//0/a.lua", false), false)
	eq(rp.should_show("", [[C:\Users\me\a.txt]], false), true)
end)

local function isdir(p)
	return p == "proj" or p == "/abs/dir"
end
local function abspath(p)
	return p:sub(1, 1) == "/" and p or ("/cwd/" .. p)
end
it("startup_dir: 引数がディレクトリ 1 つならその絶対パス", function()
	eq(rp.startup_dir({ "proj" }, isdir, abspath), "/cwd/proj")
	eq(rp.startup_dir({ "/abs/dir" }, isdir, abspath), "/abs/dir")
end)
it("startup_dir: 引数なし・ファイル・複数なら nil", function()
	eq(rp.startup_dir({}, isdir, abspath), nil)
	eq(rp.startup_dir({ "a.txt" }, isdir, abspath), nil)
	eq(rp.startup_dir({ "proj", "a.txt" }, isdir, abspath), nil)
end)

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then
	os.exit(1)
end
