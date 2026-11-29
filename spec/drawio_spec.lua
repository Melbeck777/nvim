-- spec/drawio_spec.lua
-- config.drawio の純粋関数のテスト。docs/adr/0005, 0006
-- 実行: nvim --headless -u NONE -l spec/drawio_spec.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
package.path = root .. "/lua/?.lua;" .. package.path

local d = require("config.drawio")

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

-- is_target -------------------------------------------------------------
it("is_target: .drawio と .drawio.svg が対象", function()
	eq(d.is_target("/a/b.drawio"), true)
	eq(d.is_target("/a/b.drawio.svg"), true)
end)
it("is_target: .drawio.png・ただの .svg・.drawio.bak は対象外", function()
	eq(d.is_target("/a/b.drawio.png"), false)
	eq(d.is_target("/a/b.svg"), false)
	eq(d.is_target("/a/b.drawio.bak"), false)
end)

-- parse_pages -----------------------------------------------------------
it("parse_pages: diagram の name をページ順に返す", function()
	local xml = [[<mxfile host="x">
  <diagram id="a" name="Process1"><mxGraphModel/></diagram>
  <diagram id="b" name="System"><mxGraphModel/></diagram>
  <diagram id="c" name="Page-3"><mxGraphModel/></diagram>
</mxfile>]]
	eq(d.parse_pages(xml), { "Process1", "System", "Page-3" })
end)
it("parse_pages: 日本語の名前とエンティティを戻す", function()
	eq(d.parse_pages([[<diagram name="ページ1 &amp; 図"/>]]), { "ページ1 & 図" })
end)
it("parse_pages: name が無いページは Page-N", function()
	eq(d.parse_pages([[<diagram id="a">x</diagram><diagram id="b" name="B">y</diagram><diagram>z</diagram>]]), {
		"Page-1",
		"B",
		"Page-3",
	})
end)
it("parse_pages: 圧縮されたページ（中身が base64）でも名前は取れる", function()
	eq(d.parse_pages([[<mxfile><diagram id="x" name="P">7VnbbqMw</diagram></mxfile>]]), { "P" })
end)
it("parse_pages: .drawio.svg の content 属性（エスケープ済み XML）から取る", function()
	local svg = [[<svg xmlns="http://www.w3.org/2000/svg" content="&lt;mxfile&gt;&lt;diagram id=&quot;a&quot; name=&quot;Page-1&quot;&gt;x&lt;/diagram&gt;&lt;diagram id=&quot;b&quot; name=&quot;二&quot;&gt;y&lt;/diagram&gt;&lt;/mxfile&gt;"><g/></svg>]]
	eq(d.parse_pages(svg), { "Page-1", "二" })
end)
it("parse_pages: diagram が無ければ 1 ページ扱い", function()
	eq(d.parse_pages(""), { "Page-1" })
end)

-- unescape --------------------------------------------------------------
it("unescape: 名前つき・数値文字参照", function()
	eq(d.unescape("&lt;a&gt; &quot;b&quot; &#65;&#x42; &amp;lt; &unknown;"), '<a> "b" AB &lt; &unknown;')
end)

-- find_exe --------------------------------------------------------------
local function fake(present)
	return {
		executable = function(p)
			return present[p] == true
		end,
		exepath = function(n)
			return present["PATH:" .. n] or ""
		end,
	}
end

