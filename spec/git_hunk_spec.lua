-- spec/git_hunk_spec.lua
-- 実行: nvim --headless -u NONE -l spec/git_hunk_spec.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
package.path = root .. "/lua/?.lua;" .. package.path

local gh = require("config.git_hunk")

local passed, failed = 0, 0
local function it(name, fn)
	gh.state.base = nil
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

local function only(...)
	local set = {}
	for _, r in ipairs({ ... }) do
		set[r] = true
	end
	return function(ref)
		return set[ref] == true
	end
end

-- change_base の呼び出しと通知を記録する偽物。fail_with を入れると change_base(base) が失敗する
local fail_with = nil
local function fakes(exists)
	local calls, msgs = {}, {}
	return {
		gitsigns = {
			change_base = function(base, global, cb)
				table.insert(calls, { base = base, global = global })
				if cb then
					cb(base and fail_with or nil)
				end
			end,
		},
		exists = exists,
		notify = function(msg, level)
			table.insert(msgs, { msg = msg, level = level })
		end,
	}, calls, msgs
end

it("pick_base: main があれば main", function()
	eq(gh.pick_base(only("main", "master")), "main")
end)

it("pick_base: main が無ければ master", function()
	eq(gh.pick_base(only("master")), "master")
end)

it("pick_base: ローカルに無ければ origin/main", function()
	eq(gh.pick_base(only("origin/main", "origin/master")), "origin/main")
end)

it("pick_base: どれも無ければ nil", function()
	eq(gh.pick_base(only()), nil)
end)

it("toggle_base: 既定 → main → 既定 と切り替わり、全バッファ共通で change_base する", function()
	local deps, calls, msgs = fakes(only("main"))
	eq(gh.toggle_base(deps), "main")
	eq(gh.state.base, "main")
	eq(gh.toggle_base(deps), nil)
	eq(gh.state.base, nil)
	eq(calls, { { base = "main", global = true }, { base = nil, global = true } })
	eq(msgs[1].msg, "git 比較対象: main")
	eq(msgs[2].msg, "git 比較対象: 既定（未コミットの変更）")
end)

it("toggle_base: main / master が無ければ警告だけで状態は変えない", function()
	local deps, calls, msgs = fakes(only())
	eq(gh.toggle_base(deps), nil)
	eq(gh.state.base, nil)
	eq(calls, {})
	eq(msgs[1].level, vim.log.levels.WARN)
end)

it("toggle_base: gitsigns 側で切替に失敗したら既定に戻してエラーを通知する", function()
	fail_with = "fatal: bad revision"
	local deps, calls, msgs = fakes(only("main"))
	gh.toggle_base(deps)
	fail_with = nil
	eq(gh.state.base, nil)
	eq(calls, { { base = "main", global = true }, { base = nil, global = true } })
	eq(msgs[#msgs].level, vim.log.levels.ERROR)
end)

it("ref_exists: 実際の git リポジトリで HEAD はある・存在しない ref は無い", function()
	local dir = vim.fn.tempname()
	vim.fn.mkdir(dir, "p")
	local function git(...)
		local r = vim.system({ "git", "-C", dir, ... }):wait()
		assert(r.code == 0, r.stderr)
	end
	git("init", "-q", "-b", "main")
	vim.fn.writefile({ "a" }, dir .. "/a.txt")
	git("add", ".")
	git("-c", "user.name=t", "-c", "user.email=t@example.com", "commit", "-q", "-m", "init")
	eq(gh.ref_exists("main", dir), true)
	eq(gh.ref_exists("master", dir), false)
	vim.fn.delete(dir, "rf")
end)

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then
	os.exit(1)
end
