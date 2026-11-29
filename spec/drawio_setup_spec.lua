-- spec/drawio_setup_spec.lua
-- .drawio を開いたときの動き（ビューアへの切り替え・キー・XML の保護）。docs/adr/0006
-- 設定一式（init.lua）を読み込んだ状態で実行する。draw.io の CLI はモックし、assets/transplant.png を書き出し結果として使う:
--   nvim --headless "+luafile spec/drawio_setup_spec.lua"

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

local function eq(actual, expected, msg)
	if not vim.deep_equal(actual, expected) then
		error(("\nexpected: %s\n  actual: %s\n%s"):format(vim.inspect(expected), vim.inspect(actual), msg or ""), 2)
	end
end

local function maparg(lhs)
	return vim.fn.maparg(vim.keycode(lhs), "n", false, true)
end

local d = require("config.drawio")
local png = vim.fn.stdpath("config") .. "/assets/transplant.png"
local tmp = vim.fn.tempname()
vim.fn.mkdir(tmp, "p")
tmp = vim.fn.resolve(tmp) -- macOS の /var → /private/var をそろえる
d.config.cache_dir = tmp .. "/cache"

local present = true
local orig_find = d.find_exe
d.find_exe = function()
	return present and "/fake/drawio" or nil
end
local calls = {}
d.system = function(args, _, on_exit)
	calls[#calls + 1] = args
	if args[2] == "--export" then
		vim.fn.writefile(vim.fn.readblob(png), args[#args - 1], "b")
		on_exit({ code = 0, stdout = "", stderr = "" })
	end
end
local notes = {}
local orig_notify = vim.notify
vim.notify = function(msg, level)
	notes[#notes + 1] = { msg = msg, level = level }
end

local xml = {
	'<mxfile host="x">',
	'  <diagram id="a" name="Process1"><mxGraphModel><root><mxCell id="0"/></root></mxGraphModel></diagram>',
	'  <diagram id="b" name="System"><mxGraphModel><root><mxCell id="0"/></root></mxGraphModel></diagram>',
	"</mxfile>",
}
local src = tmp .. "/sim.drawio"
vim.fn.writefile(xml, src)

local function exports()
	return vim.tbl_filter(function(a)
		return a[2] == "--export"
	end, calls)
end

local function wait_viewer()
	vim.wait(1000, function()
		return vim.b.drawio_src ~= nil
	end)
end

vim.cmd.edit(src)
local src_buf = vim.fn.bufnr(src)
wait_viewer()

it("setup は init.lua から呼ばれている（autocmd がある）", function()
	eq(#vim.api.nvim_get_autocmds({ group = "config.drawio" }) > 0, true)
end)

it(".drawio を開くとウィンドウが図のビューアに切り替わる", function()
	local cur = vim.api.nvim_get_current_buf()
	eq(cur ~= src_buf, true)
	eq(vim.b[cur].drawio_src, src_buf)
	eq(vim.api.nvim_buf_get_name(cur), "drawio://" .. src)
	-- winbar（root_path）があると画像の位置がずれるので、ビューア（nofile）には付かないこと
	eq(vim.wo.winbar, "")
end)

it("1 ページ目を書き出す", function()
	local e = exports()
	eq(#e >= 1, true)
	eq(e[1][#e[1]], src)
	eq(e[1][6], "1")
	eq(vim.b.drawio_page, "1/2 Process1")
end)

it("元の XML バッファは変更されない", function()
	eq(vim.api.nvim_buf_get_lines(src_buf, 0, -1, false), xml)
	eq(vim.bo[src_buf].modified, false)
end)

it("ビューアにキーが付いている", function()
	for _, lhs in ipairs({ "<leader>dx", "<leader>de", "<leader>dp", "]p", "[p" }) do
		eq(maparg(lhs).buffer, 1)
	end
end)

it("]p で次のページ、もう一度で 1 ページ目に戻る", function()
	maparg("]p").callback()
	eq(vim.b.drawio_page, "2/2 System")
	eq(exports()[#exports()][6], "2")
	maparg("]p").callback()
	eq(vim.b.drawio_page, "1/2 Process1")
	maparg("[p").callback()
	eq(vim.b.drawio_page, "2/2 System")
end)

it("<leader>dx で XML に切り替わり、もう一度で図に戻る", function()
	maparg("<leader>dx").callback()
	eq(vim.api.nvim_get_current_buf(), src_buf)
	eq(maparg("<leader>dx").buffer, 1)
	maparg("<leader>dx").callback()
	eq(vim.b.drawio_src, src_buf)
end)

it("XML に切り替えたとき・ビューアが外れたときは端末の画像を消す（文字に重ならない）", function()
	local P = Snacks.image.placement
	local orig_clean = P.clean
	local cleaned = {}
	P.clean = function(b)
		cleaned[#cleaned + 1] = b
	end
	local viewer = vim.api.nvim_get_current_buf()
	eq(vim.b[viewer].drawio_src, src_buf)
	maparg("<leader>dx").callback()
	eq(vim.tbl_contains(cleaned, viewer), true)
	eq(d._states[src_buf].shown, nil)
	-- 図に戻すと貼り直す
	maparg("<leader>dx").callback()
	vim.wait(500, function()
		return d._states[src_buf].shown ~= nil
	end)
	eq(d._states[src_buf].shown ~= nil, true)
	-- :enew などでビューアが外れたときも消す
	cleaned = {}
	vim.cmd.enew()
	eq(vim.tbl_contains(cleaned, viewer), true)
	P.clean = orig_clean
	vim.cmd.buffer(viewer)
end)

it("XML モードで別バッファから戻っても XML のまま", function()
	maparg("<leader>dx").callback()
	vim.cmd.enew()
	vim.cmd.buffer(src_buf)
	vim.wait(100)
	eq(vim.api.nvim_get_current_buf(), src_buf)
	maparg("<leader>dx").callback()
end)

it("<leader>de で draw.io アプリを元ファイルで起動する", function()
	maparg("<leader>de").callback()
	local last = calls[#calls]
	eq(last, { "/fake/drawio", src })
end)

it("元ファイルが更新されたら、戻ったときに書き出し直す", function()
	local n = #exports()
	vim.uv.fs_utime(src, os.time() + 100, os.time() + 100)
	vim.api.nvim_exec_autocmds("FocusGained", { buffer = vim.api.nvim_get_current_buf() })
	vim.wait(500, function()
		return #exports() > n
	end)
	eq(#exports(), n + 1)
end)

it("draw.io が無ければ XML のまま開き、警告を出す", function()
	present = false
	local other = tmp .. "/other.drawio"
	vim.fn.writefile(xml, other)
	notes = {}
	vim.cmd.edit(other)
	vim.wait(100)
	eq(vim.api.nvim_get_current_buf(), vim.fn.bufnr(other))
	local warns = vim.tbl_filter(function(n)
		return n.level == vim.log.levels.WARN
	end, notes)
	eq(#warns, 1, vim.inspect(notes))
	eq(warns[1].msg:find("brew install --cask drawio", 1, true) ~= nil, true)
	eq(maparg("<leader>dx").buffer, 1)
	present = true
end)

it("ただの .svg や .xml は対象外", function()
	local f = tmp .. "/plain.xml"
	vim.fn.writefile(xml, f)
	vim.cmd.edit(f)
	vim.wait(100)
	eq(vim.api.nvim_get_current_buf(), vim.fn.bufnr(f))
	eq(vim.fn.maparg(vim.keycode("<leader>dx"), "n", false, true).buffer, nil)
end)

it("snacks の画像位置の補正: ビューアの描画中だけ relative=editor、他のバッファは変えない", function()
	local P = require("snacks.image.placement")
	eq(P._drawio_patched, true)
	local style = Snacks.config.styles.snacks_image
	local before = style.relative
	eq(before ~= "editor", true)
	-- 元の render_fallback を記録用に差し替えてからパッチを当て直し、呼ばれた時点の relative を見る
	local saved = P.render_fallback
	local seen = {}
	P._drawio_patched = nil
	P.render_fallback = function(self)
		seen[#seen + 1] = { buf = self.buf, rel = Snacks.config.styles.snacks_image.relative }
	end
	d.patch_snacks_placement()
	local viewer = d._states[src_buf].viewer
	local plain = vim.api.nvim_create_buf(false, true)
	P.render_fallback({ buf = viewer }, {})
	P.render_fallback({ buf = plain }, {})
	P.render_fallback, P._drawio_patched = saved, true
	eq(seen, { { buf = viewer, rel = "editor" }, { buf = plain, rel = before } })
	eq(style.relative, before)
end)

it("空のページ（余白だけの小さな画像）は「空です」と文字で出す", function()
	local orig_system = d.system
	d.system = function(args, _, on_exit)
		calls[#calls + 1] = args
		-- 42x42 の PNG ヘッダだけ書く（draw.io が空ページを書き出したときの大きさ）
		local hdr = "\137PNG\r\n\26\n\0\0\0\13IHDR\0\0\0\42\0\0\0\42"
		local fd = assert(io.open(args[#args - 1], "wb"))
		fd:write(hdr)
		fd:close()
		on_exit({ code = 0, stdout = "", stderr = "" })
	end
	local blank = tmp .. "/blank.drawio"
	vim.fn.writefile({ '<mxfile><diagram name="Empty"><mxGraphModel/></diagram></mxfile>' }, blank)
	vim.cmd.edit(blank)
	vim.wait(1000, function()
		return (vim.api.nvim_buf_get_lines(0, 0, 1, false)[1] or ""):find("空です") ~= nil
	end)
	eq(vim.b.drawio_src, vim.fn.bufnr(blank))
	eq(vim.api.nvim_buf_get_lines(0, 0, 1, false)[1], "ページ 1/1 Empty は空です（図がありません）")
	d.system = orig_system
end)

it("元バッファを消すとビューアも消える", function()
	local viewer = d._states[src_buf].viewer
	vim.cmd("bwipeout! " .. src_buf)
	vim.wait(200, function()
		return not vim.api.nvim_buf_is_valid(viewer)
	end)
	eq(vim.api.nvim_buf_is_valid(viewer), false)
end)

vim.notify = orig_notify
d.find_exe = orig_find
vim.fn.delete(tmp, "rf")
print(("drawio_setup_spec: %d passed, %d failed"):format(passed, failed))
vim.cmd(failed == 0 and "qa!" or "cq!")