it("find_exe: PATH の drawio を最優先", function()
	local f = fake({ ["PATH:drawio"] = "/opt/homebrew/bin/drawio", ["/opt/homebrew/bin/drawio"] = true })
	f.os, f.env = "mac", { HOME = "/Users/u" }
	eq(d.find_exe(f), "/opt/homebrew/bin/drawio")
end)
it("find_exe: 明示した exe があればそれ", function()
	local f = fake({ ["/x/draw.io"] = true, ["PATH:drawio"] = "/y/drawio", ["/y/drawio"] = true })
	f.os, f.env, f.exe = "mac", {}, "/x/draw.io"
	eq(d.find_exe(f), "/x/draw.io")
end)
it("find_exe: macOS は /Applications のアプリ", function()
	local f = fake({ ["/Applications/draw.io.app/Contents/MacOS/draw.io"] = true })
	f.os, f.env = "mac", { HOME = "/Users/u" }
	eq(d.find_exe(f), "/Applications/draw.io.app/Contents/MacOS/draw.io")
end)
it("find_exe: macOS は ~/Applications も見る", function()
	local f = fake({ ["/Users/u/Applications/draw.io.app/Contents/MacOS/draw.io"] = true })
	f.os, f.env = "mac", { HOME = "/Users/u" }
	eq(d.find_exe(f), "/Users/u/Applications/draw.io.app/Contents/MacOS/draw.io")
end)
it("find_exe: Windows は Program Files → LOCALAPPDATA", function()
	local f = fake({ ["C:\\Users\\u\\AppData\\Local\\Programs\\draw.io\\draw.io.exe"] = true })
	f.os, f.env = "win", { ProgramFiles = "C:\\Program Files", LOCALAPPDATA = "C:\\Users\\u\\AppData\\Local" }
	eq(d.find_exe(f), "C:\\Users\\u\\AppData\\Local\\Programs\\draw.io\\draw.io.exe")
	local g = fake({ ["C:\\Program Files\\draw.io\\draw.io.exe"] = true })
	g.os, g.env = "win", { ProgramFiles = "C:\\Program Files" }
	eq(d.find_exe(g), "C:\\Program Files\\draw.io\\draw.io.exe")
end)
it("find_exe: Linux は /opt/drawio/drawio", function()
	local f = fake({ ["/opt/drawio/drawio"] = true })
	f.os, f.env = "linux", {}
	eq(d.find_exe(f), "/opt/drawio/drawio")
end)
it("find_exe: どこにも無ければ nil", function()
	local f = fake({})
	f.os, f.env = "mac", { HOME = "/Users/u" }
	eq(d.find_exe(f), nil)
end)

-- cache_path / export_args ----------------------------------------------
it("cache_path: ファイル・ページ・更新時刻ごとに別名", function()
	local a = d.cache_path("/a/x.drawio", 1, 100, "/c")
	eq(a:match("^/c/%x+%-p1%-100%.png$") ~= nil, true)
	eq(a ~= d.cache_path("/a/x.drawio", 2, 100, "/c"), true)
	eq(a ~= d.cache_path("/a/x.drawio", 1, 101, "/c"), true)
	eq(a ~= d.cache_path("/a/y.drawio", 1, 100, "/c"), true)
	eq(a, d.cache_path("/a/x.drawio", 1, 100, "/c"))
end)
it("export_args: draw.io CLI の PNG 書き出し引数", function()
	eq(d.export_args("drawio", "/a/x.drawio", 2, "/c/o.png", { scale = 2, border = 10 }), {
		"drawio",
		"--export",
		"--format",
		"png",
		"--page-index",
		"2",
		"--scale",
		"2",
		"--border",
		"10",
		"--output",
		"/c/o.png",
		"/a/x.drawio",
	})
end)

-- png_size / is_blank_size ---------------------------------------------
local function png_header(w, h)
	local function u32(n)
		return string.char(math.floor(n / 16777216) % 256, math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256)
	end
	return "\137PNG\r\n\26\n" .. u32(13) .. "IHDR" .. u32(w) .. u32(h)
end

it("png_size: IHDR から幅・高さを読む", function()
	eq({ d.png_size(png_header(659, 965)) }, { 659, 965 })
	eq({ d.png_size(png_header(70000, 1)) }, { 70000, 1 })
end)
it("png_size: PNG でない・短いときは nil", function()
	eq(d.png_size("GIF89a......................"), nil)
	eq(d.png_size(png_header(1, 1):sub(1, 20)), nil)
	eq(d.png_size(""), nil)
end)
it("is_blank_size: 余白だけ（border 10・scale 2 なら 44px 以下）を空とみなす", function()
	local cfg = { scale = 2, border = 10 }
	eq(d.is_blank_size(42, 42, cfg), true)
	eq(d.is_blank_size(44, 44, cfg), true)
	eq(d.is_blank_size(45, 42, cfg), false)
	eq(d.is_blank_size(659, 965, cfg), false)
end)

-- export（CLI はモック） --------------------------------------------------
local tmp = vim.fn.tempname()
vim.fn.mkdir(tmp, "p")
local src = tmp .. "/x.drawio"
vim.fn.writefile({ '<mxfile><diagram name="A"/></mxfile>' }, src)
d.config.cache_dir = tmp .. "/cache"
local orig_find = d.find_exe
d.find_exe = function()
	return "/fake/drawio"
end

it("export: CLI を呼んで書き出し先を返し、2 回目は呼ばずに再利用する", function()
	local calls = {}
	d.system = function(args, _, on_exit)
		calls[#calls + 1] = args
		vim.fn.writefile({ "png" }, args[#args - 1])
		on_exit({ code = 0, stdout = "", stderr = "" })
	end
	local got
	d.export(src, 1, function(out, err)
		got = { out = out, err = err }
	end)
	vim.wait(1000, function()
		return got ~= nil
	end)
	eq(got.err, nil)
	eq(vim.uv.fs_stat(got.out) ~= nil, true)
	eq(#calls, 1)
	eq(calls[1][1], "/fake/drawio")
	local again
	d.export(src, 1, function(out)
		again = out
	end)
	eq(again, got.out)
	eq(#calls, 1)
end)

it("export: 書き出し先ディレクトリは本人だけが読める 0700", function()
	eq(bit.band(vim.uv.fs_stat(d.config.cache_dir).mode, tonumber("777", 8)), tonumber("700", 8))
end)

it("ensure_cache_dir: 既にある 0755 のディレクトリも 0700 に直す", function()
	local dir = tmp .. "/old-cache"
	vim.fn.mkdir(dir, "p", tonumber("755", 8))
	vim.uv.fs_chmod(dir, tonumber("755", 8))
	d.ensure_cache_dir(dir)
	eq(bit.band(vim.uv.fs_stat(dir).mode, tonumber("777", 8)), tonumber("700", 8))
end)

it("export_args: パスは 1 つの引数として渡す（空白・記号・先頭 - を含んでも分割・解釈されない）", function()
	local args = d.export_args("/x/drawio", "/a/my file;rm -rf $HOME.drawio", 1, "/c/o.png", { scale = 2, border = 10 })
	eq(args[#args], "/a/my file;rm -rf $HOME.drawio")
	eq(#args, 13)
end)

it("export: 元ファイルが更新されたら書き出し直し、古い PNG を消す", function()
	local first
	d.export(src, 1, function(out)
		first = out
	end)
	vim.uv.fs_utime(src, os.time() + 100, os.time() + 100)
	local second
	d.export(src, 1, function(out)
		second = out
	end)
	vim.wait(1000, function()
		return second ~= nil
	end)
	eq(second ~= first, true)
	eq(vim.uv.fs_stat(first), nil)
end)

it("export: CLI が失敗したらエラーを返す", function()
	d.system = function(_, _, on_exit)
		on_exit({ code = 1, stdout = "", stderr = "boom" })
	end
	local got
	d.export(src, 2, function(out, err)
		got = { out = out, err = err }
	end)
	vim.wait(1000, function()
		return got ~= nil
	end)
	eq(got.out, nil)
	eq(got.err:find("boom", 1, true) ~= nil, true)
end)

it("export: draw.io が無ければインストール方法を返す", function()
	d.find_exe = function()
		return nil
	end
	local got
	d.export(src, 1, function(out, err)
		got = { out = out, err = err }
	end)
	eq(got.out, nil)
	eq(got.err:find("brew install --cask drawio", 1, true) ~= nil, true)
end)

d.find_exe = orig_find
vim.fn.delete(tmp, "rf")
print(("drawio_spec: %d passed, %d failed"):format(passed, failed))
if failed > 0 then
	os.exit(1)
end
