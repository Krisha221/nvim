-- ============================================================================
-- Lean Windows DevOps IDE  (Neovim 0.11.3+)
-- Location: %LOCALAPPDATA%\nvim\init.lua
--
-- System prerequisites:
--   Git, PowerShell 7 (or 5.1), Node.js/npm, Python 3, Go, Terraform CLI,
--   ripgrep (Telescope grep), and a C compiler (Treesitter parsers).
--
-- FIRST RUN:  open nvim, wait for lazy.nvim to install, then run
--             :MasonToolsInstall   (installs LSPs/formatters/linters once)
--
-- IN-EDITOR HELP:
--   <leader>?   full shortcut guide + resource playbook (floating window)
--   <space>     which-key popup (every mapping below has a description)
--   :Features   turn whole features / language servers on or off
--   <leader>mm  live resource monitor (nvim + every child process)
--
-- HOW THIS CONFIG STAYS LIGHT
--   * Every plugin is lazy (loads on a key, command, filetype or event).
--   * Language servers only start when you open a matching file, stop when
--     their last buffer closes, and stop after N minutes without focus.
--   * lua_ls is tuned (no workspace-wide diagnostics, small preload, lazydev).
--   * Big files skip Treesitter, syntax, LSP, completion and linting.
--   * Unused built-in plugins and language providers are disabled.
-- ============================================================================

vim.loader.enable() -- cache compiled Lua modules: faster startup, less parsing

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- nvim-tree replaces netrw
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- Language providers you don't use: skipping them avoids spawning
-- python/node/perl/ruby just to check if they exist.
vim.g.loaded_python3_provider = 0
vim.g.loaded_node_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0

local map = vim.keymap.set
local function cmd(command)
	return "<cmd>" .. command .. "<CR>"
end
local is_win = vim.fn.has("win32") == 1

-- ============================================================================
-- 0. FEATURE SWITCHES
-- ----------------------------------------------------------------------------
-- Two ways to change these:
--   1. Edit the defaults below (permanent, part of your config).
--   2. Run :Features (or <leader>mf) and pick one. Your choice is saved in
--      <stdpath("data")>\features.json and overrides the defaults.
--      :FeaturesReset deletes that file.
-- Plugin switches apply after restarting Neovim. A switched-off plugin stays
-- installed (lazy.nvim `cond`), so switching it back on is instant.
-- Server switches apply immediately.
-- ============================================================================
local DEFAULT_FEATURES = {
	-- UI
	colorscheme = true, -- tokyonight (off = built-in "habamax")
	statusline = true, -- lualine (off = built-in statusline)
	which_key = true,
	file_tree = true, -- nvim-tree
	telescope = true,
	todo = true, -- todo-comments highlighting + ]t [t
	animate = true, -- mini.animate smooth scrolling (small CPU cost while scrolling)
	animate_cursor = false, -- also animate the cursor when it jumps

	-- Editing
	treesitter = true,
	completion = "cmp", -- "cmp" (nvim-cmp) | "native" (built-in, 0 plugins) | "off"
	snippets = true, -- friendly-snippets (cmp only)
	format = true, -- conform.nvim
	lint = true, -- nvim-lint
	csv = true, -- csvview.nvim

	-- Tools
	terminal = true, -- toggleterm
	gitsigns = true,
	git_ui = true, -- neogit + diffview
	lsp = true,
	lazydev = true, -- lua_ls loads only the Neovim API you actually require
	trouble = true,
	dap = true,
	nvchad_keys = true, -- NvChad-style shortcuts (<C-s>, <Tab>, <leader>/, <A-v>…)

	-- Tuning
	lsp_idle_minutes = 10, -- stop all servers after N min unfocused (0 = never)
	bigfile_kb = 1024, -- files larger than this open in "light mode"

	-- Language servers allowed to start (each only starts for its filetype)
	servers = {
		lua_ls = true,
		pyright = true,
		bashls = true,
		yamlls = true,
		jsonls = true,
		terraformls = true,
		dockerls = true,
		docker_compose_language_service = true,
		ts_ls = true,
	},
}

-- lspconfig name -> Mason package name (used by :MasonToolsInstall)
local MASON_SERVER = {
	lua_ls = "lua-language-server",
	pyright = "pyright",
	bashls = "bash-language-server",
	yamlls = "yaml-language-server",
	jsonls = "json-lsp",
	terraformls = "terraform-ls",
	dockerls = "dockerfile-language-server",
	docker_compose_language_service = "docker-compose-language-service",
	ts_ls = "typescript-language-server",
}

local features_file = vim.fn.stdpath("data") .. "/features.json"

local function read_overrides()
	local fd = io.open(features_file, "r")
	if not fd then
		return {}
	end
	local ok, data = pcall(vim.json.decode, fd:read("*a"))
	fd:close()
	return (ok and type(data) == "table") and data or {}
end

local function write_overrides(data)
	local fd = io.open(features_file, "w")
	if fd then
		fd:write(vim.json.encode(data))
		fd:close()
	end
end

local F = vim.tbl_deep_extend("force", DEFAULT_FEATURES, read_overrides())

local function enabled_servers()
	local names = {}
	for name, on in pairs(F.servers) do
		if on == true then
			names[#names + 1] = name
		end
	end
	table.sort(names)
	return names
end

-- ============================================================================
-- 1. EDITOR OPTIONS
-- ============================================================================
local opt = vim.opt

-- Line numbers & UI
opt.number = true
opt.relativenumber = true
opt.termguicolors = true
opt.signcolumn = "yes"
opt.cursorline = true
opt.colorcolumn = ""
opt.laststatus = 3
opt.showmode = false
opt.wrap = false
opt.scrolloff = 8
opt.sidescrolloff = 8

-- Indentation
opt.expandtab = true
opt.shiftwidth = 2
opt.tabstop = 2
opt.softtabstop = 2
opt.smartindent = true

-- Files & Undo
opt.swapfile = false
opt.backup = false
opt.undofile = true
opt.undolevels = 10000 -- lower (e.g. 1000) if you edit huge files for hours
opt.confirm = true
opt.shada = "'100,<50,s10,h" -- keep less history in memory/on disk

-- Windows & Splits
opt.splitright = true
opt.splitbelow = true
opt.mouse = "a"

-- Search & Completion
opt.ignorecase = true
opt.smartcase = true
opt.completeopt = { "menu", "menuone", "noselect" }
if F.completion == "native" then
	pcall(function()
		opt.completeopt:append("popup") -- show docs next to the native menu
	end)
end

-- Clipboard: set after startup so the provider lookup doesn't slow startup
vim.schedule(function()
	vim.o.clipboard = "unnamedplus"
end)

-- Timings
opt.updatetime = 250
opt.timeoutlen = 400

-- Per-project config (optional, expert trick): uncomment, then put a
-- .nvim.lua in a project root, e.g. `vim.lsp.enable("pyright", false)`.
-- Neovim asks you to trust each file before it runs.
-- opt.exrc = true

-- ============================================================================
-- 2. WINDOWS POWERSHELL INTEGRATION
-- ============================================================================
local ps = (vim.fn.executable("pwsh.exe") == 1 and "pwsh.exe")
	or (vim.fn.executable("powershell.exe") == 1 and "powershell.exe")

if ps then
	opt.shell = ps
	-- Values from :help shell-powershell. Don't "simplify" these.
	opt.shellcmdflag = "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -Command "
		.. "[Console]::InputEncoding=[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new();"
		.. "$PSDefaultParameterValues['Out-File:Encoding']='utf8';"
		.. "Remove-Alias -Force -ErrorAction SilentlyContinue tee;"
	opt.shellredir = '2>&1 | %%{ "$_" } | Out-File %s; exit $LastExitCode'
	opt.shellpipe = '2>&1 | %%{ "$_" } | tee %s; exit $LastExitCode'
	opt.shellquote = ""
	opt.shellxquote = ""
end

-- Put Mason's tools on PATH ourselves, so Mason itself never has to load
-- at startup just for LSP servers / formatters / linters to be found.
vim.env.PATH = vim.fn.stdpath("data") .. "/mason/bin" .. (is_win and ";" or ":") .. vim.env.PATH

-- ============================================================================
-- 3. AUTOCOMMANDS
-- ============================================================================
local general_group = vim.api.nvim_create_augroup("DevOpsGeneral", { clear = true })

vim.api.nvim_create_autocmd("TextYankPost", {
	group = general_group,
	callback = function()
		vim.hl.on_yank({ timeout = 150 })
	end,
})

vim.api.nvim_create_autocmd("BufReadPost", {
	group = general_group,
	callback = function(event)
		if vim.bo[event.buf].filetype == "gitcommit" then
			return
		end
		local mark = vim.api.nvim_buf_get_mark(event.buf, '"')
		if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(event.buf) then
			pcall(vim.api.nvim_win_set_cursor, 0, mark)
		end
	end,
})

-- Big-file light mode: no Treesitter, syntax, LSP, completion, lint, undo file
vim.api.nvim_create_autocmd("BufReadPre", {
	group = general_group,
	callback = function(event)
		local stat = vim.uv.fs_stat(event.match)
		if stat and stat.size > F.bigfile_kb * 1024 then
			vim.b[event.buf].bigfile = true
			vim.bo[event.buf].undofile = false
		end
	end,
})
vim.api.nvim_create_autocmd("FileType", {
	group = general_group,
	callback = function(event)
		if vim.b[event.buf].bigfile then
			vim.schedule(function()
				if vim.api.nvim_buf_is_valid(event.buf) then
					vim.bo[event.buf].syntax = ""
				end
			end)
		end
	end,
})

-- ============================================================================
-- 4. CORE KEYMAPS (Non-Plugin)
-- ============================================================================

-- Lazy shortcut
map("n", "<leader>l", cmd("Lazy"), { desc = "Open Lazy.nvim" })

-- File & Config Management
map("n", "<leader>w", cmd("write"), { desc = "Save file" })
map("n", "<leader>q", cmd("quit"), { desc = "Quit window" })
map("n", "<leader>v", cmd("edit $MYVIMRC"), { desc = "Open init.lua" })
map("n", "ZZ", cmd("x"), { desc = "Save if changed and quit" })
map("n", "ZQ", cmd("quit!"), { desc = "Quit without saving" })

-- Navigation & Search
map("n", "<leader>nh", cmd("nohlsearch"), { desc = "Clear search highlights" })
map("n", "<C-d>", "<C-d>zz", { desc = "Half-page down (centered)" })
map("n", "<C-u>", "<C-u>zz", { desc = "Half-page up (centered)" })
map("n", "n", "nzzzv", { desc = "Next match (centered)" })
map("n", "N", "Nzzzv", { desc = "Previous match (centered)" })

-- Buffers & Splits
map("n", "<leader>bn", cmd("bnext"), { desc = "Next buffer" })
map("n", "<leader>bp", cmd("bprevious"), { desc = "Previous buffer" })
map("n", "<leader>bd", cmd("bdelete"), { desc = "Close buffer" })
map("n", "<leader>sv", cmd("vsplit"), { desc = "Vertical split" })
map("n", "<leader>sh", cmd("split"), { desc = "Horizontal split" })
map("n", "<leader>sx", cmd("close"), { desc = "Close split" })
map("n", "<C-h>", "<C-w>h", { desc = "Focus left window" })
map("n", "<C-j>", "<C-w>j", { desc = "Focus lower window" })
map("n", "<C-k>", "<C-w>k", { desc = "Focus upper window" })
map("n", "<C-l>", "<C-w>l", { desc = "Focus right window" })

-- Clipboard & Line Moving
map({ "n", "v" }, "<leader>y", '"+y', { desc = "Copy to system clipboard" })
map("n", "<leader>Y", '"+Y', { desc = "Copy line to clipboard" })
map({ "n", "v" }, "<leader>P", '"+p', { desc = "Paste from clipboard" })
map("v", "<leader>p", '"_dP', { desc = "Paste without overwriting register" })
map("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move selection down", silent = true })
map("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move selection up", silent = true })

-- Terminal mode
map("t", "<Esc><Esc>", [[<C-\><C-n>]], { desc = "Exit terminal mode" })
map("t", "<C-h>", [[<C-\><C-n><C-w>h]], { desc = "Focus left window" })
map("t", "<C-j>", [[<C-\><C-n><C-w>j]], { desc = "Focus lower window" })
map("t", "<C-k>", [[<C-\><C-n><C-w>k]], { desc = "Focus upper window" })
map("t", "<C-l>", [[<C-\><C-n><C-w>l]], { desc = "Focus right window" })

-- Diagnostics (built-in)
vim.diagnostic.config({
	virtual_text = true,
	signs = true,
	underline = true,
	severity_sort = true,
	float = { border = "rounded" },
})

map("n", "[d", function()
	vim.diagnostic.jump({ count = -1, float = true })
end, { desc = "Previous diagnostic" })
map("n", "]d", function()
	vim.diagnostic.jump({ count = 1, float = true })
end, { desc = "Next diagnostic" })
map("n", "<leader>xd", vim.diagnostic.open_float, { desc = "Show diagnostic float" })

-- ============================================================================
-- 5. FLOATING WINDOW HELPER (used by the monitor and the cheat sheet)
-- ============================================================================
local function open_float(title, lines, opts)
	opts = opts or {}
	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].bufhidden = "wipe"
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].modifiable = false
	if opts.filetype then
		vim.bo[buf].filetype = opts.filetype
	end
	local width = math.min(opts.width or 80, vim.o.columns - 4)
	local height = math.min(opts.height or #lines, vim.o.lines - 4)
	local win = vim.api.nvim_open_win(buf, true, {
		relative = "editor",
		width = width,
		height = height,
		row = math.floor((vim.o.lines - height) / 2) - 1,
		col = math.floor((vim.o.columns - width) / 2),
		style = "minimal",
		border = "rounded",
		title = " " .. title .. " ",
		title_pos = "center",
	})
	for _, key in ipairs({ "q", "<Esc>" }) do
		map("n", key, function()
			pcall(vim.api.nvim_win_close, win, true)
		end, { buffer = buf, nowait = true, desc = "Close" })
	end
	return buf, win
end

-- ============================================================================
-- 6. RESOURCE MONITOR  (Rich-style dashboard)
-- ----------------------------------------------------------------------------
-- nvim's own memory/CPU come from libuv (free, instant). Child processes
-- (LSP servers, terminals, linters) are read with one `tasklist` call on
-- Windows or `ps` elsewhere, only while the monitor is open. Animations run
-- only while the window is open and stop as soon as it closes.
-- ============================================================================
local Monitor = {
	buf = nil,
	win = nil,
	ns = vim.api.nvim_create_namespace("devops_monitor"),
	refresh_timer = nil,
	anim_timer = nil,
	live = false,
	procs = {},
	mem = {},
	history = {}, -- total memory samples (kept between openings)
	target = {}, -- latest real values
	shown = {}, -- animated values drawn on screen
	frame = 0,
	blend = 0,
	cpu = nil,
	cpu_avg = true,
	last_cpu = nil,
	W = 80,
}

-- Tune these to taste --------------------------------------------------------
local CORE_BUDGET_MB = 100 -- "full bar" for the nvim core process
local TOTAL_BUDGET_MB = 600 -- "full bar" for nvim + all children
local HEAVY_MB = 200 -- processes above this get a tip in Insights
local HISTORY_LEN = 60 -- samples kept for the trend line
-- ----------------------------------------------------------------------------

local START_NS = vim.uv.hrtime()
local dw = vim.fn.strdisplaywidth

local SPIN = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
local SPARK = { "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" }
local GRADIENT = { "#73daca", "#9ece6a", "#b9d36a", "#e0af68", "#ff9e64", "#f7768e", "#ff5f87", "#db4b4b" }

local I = {
	chip = "",
	plug = "",
	file = "",
	tree = "",
	cogs = "",
	bolt = "",
	clock = "",
	gauge = "",
	list = "",
	bulb = "",
	chart = "",
}

local function set_monitor_hl()
	local hl = function(name, val)
		vim.api.nvim_set_hl(0, name, val)
	end
	hl("MonNormal", { fg = "#c0caf5", bg = "#16161e" })
	hl("MonBorder", { fg = "#3b4261", bg = "#16161e" })
	hl("MonFrame", { fg = "#3b4261" })
	hl("MonTitle", { fg = "#7aa2f7", bold = true })
	hl("MonDim", { fg = "#565f89" })
	hl("MonText", { fg = "#a9b1d6" })
	hl("MonValue", { fg = "#c0caf5", bold = true })
	hl("MonAccent", { fg = "#bb9af7", bold = true })
	hl("MonCyan", { fg = "#7dcfff", bold = true })
	hl("MonGood", { fg = "#9ece6a", bold = true })
	hl("MonWarn", { fg = "#e0af68", bold = true })
	hl("MonBad", { fg = "#f7768e", bold = true })
	hl("MonTrack", { fg = "#292e42" })
	hl("MonKey", { fg = "#16161e", bg = "#7aa2f7", bold = true })
	hl("MonLive", { fg = "#16161e", bg = "#9ece6a", bold = true })
	hl("MonSnap", { fg = "#16161e", bg = "#bb9af7", bold = true })
	for i, color in ipairs(GRADIENT) do
		hl("MonG" .. i, { fg = color })
	end
end
set_monitor_hl()
vim.api.nvim_create_autocmd("ColorScheme", { group = general_group, callback = set_monitor_hl })

-- Text helpers ---------------------------------------------------------------
local function human(kb)
	if not kb then
		return "…"
	end
	if kb >= 1024 * 1024 then
		return string.format("%.2f GB", kb / 1048576)
	elseif kb >= 1024 then
		return string.format("%.1f MB", kb / 1024)
	end
	return string.format("%d KB", math.floor(kb))
end

local function pad(s, n)
	local w = dw(s)
	return w >= n and s or s .. string.rep(" ", n - w)
end

local function lpad(s, n)
	local w = dw(s)
	return w >= n and s or string.rep(" ", n - w) .. s
end

local function trunc(s, n)
	if dw(s) <= n then
		return s
	end
	return vim.fn.strcharpart(s, 0, n - 1) .. "…"
end

local function seg_width(segs)
	local w = 0
	for _, s in ipairs(segs) do
		w = w + dw(s[1])
	end
	return w
end

local function level_hl(frac)
	return frac < 0.5 and "MonGood" or frac < 0.8 and "MonWarn" or "MonBad"
end

local function uptime()
	local s = math.floor((vim.uv.hrtime() - START_NS) / 1e9)
	if s >= 3600 then
		return string.format("%dh %02dm", math.floor(s / 3600), math.floor(s % 3600 / 60))
	end
	return string.format("%dm %02ds", math.floor(s / 60), s % 60)
end

-- Rich-style progress bar: ━━━━╸━━━━ with a green→red gradient
local function bar(frac, width)
	frac = math.max(0, math.min(1, frac or 0))
	local cells = frac * width
	local full = math.floor(cells)
	local segs = {}
	for i = 1, full do
		local g = math.min(#GRADIENT, math.floor((i - 1) / width * #GRADIENT) + 1)
		segs[#segs + 1] = { "━", "MonG" .. g }
	end
	local used = full
	if full < width and cells - full >= 0.5 then
		local g = math.min(#GRADIENT, math.floor(full / width * #GRADIENT) + 1)
		segs[#segs + 1] = { "╸", "MonG" .. g }
		used = used + 1
	end
	if used < width then
		segs[#segs + 1] = { string.rep("━", width - used), "MonTrack" }
	end
	return segs
end

local function sparkline(values, width)
	local segs = {}
	local n = #values
	local first = math.max(1, n - width + 1)
	local shown_n = n - first + 1
	if shown_n < width then
		segs[1] = { string.rep("▁", width - shown_n), "MonTrack" }
	end
	local lo, hi = math.huge, 0
	for i = first, n do
		lo, hi = math.min(lo, values[i]), math.max(hi, values[i])
	end
	for i = first, n do
		local f = hi > lo and (values[i] - lo) / (hi - lo) or 0.5
		local idx = math.min(8, math.floor(f * 7.999) + 1)
		segs[#segs + 1] = { SPARK[idx], "MonG" .. idx }
	end
	return segs
end

-- Document builder: each line is a list of { text, highlight } segments
local function push(doc, segs)
	local text, col, hls = {}, 0, {}
	for _, s in ipairs(segs) do
		local t = s[1]
		if s[2] and #t > 0 then
			hls[#hls + 1] = { col, col + #t, s[2] }
		end
		text[#text + 1] = t
		col = col + #t
	end
	doc.lines[#doc.lines + 1] = table.concat(text)
	doc.hls[#doc.lines] = hls
end

local function justify(left, right, width)
	local out = vim.list_extend({}, left)
	out[#out + 1] = { string.rep(" ", math.max(1, width - seg_width(left) - seg_width(right))) }
	return vim.list_extend(out, right)
end

-- ╭─ icon Title ─────╮ │ rows │ ╰──────╯
local function panel(doc, icon, title, rows, note)
	local W = Monitor.W
	local inner = W - 4
	local head = { { "╭─ ", "MonFrame" }, { icon .. " ", "MonAccent" }, { title, "MonTitle" }, { " ", "MonFrame" } }
	local tail = note and { { " " .. note .. " ", "MonDim" }, { "─╮", "MonFrame" } } or { { "╮", "MonFrame" } }
	local dashes = W - seg_width(head) - seg_width(tail)
	head[#head + 1] = { string.rep("─", math.max(0, dashes)), "MonFrame" }
	push(doc, vim.list_extend(head, tail))
	for _, segs in ipairs(rows) do
		local line = { { "│ ", "MonFrame" } }
		vim.list_extend(line, segs)
		line[#line + 1] = { string.rep(" ", math.max(0, inner - seg_width(segs))) .. " │", "MonFrame" }
		push(doc, line)
	end
	push(doc, { { "╰" .. string.rep("─", W - 2) .. "╯", "MonFrame" } })
end

-- Processes ------------------------------------------------------------------
local function proc_info(pid)
	local ok, info = pcall(vim.api.nvim_get_proc, pid)
	return (ok and type(info) == "table") and info or nil
end

local function proc_style(name)
	local n = name:lower()
	if n:find("nvim") then
		return "", "MonAccent"
	elseif n:find("lua%-language%-server") then
		return "", "MonCyan"
	elseif n:find("node") then
		return "", "MonGood"
	elseif n:find("python") then
		return "", "MonWarn"
	elseif n:find("git") then
		return "", "MonBad"
	elseif n:find("pwsh") or n:find("powershell") or n:find("^cmd") or n:find("bash") or n:find("conhost") then
		return "", "MonText"
	end
	return "", "MonDim"
end

-- nvim core, its UI parent (nvim 0.10+ runs the UI separately), and every
-- descendant (cmd.exe shims, node.exe servers, shells, …)
local function process_tree()
	local root = vim.fn.getpid()
	local list = {}
	local me = proc_info(root)
	if me and me.ppid then
		local parent = proc_info(me.ppid)
		if parent and parent.name and parent.name:lower():find("nvim") then
			list[#list + 1] = { pid = parent.pid, name = parent.name .. " (UI)", depth = 0 }
		end
	end
	list[#list + 1] = { pid = root, name = ((me and me.name) or "nvim") .. " (core)", depth = 0 }
	local function walk(pid, depth)
		local ok, kids = pcall(vim.api.nvim_get_proc_children, pid)
		if not ok or type(kids) ~= "table" then
			return
		end
		for _, kid in ipairs(kids) do
			local info = proc_info(kid)
			local name = info and info.name or "?"
			-- skip the monitor's own probe
			if not (name:lower():find("^tasklist") or name == "ps") then
				list[#list + 1] = { pid = kid, name = name, depth = depth }
				if depth < 5 then
					walk(kid, depth + 1)
				end
			end
		end
	end
	walk(root, 1)
	return list
end

-- Calls cb({ [pid] = kb }) on the main loop
local function query_memory(pids, cb)
	local argv = is_win and { "tasklist", "/FO", "CSV", "/NH" }
		or { "ps", "-o", "pid=,rss=", "-p", table.concat(pids, ",") }
	local ok = pcall(vim.system, argv, { text = true }, function(res)
		local mem = {}
		for line in (res.stdout or ""):gmatch("[^\r\n]+") do
			local pid, kb
			if is_win then
				-- "nvim.exe","1234","Console","1","45,678 K"
				local p, m = line:match('^"[^"]*","(%d+)","[^"]*","[^"]*","([^"]*)"')
				if p then
					pid, kb = tonumber(p), tonumber((m:gsub("%D", "")))
				end
			else
				local p, m = line:match("(%d+)%s+(%d+)")
				pid, kb = tonumber(p), tonumber(m)
			end
			if pid and kb then
				mem[pid] = kb
			end
		end
		vim.schedule(function()
			cb(mem)
		end)
	end)
	if not ok then
		cb({})
	end
end

-- Rendering ------------------------------------------------------------------
local function render()
	local doc = { lines = {}, hls = {} }
	local W = Monitor.W
	local inner = W - 4
	local S, T = Monitor.shown, Monitor.target
	local ok, lazy = pcall(require, "lazy")
	local stats = ok and lazy.stats() or nil

	-- Header
	local badge = Monitor.live and { " " .. SPIN[Monitor.frame % #SPIN + 1] .. " LIVE ", "MonLive" }
		or { " ◆ SNAPSHOT ", "MonSnap" }
	push(
		doc,
		justify({
			{ " " },
			badge,
			{ "   " .. I.clock .. " " .. os.date("%H:%M:%S"), "MonText" },
			{ "   up " .. uptime(), "MonDim" },
		}, {
			{ I.bolt .. " startup ", "MonDim" },
			{ stats and string.format("%d ms", math.floor(stats.startuptime)) or "?", "MonAccent" },
			{ " " },
		}, W)
	)
	push(doc, { { "" } })

	-- Chips
	local sep = { "  │  ", "MonFrame" }
	local cpu = Monitor.cpu
	push(doc, {
		{ " " .. I.chip .. " CPU ", "MonDim" },
		{ cpu and string.format("%.1f%%", cpu) or "…", cpu and level_hl(cpu / 100) or "MonDim" },
		{ Monitor.cpu_avg and " avg" or "", "MonDim" },
		sep,
		{ I.plug .. " ", "MonDim" },
		{ stats and string.format("%d/%d", stats.loaded, stats.count) or "?", "MonValue" },
		{ " plugins", "MonDim" },
		sep,
		{ I.file .. " ", "MonDim" },
		{ tostring(#vim.fn.getbufinfo({ buflisted = 1 })), "MonValue" },
		{ " bufs", "MonDim" },
		sep,
		{ I.tree .. " ", "MonDim" },
		{ tostring(vim.tbl_count(vim.treesitter.highlighter.active)), "MonValue" },
		{ " TS", "MonDim" },
		sep,
		{ I.cogs .. " ", "MonDim" },
		{ tostring(#vim.lsp.get_clients()), "MonValue" },
		{ " LSP", "MonDim" },
	})
	push(doc, { { "" } })

	-- Memory
	local label_w, value_w = 12, 26
	local bar_w = inner - label_w - value_w
	local function mem_row(label, kb, frac, tail)
		local segs = { { pad(label, label_w), "MonText" } }
		vim.list_extend(segs, bar(frac, bar_w))
		segs[#segs + 1] = { lpad(kb and human(kb) or "…", 11), "MonValue" }
		segs[#segs + 1] = { pad(tail or "", 10), "MonDim" }
		segs[#segs + 1] = { lpad(string.format("%d%%", math.floor(frac * 100 + 0.5)), 5), level_hl(frac) }
		return segs
	end
	local core, heap, total = S.core or 0, S.heap or 0, S.total or 0
	local mem_rows = {
		mem_row("nvim core", core, core / 1024 / CORE_BUDGET_MB, " / " .. CORE_BUDGET_MB .. " MB"),
		mem_row("Lua heap", heap, core > 0 and heap / core or 0, " of core"),
		mem_row(
			"everything",
			T.total and total or nil,
			total / 1024 / TOTAL_BUDGET_MB,
			" / " .. TOTAL_BUDGET_MB .. " MB"
		),
		{ { "" } },
	}
	local trend = { { pad(I.chart .. " trend", label_w), "MonText" } }
	vim.list_extend(trend, sparkline(Monitor.history, bar_w))
	if #Monitor.history > 0 then
		local lo, hi = math.huge, 0
		for _, v in ipairs(Monitor.history) do
			lo, hi = math.min(lo, v), math.max(hi, v)
		end
		trend[#trend + 1] = { "  " .. human(lo) .. " → " .. human(hi), "MonDim" }
	else
		trend[#trend + 1] = { "  collecting…", "MonDim" }
	end
	mem_rows[#mem_rows + 1] = trend
	panel(doc, I.gauge, "Memory", mem_rows, Monitor.live and "every 2 s" or "press l for live")

	-- Processes (heaviest first)
	local procs = vim.deepcopy(Monitor.procs)
	table.sort(procs, function(a, b)
		return (Monitor.mem[a.pid] or 0) > (Monitor.mem[b.pid] or 0)
	end)
	local max_kb = 1
	for _, p in ipairs(procs) do
		max_kb = math.max(max_kb, Monitor.mem[p.pid] or 0)
	end
	local name_w, pid_w, mem_w = 26, 8, 11
	local pbar_w = inner - 2 - name_w - pid_w - mem_w - 2
	local prow = {
		{
			{ pad("  PROCESS", 2 + name_w), "MonDim" },
			{ lpad("PID", pid_w), "MonDim" },
			{ lpad("MEMORY", mem_w), "MonDim" },
			{ "  SHARE", "MonDim" },
		},
	}
	for i, p in ipairs(procs) do
		if i > 12 then
			prow[#prow + 1] = { { string.format("  … %d more", #procs - 12), "MonDim" } }
			break
		end
		local icon, hl = proc_style(p.name)
		local kb = Monitor.mem[p.pid] and (S["p" .. p.pid] or 0) or nil
		local row = {
			{ icon .. " ", hl },
			{ pad(trunc(p.name, name_w - 1), name_w), i == 1 and "MonValue" or "MonText" },
			{ lpad(tostring(p.pid), pid_w), "MonDim" },
			{ lpad(human(kb), mem_w), "MonValue" },
			{ "  " },
		}
		vim.list_extend(row, bar((kb or 0) / max_kb, pbar_w))
		prow[#prow + 1] = row
	end
	panel(doc, I.list, "Processes", prow, #procs .. " running")

	-- Language servers
	local lrows = {}
	for _, c in ipairs(vim.lsp.get_clients()) do
		local n = vim.tbl_count(c.attached_buffers)
		local root = c.root_dir and vim.fn.fnamemodify(c.root_dir, ":~") or "single file"
		local head = {
			{ "● ", n > 0 and "MonGood" or "MonWarn" },
			{ pad(c.name, 30), "MonValue" },
			{ pad(n .. (n == 1 and " buffer" or " buffers"), 11), "MonText" },
		}
		head[#head + 1] = { trunc(root, inner - seg_width(head)), "MonDim" }
		lrows[#lrows + 1] = head
	end
	if #lrows == 0 then
		lrows[1] =
			{ { "○ ", "MonDim" }, { "no servers running: they start when you open a matching file", "MonDim" } }
	end
	panel(doc, I.cogs, "Language servers", lrows)

	-- Insights
	local tips = {}
	local heavy, heavy_kb = nil, 0
	for _, p in ipairs(Monitor.procs) do
		local kb = Monitor.mem[p.pid] or 0
		if p.depth > 0 and kb > heavy_kb then
			heavy, heavy_kb = p, kb
		end
	end
	if heavy and heavy_kb > HEAVY_MB * 1024 then
		local n = heavy.name:lower()
		local hint = n:find("lua%-language") and ":LuaLsInfo (<leader>mL) shows what it is indexing"
			or n:find("node") and ":Features → servers.* to switch off servers you don't use"
			or "<leader>mk stops all language servers"
		tips[#tips + 1] = {
			{ "▲ ", "MonWarn" },
			{ trunc(heavy.name, 30), "MonValue" },
			{ " is using " .. human(heavy_kb), "MonWarn" },
		}
		tips[#tips + 1] = { { "  → ", "MonDim" }, { trunc(hint, inner - 4), "MonText" } }
	end
	if T.core and T.core / 1024 > CORE_BUDGET_MB then
		tips[#tips + 1] = {
			{ "▲ ", "MonWarn" },
			{ "nvim core is over its budget", "MonWarn" },
			{ "  → :Lazy profile shows what loaded", "MonText" },
		}
	end
	if #tips == 0 then
		tips[1] = { { "✓ ", "MonGood" }, { "Everything is within budget. Nice and lean.", "MonText" } }
	end
	panel(doc, I.bulb, "Insights", tips)

	return doc
end

-- Window & animation ---------------------------------------------------------
local function monitor_valid()
	return Monitor.buf
		and vim.api.nvim_buf_is_valid(Monitor.buf)
		and Monitor.win
		and vim.api.nvim_win_is_valid(Monitor.win)
end

local function stop_timer(field)
	local t = Monitor[field]
	if t then
		pcall(t.stop, t)
		pcall(t.close, t)
		Monitor[field] = nil
	end
end

local function draw()
	if not monitor_valid() then
		return
	end
	local doc = render()
	local buf = Monitor.buf
	vim.bo[buf].modifiable = true
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, doc.lines)
	vim.bo[buf].modifiable = false
	vim.api.nvim_buf_clear_namespace(buf, Monitor.ns, 0, -1)
	for row, list in pairs(doc.hls) do
		for _, h in ipairs(list) do
			pcall(vim.api.nvim_buf_set_extmark, buf, Monitor.ns, row - 1, h[1], { end_col = h[2], hl_group = h[3] })
		end
	end
	local height = math.min(#doc.lines, vim.o.lines - 4)
	if vim.api.nvim_win_get_height(Monitor.win) ~= height then
		vim.api.nvim_win_set_config(Monitor.win, {
			relative = "editor",
			height = height,
			width = Monitor.W,
			row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
			col = math.max(0, math.floor((vim.o.columns - Monitor.W) / 2)),
		})
	end
end

-- Ease shown values toward real values (numbers count up, bars grow)
local function tween()
	local moving = false
	for k, target in pairs(Monitor.target) do
		local v = Monitor.shown[k] or 0
		local d = target - v
		if math.abs(d) <= math.max(1, math.abs(target) * 0.004) then
			Monitor.shown[k] = target
		else
			Monitor.shown[k] = v + d * 0.25
			moving = true
		end
	end
	return moving
end

local function anim_tick()
	if not monitor_valid() then
		return stop_timer("anim_timer")
	end
	Monitor.frame = Monitor.frame + 1
	local moving = tween()
	if Monitor.blend > 0 then -- fade in
		Monitor.blend = math.max(0, Monitor.blend - 12)
		vim.wo[Monitor.win].winblend = Monitor.blend
		moving = true
	end
	draw()
	if not moving and not Monitor.live then
		stop_timer("anim_timer") -- snapshot settled: no more CPU use
	end
end

local function start_anim()
	if not Monitor.anim_timer then
		Monitor.anim_timer = vim.uv.new_timer()
		Monitor.anim_timer:start(0, 90, vim.schedule_wrap(anim_tick))
	end
end

local function sample()
	if not monitor_valid() then
		return
	end
	Monitor.procs = process_tree()
	Monitor.target.core = vim.uv.resident_set_memory() / 1024
	Monitor.target.heap = collectgarbage("count")

	-- CPU: share of one core since the last sample (or since startup)
	local ru = vim.uv.getrusage()
	if ru then
		local cpu_ms = (ru.utime.sec + ru.stime.sec) * 1000 + (ru.utime.usec + ru.stime.usec) / 1000
		local now_ms = vim.uv.hrtime() / 1e6
		if Monitor.last_cpu and now_ms - Monitor.last_cpu.wall > 200 then
			Monitor.cpu = (cpu_ms - Monitor.last_cpu.cpu) / (now_ms - Monitor.last_cpu.wall) * 100
			Monitor.cpu_avg = false
		elseif not Monitor.last_cpu then
			Monitor.cpu = cpu_ms / math.max(1, now_ms - START_NS / 1e6) * 100
			Monitor.cpu_avg = true
		end
		Monitor.last_cpu = { cpu = cpu_ms, wall = now_ms }
	end

	start_anim()
	local pids = vim.tbl_map(function(p)
		return p.pid
	end, Monitor.procs)
	query_memory(pids, function(mem)
		Monitor.mem = mem
		local total = 0
		for _, p in ipairs(Monitor.procs) do
			if mem[p.pid] then
				total = total + mem[p.pid]
				Monitor.target["p" .. p.pid] = mem[p.pid]
			end
		end
		Monitor.target.total = total
		table.insert(Monitor.history, total)
		while #Monitor.history > HISTORY_LEN do
			table.remove(Monitor.history, 1)
		end
		start_anim()
	end)
end

local function footer()
	local chunks = { { " ", "MonDim" } }
	for _, k in ipairs({
		{ "r", "refresh" },
		{ "l", Monitor.live and "pause" or "live" },
		{ "c", "free Lua" },
		{ "s", "stop LSP" },
		{ "q", "close" },
	}) do
		chunks[#chunks + 1] = { " " .. k[1] .. " ", "MonKey" }
		chunks[#chunks + 1] = { " " .. k[2] .. "   ", "MonDim" }
	end
	return chunks
end

function Monitor.set_live(on)
	Monitor.live = on
	stop_timer("refresh_timer")
	if on then
		Monitor.refresh_timer = vim.uv.new_timer()
		Monitor.refresh_timer:start(2000, 2000, vim.schedule_wrap(sample))
	end
	if monitor_valid() then
		pcall(vim.api.nvim_win_set_config, Monitor.win, { footer = footer(), footer_pos = "center" })
	end
	sample()
end

local function stop_all_lsp()
	local names = {}
	for _, c in ipairs(vim.lsp.get_clients()) do
		names[#names + 1] = c.name
		c:stop()
	end
	vim.notify(#names > 0 and ("Stopped LSP: " .. table.concat(names, ", ")) or "No LSP running")
end

local function collect_garbage()
	local before = collectgarbage("count")
	collectgarbage("collect")
	vim.notify(string.format("Lua GC freed %s", human(before - collectgarbage("count"))))
end

function Monitor.open(live)
	if monitor_valid() then
		vim.api.nvim_set_current_win(Monitor.win)
		return Monitor.set_live(live == true or Monitor.live)
	end
	Monitor.W = math.max(64, math.min(86, vim.o.columns - 4))
	Monitor.shown = {} -- replay the count-up animation
	Monitor.last_cpu = nil
	Monitor.buf = vim.api.nvim_create_buf(false, true)
	vim.bo[Monitor.buf].bufhidden = "wipe"
	vim.bo[Monitor.buf].filetype = "devops_monitor"
	Monitor.win = vim.api.nvim_open_win(Monitor.buf, true, {
		relative = "editor",
		width = Monitor.W,
		height = 10,
		row = math.floor(vim.o.lines / 2) - 6,
		col = math.max(0, math.floor((vim.o.columns - Monitor.W) / 2)),
		style = "minimal",
		border = "rounded",
		title = { { " " .. I.chip .. " ", "MonAccent" }, { "Neovim Resources ", "MonTitle" } },
		title_pos = "center",
		footer = footer(),
		footer_pos = "center",
	})
	local wo = vim.wo[Monitor.win]
	wo.winhl = "Normal:MonNormal,FloatBorder:MonBorder,FloatTitle:MonTitle,FloatFooter:MonDim"
	wo.wrap = false
	wo.cursorline = false
	Monitor.blend = 60
	wo.winblend = Monitor.blend

	local o = { buffer = Monitor.buf, nowait = true, silent = true }
	local function close()
		pcall(vim.api.nvim_win_close, Monitor.win, true)
	end
	map("n", "q", close, o)
	map("n", "<Esc>", close, o)
	map("n", "r", sample, o)
	map("n", "l", function()
		Monitor.set_live(not Monitor.live)
	end, o)
	map("n", "c", function()
		collect_garbage()
		sample()
	end, o)
	map("n", "s", function()
		stop_all_lsp()
		vim.defer_fn(sample, 600)
	end, o)
	vim.api.nvim_create_autocmd({ "BufWipeout", "WinClosed" }, {
		buffer = Monitor.buf,
		once = true,
		callback = function()
			stop_timer("refresh_timer")
			stop_timer("anim_timer")
			Monitor.live = false
		end,
	})
	Monitor.set_live(live == true)
end

-- Statusline memory readout (cached to once per second)
vim.g.show_mem = false
local mem_cache = { t = 0, s = "" }
function _G.NvimMem()
	if not vim.g.show_mem then
		return ""
	end
	local now = vim.uv.now()
	if now - mem_cache.t > 1000 then
		mem_cache.t = now
		mem_cache.s = string.format(
			"%s %dMB  %s %d",
			I.chip,
			math.floor(vim.uv.resident_set_memory() / 1048576),
			I.cogs,
			#vim.lsp.get_clients()
		)
	end
	return mem_cache.s
end

if not F.statusline then
	opt.statusline = " %f %m%r%=%{v:lua.NvimMem()}   %y  %l:%c "
end

vim.api.nvim_create_user_command("Monitor", function()
	Monitor.open(false)
end, { desc = "Resource monitor" })

map("n", "<leader>mm", function()
	Monitor.open(false)
end, { desc = "Resource monitor (snapshot)" })
map("n", "<leader>ml", function()
	Monitor.open(true)
end, { desc = "Resource monitor (live)" })
map("n", "<leader>ms", function()
	vim.g.show_mem = not vim.g.show_mem
	mem_cache.t = 0
	vim.cmd.redrawstatus()
end, { desc = "Toggle RAM in statusline" })
map("n", "<leader>mg", collect_garbage, { desc = "Free Lua memory (GC)" })
map("n", "<leader>mk", stop_all_lsp, { desc = "Kill all LSP servers" })
map("n", "<leader>mp", cmd("Lazy profile"), { desc = "Plugin load profile" })
map("n", "<leader>mi", cmd("checkhealth vim.lsp"), { desc = "LSP info / health" })

-- ============================================================================
-- 7. RUNTIME TOGGLES  (<leader>u…  instant, this session only)
-- ============================================================================
local function notify_toggle(name, on)
	vim.notify(name .. ": " .. (on and "ON" or "OFF"))
end

-- All LSP on/off
vim.g.lsp_on = F.lsp
map("n", "<leader>ul", function()
	local names = enabled_servers()
	vim.g.lsp_on = not vim.g.lsp_on
	if vim.g.lsp_on then
		pcall(vim.lsp.enable, names, true) -- also restarts servers for open buffers
	else
		pcall(vim.lsp.enable, names, false)
		for _, c in ipairs(vim.lsp.get_clients()) do
			c:stop()
		end
	end
	notify_toggle("LSP", vim.g.lsp_on)
end, { desc = "Toggle LSP (all servers)" })

map("n", "<leader>ud", function()
	local on = not vim.diagnostic.is_enabled()
	vim.diagnostic.enable(on)
	notify_toggle("Diagnostics", on)
end, { desc = "Toggle diagnostics" })

map("n", "<leader>ut", function()
	local buf = vim.api.nvim_get_current_buf()
	if vim.treesitter.highlighter.active[buf] then
		vim.treesitter.stop(buf)
		notify_toggle("Treesitter (buffer)", false)
	else
		local ok = pcall(vim.treesitter.start, buf)
		notify_toggle("Treesitter (buffer)", ok)
	end
end, { desc = "Toggle Treesitter highlight (buffer)" })

vim.g.autoformat = true
map("n", "<leader>uf", function()
	vim.g.autoformat = not vim.g.autoformat
	notify_toggle("Format on save", vim.g.autoformat)
end, { desc = "Toggle format on save" })

vim.g.autolint = true
map("n", "<leader>uo", function()
	vim.g.autolint = not vim.g.autolint
	if not vim.g.autolint then
		vim.diagnostic.reset(nil, 0)
	end
	notify_toggle("Auto lint", vim.g.autolint)
end, { desc = "Toggle auto lint" })

vim.g.completion = true
map("n", "<leader>uc", function()
	vim.g.completion = not vim.g.completion
	if F.completion == "native" then
		local buf = vim.api.nvim_get_current_buf()
		for _, c in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
			if c:supports_method("textDocument/completion") then
				vim.lsp.completion.enable(vim.g.completion, c.id, buf, { autotrigger = true })
			end
		end
	end
	notify_toggle("Auto completion", vim.g.completion)
end, { desc = "Toggle auto completion" })

map("n", "<leader>ua", function()
	vim.g.minianimate_disable = not vim.g.minianimate_disable
	notify_toggle("Smooth scroll", not vim.g.minianimate_disable)
end, { desc = "Toggle smooth scroll" })

map("n", "<leader>ug", function()
	local ok, gs = pcall(require, "gitsigns")
	if not ok then
		return vim.notify("gitsigns not loaded")
	end
	vim.b.gs_off = not vim.b.gs_off
	if vim.b.gs_off then
		gs.detach()
	else
		gs.attach()
	end
	notify_toggle("Git signs (buffer)", not vim.b.gs_off)
end, { desc = "Toggle git signs (buffer)" })

-- ============================================================================
-- 8. :Features  (persistent on/off menu)
-- ============================================================================
local function feature_value(over, key)
	local server = key:match("^servers%.(.+)$")
	if server then
		local v = over.servers and over.servers[server]
		if v == nil then
			return DEFAULT_FEATURES.servers[server]
		end
		return v
	end
	local v = over[key]
	if v == nil then
		return DEFAULT_FEATURES[key]
	end
	return v
end

local function set_feature(key, value)
	local over = read_overrides()
	local server = key:match("^servers%.(.+)$")
	if server then
		over.servers = over.servers or {}
		over.servers[server] = value
		F.servers[server] = value
		if F.lsp then
			pcall(vim.lsp.enable, server, value) -- servers apply right away
		end
		vim.notify(("%s = %s (applied now)"):format(key, tostring(value)))
	else
		over[key] = value
		vim.notify(("%s = %s (restart Neovim to apply)"):format(key, tostring(value)))
	end
	write_overrides(over)
end

local function features_menu()
	local over = read_overrides()
	local keys = {}
	for k, v in pairs(DEFAULT_FEATURES) do
		if type(v) ~= "table" then
			keys[#keys + 1] = k
		end
	end
	table.sort(keys)
	local servers = vim.tbl_keys(DEFAULT_FEATURES.servers)
	table.sort(servers)
	for _, s in ipairs(servers) do
		keys[#keys + 1] = "servers." .. s
	end

	vim.ui.select(keys, {
		prompt = "Toggle a feature",
		format_item = function(k)
			return ("%-42s %s"):format(k, tostring(feature_value(over, k)))
		end,
	}, function(key)
		if not key then
			return
		end
		local cur = feature_value(over, key)
		if type(cur) == "boolean" then
			set_feature(key, not cur)
		elseif key == "completion" then
			set_feature(key, ({ cmp = "native", native = "off", off = "cmp" })[cur] or "cmp")
		else
			vim.ui.input({ prompt = key .. " = ", default = tostring(cur) }, function(input)
				local n = tonumber(input or "")
				if n then
					set_feature(key, n)
				end
			end)
		end
	end)
end

vim.api.nvim_create_user_command("Features", features_menu, { desc = "Toggle features" })
vim.api.nvim_create_user_command("FeaturesReset", function()
	os.remove(features_file)
	vim.notify("Feature overrides removed. Restart Neovim.")
end, { desc = "Reset feature overrides" })
map("n", "<leader>mf", features_menu, { desc = "Features on/off (:Features)" })

-- ============================================================================
-- 9. LSP LIFECYCLE (attach keymaps, idle shutdown, big-file guard)
-- ============================================================================
if F.lsp then
	local lsp_group = vim.api.nvim_create_augroup("DevOpsLsp", { clear = true })

	vim.api.nvim_create_autocmd("LspAttach", {
		group = lsp_group,
		callback = function(event)
			local client = vim.lsp.get_client_by_id(event.data.client_id)
			if not client then
				return
			end

			-- Big files: keep the server out of this buffer
			if vim.b[event.buf].bigfile then
				vim.schedule(function()
					pcall(vim.lsp.buf_detach_client, event.buf, client.id)
				end)
				return
			end

			local function lmap(lhs, rhs, desc, extra)
				map(
					"n",
					lhs,
					rhs,
					vim.tbl_extend("force", { buffer = event.buf, silent = true, desc = desc }, extra or {})
				)
			end
			lmap("gd", vim.lsp.buf.definition, "Go to definition")
			lmap("gD", vim.lsp.buf.declaration, "Go to declaration")
			lmap("gr", vim.lsp.buf.references, "Find references", { nowait = true })
			lmap("gI", vim.lsp.buf.implementation, "Go to implementation")
			lmap("K", function()
				vim.lsp.buf.hover({ border = "rounded" })
			end, "Hover documentation")
			lmap("<leader>rn", vim.lsp.buf.rename, "Rename symbol")
			lmap("<leader>ca", vim.lsp.buf.code_action, "Code action")

			if F.completion == "native" and vim.g.completion and client:supports_method("textDocument/completion") then
				vim.lsp.completion.enable(true, client.id, event.buf, { autotrigger = true })
			end
		end,
	})

	-- Stop a server a few seconds after its last buffer closes
	vim.api.nvim_create_autocmd("LspDetach", {
		group = lsp_group,
		callback = function(event)
			local id = event.data.client_id
			vim.defer_fn(function()
				local c = vim.lsp.get_client_by_id(id)
				if c and vim.tbl_isempty(c.attached_buffers) then
					c:stop()
				end
			end, 3000)
		end,
	})

	-- Stop every server after N minutes without focus; restart on return
	if (F.lsp_idle_minutes or 0) > 0 then
		local idle_timer, stopped = nil, {}
		vim.api.nvim_create_autocmd("FocusLost", {
			group = lsp_group,
			callback = function()
				if idle_timer then
					pcall(idle_timer.stop, idle_timer)
				end
				idle_timer = vim.defer_fn(function()
					local seen = {}
					for _, c in ipairs(vim.lsp.get_clients()) do
						seen[c.name] = true
						c:stop()
					end
					stopped = vim.tbl_keys(seen)
				end, F.lsp_idle_minutes * 60 * 1000)
			end,
		})
		vim.api.nvim_create_autocmd("FocusGained", {
			group = lsp_group,
			callback = function()
				if idle_timer then
					pcall(idle_timer.stop, idle_timer)
					idle_timer = nil
				end
				if #stopped > 0 and vim.g.lsp_on then
					pcall(vim.lsp.enable, stopped, true)
					stopped = {}
				end
			end,
		})
	end
end

-- Native completion keys (only when completion = "native")
if F.completion == "native" then
	map("i", "<C-Space>", function()
		vim.lsp.completion.get()
	end, { desc = "Open completion" })
	map({ "i", "s" }, "<Tab>", function()
		if vim.fn.pumvisible() == 1 then
			return "<C-n>"
		elseif vim.snippet.active({ direction = 1 }) then
			return "<cmd>lua vim.snippet.jump(1)<CR>"
		end
		return "<Tab>"
	end, { expr = true, desc = "Next item / snippet jump" })
	map({ "i", "s" }, "<S-Tab>", function()
		if vim.fn.pumvisible() == 1 then
			return "<C-p>"
		elseif vim.snippet.active({ direction = -1 }) then
			return "<cmd>lua vim.snippet.jump(-1)<CR>"
		end
		return "<S-Tab>"
	end, { expr = true, desc = "Previous item / snippet jump" })
	map("i", "<CR>", function()
		if vim.fn.pumvisible() == 1 and vim.fn.complete_info({ "selected" }).selected ~= -1 then
			return "<C-y>"
		end
		return "<CR>"
	end, { expr = true, desc = "Confirm completion" })
end

-- ============================================================================
-- 10. PLUGIN MANAGER BOOTSTRAP (lazy.nvim)
-- ============================================================================
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
	local out = vim.fn.system({
		"git",
		"clone",
		"--filter=blob:none",
		"--branch=stable",
		"https://github.com/folke/lazy.nvim.git",
		lazypath,
	})
	if vim.v.shell_error ~= 0 then
		error("Failed to install lazy.nvim:\n" .. out)
	end
end
vim.opt.rtp:prepend(lazypath)

-- Tools Mason should install (servers follow your server switches)
local mason_tools = { "stylua", "ruff", "shfmt", "prettier", "shellcheck", "yamllint", "hadolint", "debugpy" }
for _, name in ipairs(enabled_servers()) do
	if MASON_SERVER[name] then
		mason_tools[#mason_tools + 1] = MASON_SERVER[name]
	end
end

-- nvim-tree loads at startup only for `nvim <directory>`
local opened_dir = vim.fn.argc() == 1 and vim.fn.isdirectory(vim.fn.argv(0)) == 1

-- ============================================================================
-- 11. PLUGINS  (everything lazy; `cond` = feature switch)
-- ============================================================================
require("lazy").setup({

	-- --------------------------------------------------------------------------
	-- UI & Navigation
	-- --------------------------------------------------------------------------
	{
		"folke/tokyonight.nvim",
		cond = F.colorscheme,
		lazy = false,
		priority = 1000,
		config = function()
			vim.cmd.colorscheme("tokyonight-night")
		end,
	},

	{ "nvim-tree/nvim-web-devicons" },

	{
		"nvim-lualine/lualine.nvim",
		cond = F.statusline,
		event = "VeryLazy",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		opts = {
			options = { globalstatus = true, refresh = { statusline = 1000 } },
			sections = {
				lualine_x = {
					{
						function()
							return _G.NvimMem()
						end,
					},
					"encoding",
					"fileformat",
					"filetype",
				},
			},
		},
	},

	{
		"folke/which-key.nvim",
		cond = F.which_key,
		event = "VeryLazy",
		opts = {
			spec = {
				{ "<leader>b", group = "buffers" },
				{ "<leader>c", group = "code" },
				{ "<leader>d", group = "debug" },
				{ "<leader>f", group = "find" },
				{ "<leader>g", group = "git" },
				{ "<leader>h", group = "git hunks" },
				{ "<leader>m", group = "monitor / resources" },
				{ "<leader>n", group = "search" },
				{ "<leader>r", group = "refactor" },
				{ "<leader>s", group = "splits" },
				{ "<leader>t", group = "terminal" },
				{ "<leader>u", group = "toggles (this session)" },
				{ "<leader>x", group = "diagnostics" },
			},
		},
	},

	{
		"nvim-tree/nvim-tree.lua",
		cond = F.file_tree,
		lazy = not opened_dir,
		cmd = { "NvimTreeToggle", "NvimTreeOpen", "NvimTreeFindFile" },
		dependencies = { "nvim-tree/nvim-web-devicons" },
		keys = {
			{ "<leader>e", cmd("NvimTreeToggle"), desc = "Toggle file tree" },
		},
		opts = {
			view = { width = 30 },
			renderer = { group_empty = true },
			git = { enable = true },
			filesystem_watchers = { enable = true },
		},
	},

	{
		"nvim-telescope/telescope.nvim",
		cond = F.telescope,
		dependencies = { "nvim-lua/plenary.nvim" },
		cmd = "Telescope",
		keys = {
			{ "<leader>ff", cmd("Telescope find_files"), desc = "Find files" },
			{ "<leader>fg", cmd("Telescope live_grep"), desc = "Search project (grep)" },
			{ "<leader>fb", cmd("Telescope buffers"), desc = "Find open buffers" },
			{ "<leader>fr", cmd("Telescope oldfiles"), desc = "Recent files" },
			{ "<leader>fh", cmd("Telescope help_tags"), desc = "Search help tags" },
			{ "<leader>fk", cmd("Telescope keymaps"), desc = "Search keymaps" },
		},
		opts = {},
	},
	{
		"akinsho/bufferline.nvim",
		version = "*",
		event = "VeryLazy",
		dependencies = {
			"nvim-tree/nvim-web-devicons",
		},
		config = function()
			require("bufferline").setup({
				options = {
					mode = "buffers",
					numbers = "none",
					separator_style = "slant",
					diagnostics = "nvim_lsp",
					show_buffer_close_icons = true,
					show_close_icon = false,
					always_show_bufferline = true,
				},
			})
		end,
	},

	{
		"nvim-mini/mini.animate",
		cond = F.animate,
		event = "VeryLazy",
		config = function()
			local animate = require("mini.animate")
			animate.setup({
				cursor = {
					enable = F.animate_cursor,
					timing = animate.gen_timing.linear({ duration = 80, unit = "total" }),
				},
				scroll = {
					timing = animate.gen_timing.linear({ duration = 120, unit = "total" }),
					subscroll = animate.gen_subscroll.equal({
						predicate = function(total)
							return total > 1
						end,
					}),
				},
				resize = { enable = false },
				open = { enable = false },
				close = { enable = false },
			})
		end,
	},

	{
		"folke/todo-comments.nvim",
		cond = F.todo,
		dependencies = { "nvim-lua/plenary.nvim" },
		event = { "BufReadPost", "BufNewFile" },
		keys = {
			{
				"]t",
				function()
					require("todo-comments").jump_next()
				end,
				desc = "Next TODO",
			},
			{
				"[t",
				function()
					require("todo-comments").jump_prev()
				end,
				desc = "Previous TODO",
			},
			{ "<leader>ft", cmd("TodoTelescope"), desc = "Find TODOs" },
		},
		opts = {},
	},

	-- --------------------------------------------------------------------------
	-- NvChad-style UI (nvzone plugins, built on volt)
	-- --------------------------------------------------------------------------
	{ "nvzone/volt", lazy = true },

	{
		"nvzone/menu", -- right-click / keyboard context menu
		keys = {
			{
				"<C-t>",
				function()
					require("menu").open("default")
				end,
				desc = "Open context menu",
			},
			{
				"<RightMouse>",
				function()
					require("menu.utils").delete_old_menus()
					vim.cmd.exec('"normal! \\<RightMouse>"')
					local buf = vim.api.nvim_win_get_buf(vim.fn.getmousepos().winid)
					local options = vim.bo[buf].ft == "NvimTree" and "nvimtree" or "default"
					require("menu").open(options, { mouse = true })
				end,
				mode = { "n", "v" },
				desc = "Context menu (mouse)",
			},
		},
	},

	{ "nvzone/minty", cmd = { "Shades", "Huefy" } }, -- colour pickers
	{ "nvzone/typr", cmd = { "Typr", "TyprStats" }, opts = {} }, -- typing practice + stats
	{ "nvzone/showkeys", cmd = "ShowkeysToggle", opts = { timeout = 1, maxkeys = 5 } }, -- shows keys you press
	{ "nvzone/timerly", cmd = "TimerlyToggle", opts = {} }, -- focus / pomodoro timer

	-- --------------------------------------------------------------------------
	-- Syntax & Treesitter
	-- NOTE: master branch is frozen and supports Neovim 0.11 only.
	-- Before upgrading to Neovim 0.12, switch to the main branch (new API).
	-- --------------------------------------------------------------------------
	{
		"nvim-treesitter/nvim-treesitter",
		cond = F.treesitter,
		branch = "master",
		build = ":TSUpdate",
		event = { "BufReadPost", "BufNewFile" },
		cmd = { "TSUpdate", "TSInstall", "TSUninstall", "TSInstallInfo" },
		main = "nvim-treesitter.configs",
		opts = {
			ensure_installed = {
				"bash",
				"dockerfile",
				"go",
				"hcl",
				"json",
				"lua",
				"markdown",
				"markdown_inline",
				"python",
				"powershell",
				"regex",
				"terraform",
				"toml",
				"vim",
				"vimdoc",
				"yaml",
			},
			auto_install = false,
			highlight = {
				enable = true,
				disable = function(_, buf)
					return vim.b[buf].bigfile == true
				end,
			},
			indent = { enable = true },
		},
	},

	-- --------------------------------------------------------------------------
	-- Terminal (separate IDs per layout)
	-- --------------------------------------------------------------------------
	{
		"akinsho/toggleterm.nvim",
		cond = F.terminal,
		version = "*",
		cmd = "ToggleTerm",
		keys = {
			{ "<leader>tt", cmd("1ToggleTerm direction=horizontal"), desc = "Terminal (bottom)" },
			{ "<leader>tv", cmd("2ToggleTerm direction=vertical"), desc = "Terminal (vertical)" },
			{ "<leader>tf", cmd("3ToggleTerm direction=float"), desc = "Terminal (floating)" },
		},
		opts = {
			size = function(term)
				return term.direction == "vertical" and math.floor(vim.o.columns * 0.4) or 15
			end,
			direction = "horizontal",
			persist_size = true,
			close_on_exit = false,
		},
	},

	-- --------------------------------------------------------------------------
	-- Git
	-- --------------------------------------------------------------------------
	{
		"lewis6991/gitsigns.nvim",
		cond = F.gitsigns,
		event = { "BufReadPre", "BufNewFile" },
		opts = {
			on_attach = function(bufnr)
				local gs = require("gitsigns")
				local function gmap(lhs, rhs, desc)
					map("n", lhs, rhs, { buffer = bufnr, desc = desc })
				end
				gmap("]h", function()
					gs.nav_hunk("next")
				end, "Next git hunk")
				gmap("[h", function()
					gs.nav_hunk("prev")
				end, "Previous git hunk")
				gmap("<leader>hs", gs.stage_hunk, "Stage hunk")
				gmap("<leader>hr", gs.reset_hunk, "Reset hunk")
				gmap("<leader>hS", gs.stage_buffer, "Stage buffer")
				gmap("<leader>hR", gs.reset_buffer, "Reset buffer")
				gmap("<leader>hp", gs.preview_hunk, "Preview hunk")
				gmap("<leader>hb", function()
					gs.blame_line({ full = true })
				end, "Blame line")
			end,
		},
	},

	{
		"NeogitOrg/neogit",
		cond = F.git_ui,
		cmd = "Neogit",
		dependencies = { "nvim-lua/plenary.nvim", "sindrets/diffview.nvim" },
		keys = {
			{ "<leader>gg", cmd("Neogit"), desc = "Open Git status (Neogit)" },
		},
		opts = {},
	},

	{
		"sindrets/diffview.nvim",
		cond = F.git_ui,
		cmd = { "DiffviewOpen", "DiffviewFileHistory", "DiffviewClose" },
		dependencies = { "nvim-lua/plenary.nvim" },
		keys = {
			{ "<leader>gd", cmd("DiffviewOpen"), desc = "Open Git diff" },
			{ "<leader>gh", cmd("DiffviewFileHistory %"), desc = "Current file Git history" },
			{ "<leader>gq", cmd("DiffviewClose"), desc = "Close Git diff" },
		},
		opts = {},
	},

	-- --------------------------------------------------------------------------
	-- Tool installer (loads only when you run a Mason command)
	-- --------------------------------------------------------------------------
	{
		"mason-org/mason.nvim",
		cmd = { "Mason", "MasonInstall", "MasonUninstall", "MasonUpdate", "MasonLog" },
		opts = { PATH = "skip" }, -- PATH already set in section 2
	},

	{
		"WhoIsSethDaniel/mason-tool-installer.nvim",
		dependencies = { "mason-org/mason.nvim" },
		cmd = { "MasonToolsInstall", "MasonToolsInstallSync", "MasonToolsUpdate", "MasonToolsClean" },
		opts = {
			ensure_installed = mason_tools,
			run_on_start = false, -- run :MasonToolsInstall yourself (once)
		},
	},

	-- --------------------------------------------------------------------------
	-- LSP
	-- --------------------------------------------------------------------------
	{
		"neovim/nvim-lspconfig", -- only provides server definitions (lsp/*.lua)
		cond = F.lsp,
		event = { "BufReadPre", "BufNewFile" },
		dependencies = F.completion == "cmp" and { "hrsh7th/cmp-nvim-lsp" } or {},
		config = function()
			if F.completion == "cmp" then
				local ok, cmp_lsp = pcall(require, "cmp_nvim_lsp")
				if ok then
					vim.lsp.config("*", { capabilities = cmp_lsp.default_capabilities() })
				end
			end

			-- lua_ls is the usual RAM hog: these settings shrink it a lot
			vim.lsp.config("lua_ls", {
				settings = {
					Lua = {
						runtime = { version = "LuaJIT" },
						diagnostics = {
							globals = { "vim" },
							workspaceDelay = -1, -- no background diagnostics of every file
						},
						workspace = {
							checkThirdParty = false,
							maxPreload = 300, -- max files preloaded (default 5000)
							preloadFileSize = 200, -- skip preloading files > 200 KB
							-- Without lazydev, load the whole Neovim runtime (heavier)
							library = (not F.lazydev) and { vim.env.VIMRUNTIME } or nil,
						},
						completion = { workspaceWord = false },
						telemetry = { enable = false },
					},
				},
			})

			if vim.g.lsp_on then
				vim.lsp.enable(enabled_servers())
			end
		end,
	},

	{
		"folke/lazydev.nvim",
		cond = F.lsp and F.lazydev,
		ft = "lua",
		opts = {
			library = { { path = "${3rd}/luv/library", words = { "vim%.uv" } } },
		},
	},

	{
		"folke/trouble.nvim",
		cond = F.trouble,
		cmd = "Trouble",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		keys = {
			{ "<leader>xx", cmd("Trouble diagnostics toggle"), desc = "Toggle workspace diagnostics" },
		},
		opts = {},
	},

	-- --------------------------------------------------------------------------
	-- Formatting & Linting
	-- --------------------------------------------------------------------------
	{
		"stevearc/conform.nvim",
		cond = F.format,
		event = { "BufWritePre" },
		cmd = { "ConformInfo" },
		keys = {
			{
				"<leader>F",
				function()
					require("conform").format({ async = true, lsp_format = "fallback" })
				end,
				desc = "Format current file",
			},
		},
		opts = {
			formatters_by_ft = {
				lua = { "stylua" },
				python = { "ruff_format" },
				sh = { "shfmt" },
				bash = { "shfmt" },
				yaml = { "prettier" },
				json = { "prettier" },
				jsonc = { "prettier" },
				javascript = { "prettier" },
				typescript = { "prettier" },
				markdown = { "prettier" },
				html = { "prettier" },
				css = { "prettier" },
				go = { "gofmt" },
				terraform = { "terraform_fmt" },
				hcl = { "terraform_fmt" },
			},
			formatters = {
				shfmt = { prepend_args = { "-i", "2" } },
			},
			format_on_save = function(bufnr)
				if not vim.g.autoformat or vim.b[bufnr].bigfile then
					return
				end
				return { timeout_ms = 2000, lsp_format = "fallback" }
			end,
		},
	},

	{
		"mfussenegger/nvim-lint",
		cond = F.lint,
		event = { "BufReadPost", "BufNewFile" },
		keys = {
			{
				"<leader>xl",
				function()
					require("lint").try_lint()
				end,
				desc = "Run linter",
			},
		},
		config = function()
			local lint = require("lint")
			lint.linters_by_ft = {
				sh = { "shellcheck" },
				bash = { "shellcheck" },
				python = { "ruff" },
				yaml = { "yamllint" },
				dockerfile = { "hadolint" },
			}
			vim.api.nvim_create_autocmd({ "BufWritePost", "InsertLeave" }, {
				group = vim.api.nvim_create_augroup("DevOpsLint", { clear = true }),
				callback = function(event)
					if vim.g.autolint and not vim.b[event.buf].bigfile then
						lint.try_lint(nil, { ignore_errors = true })
					end
				end,
			})
		end,
	},

	-- --------------------------------------------------------------------------
	-- Autocompletion & Snippets (completion = "cmp")
	-- --------------------------------------------------------------------------
	{
		"hrsh7th/nvim-cmp",
		cond = F.completion == "cmp",
		event = "InsertEnter",
		dependencies = {
			"hrsh7th/cmp-nvim-lsp",
			"hrsh7th/cmp-buffer",
			"hrsh7th/cmp-path",
			"L3MON4D3/LuaSnip",
			"saadparwaiz1/cmp_luasnip",
			{ "rafamadriz/friendly-snippets", cond = F.snippets },
		},
		config = function()
			local cmp = require("cmp")
			local luasnip = require("luasnip")
			if F.snippets then
				require("luasnip.loaders.from_vscode").lazy_load()
			end

			local sources = {
				{ name = "nvim_lsp" },
				{ name = "luasnip" },
				{ name = "path" },
			}
			if F.lsp and F.lazydev then
				table.insert(sources, 1, { name = "lazydev", group_index = 0 })
			end

			cmp.setup({
				enabled = function()
					return vim.g.completion and not vim.b.bigfile and vim.bo.buftype ~= "prompt"
				end,
				snippet = {
					expand = function(args)
						luasnip.lsp_expand(args.body)
					end,
				},
				mapping = cmp.mapping.preset.insert({
					["<C-Space>"] = cmp.mapping.complete(),
					["<C-b>"] = cmp.mapping.scroll_docs(-4),
					["<C-f>"] = cmp.mapping.scroll_docs(4),
					["<C-e>"] = cmp.mapping.abort(),
					["<CR>"] = cmp.mapping.confirm({ select = false }),
					["<Tab>"] = cmp.mapping(function(fallback)
						if cmp.visible() then
							cmp.select_next_item()
						elseif luasnip.expand_or_locally_jumpable() then
							luasnip.expand_or_jump()
						else
							fallback()
						end
					end, { "i", "s" }),
					["<S-Tab>"] = cmp.mapping(function(fallback)
						if cmp.visible() then
							cmp.select_prev_item()
						elseif luasnip.locally_jumpable(-1) then
							luasnip.jump(-1)
						else
							fallback()
						end
					end, { "i", "s" }),
				}),
				sources = cmp.config.sources(sources, { { name = "buffer" } }),
			})
		end,
	},

	-- --------------------------------------------------------------------------
	-- Debugging (DAP) – loads on first debug key
	-- --------------------------------------------------------------------------
	{
		"mfussenegger/nvim-dap",
		cond = F.dap,
		dependencies = {
			"nvim-neotest/nvim-nio",
			"rcarriga/nvim-dap-ui",
			"theHamsta/nvim-dap-virtual-text",
			"mfussenegger/nvim-dap-python",
		},
		keys = {
			{
				"<leader>db",
				function()
					require("dap").toggle_breakpoint()
				end,
				desc = "Toggle breakpoint",
			},
			{
				"<leader>dc",
				function()
					require("dap").continue()
				end,
				desc = "Start / continue debugging",
			},
			{
				"<leader>dn",
				function()
					require("dap").step_over()
				end,
				desc = "Step over",
			},
			{
				"<leader>di",
				function()
					require("dap").step_into()
				end,
				desc = "Step into",
			},
			{
				"<leader>do",
				function()
					require("dap").step_out()
				end,
				desc = "Step out",
			},
			{
				"<leader>dx",
				function()
					require("dap").terminate()
				end,
				desc = "Stop debugging",
			},
			{
				"<leader>du",
				function()
					require("dapui").toggle()
				end,
				desc = "Toggle debug UI",
			},
		},
		config = function()
			local dap = require("dap")
			local dapui = require("dapui")
			dapui.setup()
			require("nvim-dap-virtual-text").setup({})

			local debugpy = vim.fn.stdpath("data")
				.. (
					is_win and "/mason/packages/debugpy/venv/Scripts/python.exe"
					or "/mason/packages/debugpy/venv/bin/python"
				)
			require("dap-python").setup(vim.fn.executable(debugpy) == 1 and debugpy or "python")

			dap.listeners.after.event_initialized["dapui"] = function()
				dapui.open()
			end
			dap.listeners.before.event_terminated["dapui"] = function()
				dapui.close()
			end
			dap.listeners.before.event_exited["dapui"] = function()
				dapui.close()
			end
		end,
	},

	{
		"hat0uma/csvview.nvim",
		cond = F.csv,
		cmd = { "CsvViewEnable", "CsvViewDisable", "CsvViewToggle" },
		opts = {
			view = { display_mode = "border" },
			keymaps = {
				jump_next_field_end = { "<Tab>", mode = { "n", "v" } },
				jump_prev_field_end = { "<S-Tab>", mode = { "n", "v" } },
				jump_next_row = { "<Enter>", mode = { "n", "v" } },
				jump_prev_row = { "<S-Enter>", mode = { "n", "v" } },
			},
		},
	},
}, {
	defaults = { lazy = true },
	install = { colorscheme = { "tokyonight-night", "habamax" } },
	checker = { enabled = false }, -- no background update checks
	change_detection = { enabled = false, notify = false }, -- no file watcher on config
	performance = {
		rtp = {
			disabled_plugins = {
				"gzip",
				"matchit",
				"netrwPlugin",
				"rplugin",
				"tarPlugin",
				"tohtml",
				"tutor",
				"zipPlugin",
			},
		},
	},
})

if not F.colorscheme then
	vim.cmd.colorscheme("habamax")
end

-- ============================================================================
-- 11b. NVCHAD-STYLE SHORTCUTS  (switch: features.nvchad_keys)
-- ----------------------------------------------------------------------------
-- NvChad's best-known keys, adapted so none of them clash with this config.
-- Where NvChad uses a key this config already uses, the NvChad version moves:
--   NvChad <leader>n / <leader>rn (numbers) -> <leader>un / <leader>ur
--   NvChad <leader>x (close buffer)          -> keep using <leader>bd
--   NvChad <leader>h / <leader>v (new terms) -> use <A-h> / <A-v> / <A-i>
-- ============================================================================
if F.nvchad_keys then
	-- Save / copy
	map({ "n", "i", "v" }, "<C-s>", "<cmd>write<CR>", { desc = "Save file" })
	map("n", "<C-c>", "<cmd>%y+<CR>", { desc = "Copy whole file to clipboard" })
	map("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlights" })

	-- Buffers like browser tabs
	map("n", "<Tab>", "<cmd>bnext<CR>", { desc = "Next buffer" })
	map("n", "<S-Tab>", "<cmd>bprevious<CR>", { desc = "Previous buffer" })

	-- Comment toggle (uses Neovim's built-in gc)
	map("n", "<leader>/", "gcc", { desc = "Toggle comment", remap = true })
	map("v", "<leader>/", "gc", { desc = "Toggle comment", remap = true })

	-- Insert-mode movement without leaving insert mode
	map("i", "<C-b>", "<Esc>^i", { desc = "Go to start of line" })
	map("i", "<C-e>", "<End>", { desc = "Go to end of line" })
	map("i", "<C-h>", "<Left>", { desc = "Move left" })
	map("i", "<C-l>", "<Right>", { desc = "Move right" })
	map("i", "<C-j>", "<Down>", { desc = "Move down" })
	map("i", "<C-k>", "<Up>", { desc = "Move up" })

	-- File tree
	map("n", "<C-n>", "<cmd>NvimTreeToggle<CR>", { desc = "Toggle file tree" })

	-- Telescope extras
	map("n", "<leader>fw", "<cmd>Telescope live_grep<CR>", { desc = "Grep words in project" })
	map("n", "<leader>fo", "<cmd>Telescope oldfiles<CR>", { desc = "Old (recent) files" })
	map("n", "<leader>fz", "<cmd>Telescope current_buffer_fuzzy_find<CR>", { desc = "Fuzzy find in this file" })
	map(
		"n",
		"<leader>fa",
		"<cmd>Telescope find_files follow=true no_ignore=true hidden=true<CR>",
		{ desc = "Find all files (incl. hidden/ignored)" }
	)
	map("n", "<leader>ma", "<cmd>Telescope marks<CR>", { desc = "Find marks" })
	map("n", "<leader>cm", "<cmd>Telescope git_commits<CR>", { desc = "Git commits" })
	map("n", "<leader>gt", "<cmd>Telescope git_status<CR>", { desc = "Git status (picker)" })
	map(
		"n",
		"<leader>th",
		"<cmd>Telescope colorscheme enable_preview=true<CR>",
		{ desc = "Pick a theme (live preview)" }
	)

	-- Code
	map("n", "<leader>fm", function()
		require("conform").format({ async = true, lsp_format = "fallback" })
	end, { desc = "Format file" })
	map("n", "<leader>ds", vim.diagnostic.setloclist, { desc = "Diagnostics to location list" })
	map("n", "<leader>ch", "<cmd>Cheatsheet<CR>", { desc = "Cheatsheet" })

	-- Line numbers
	map("n", "<leader>un", "<cmd>set number!<CR>", { desc = "Toggle line numbers" })
	map("n", "<leader>ur", "<cmd>set relativenumber!<CR>", { desc = "Toggle relative numbers" })

	-- Terminals: Alt keys toggle from anywhere, even from inside a terminal
	map({ "n", "t" }, "<A-h>", "<cmd>1ToggleTerm direction=horizontal<CR>", { desc = "Toggle bottom terminal" })
	map({ "n", "t" }, "<A-v>", "<cmd>2ToggleTerm direction=vertical<CR>", { desc = "Toggle side terminal" })
	map({ "n", "t" }, "<A-i>", "<cmd>3ToggleTerm direction=float<CR>", { desc = "Toggle floating terminal" })
	map("t", "<C-x>", [[<C-\><C-n>]], { desc = "Leave terminal mode" })

	-- Two NvChad starter habits. Uncomment if you want them:
	-- map("n", ";", ":", { desc = "Command mode" })  -- note: ';' normally repeats f/t jumps
	-- map("i", "jk", "<Esc>", { desc = "Leave insert mode" })
end

-- ============================================================================
-- 12. BUILT-IN GUIDE   (<leader>?  or  :Cheatsheet)
-- Single source of truth for shortcuts. Edit this text when you add a mapping.
-- ============================================================================
local CHEATSHEET = [[
# Shortcut Guide

  Leader = Space    q / Esc = close    / = search this guide

## GENERAL
  <leader>w             Save file
  <leader>q             Quit window
  ZZ                    Save if changed and quit
  ZQ                    Quit without saving
  <leader>v             Open init.lua
  <leader>nh            Clear search highlights
  n                     Next search match
  N                     Previous search match
  <C-d>                 Half-page down
  <C-u>                 Half-page up

## EDITING
  J  (visual)           Move selection down
  K  (visual)           Move selection up
  <leader>y             Copy to system clipboard
  <leader>Y             Copy line to system clipboard
  <leader>P             Paste from system clipboard
  <leader>p  (visual)   Paste over selection, keep register
  <leader>F             Format file
  u                     Undo
  <C-r>                 Redo
  gcc                   Toggle comment on line
  gc{motion}            Comment lines of a motion (e.g. gcap)
  gc  (visual)          Comment selected lines

## WINDOWS & BUFFERS
  <leader>sv            Vertical split
  <leader>sh            Horizontal split
  <leader>sx            Close split
  <C-h>                 Go to left window
  <C-j>                 Go to lower window
  <C-k>                 Go to upper window
  <C-l>                 Go to right window
  <leader>bn            Next buffer
  <leader>bp            Previous buffer
  <leader>bd            Close buffer

## FILES & SEARCH
  <leader>e             Toggle file tree
  <leader>ff            Find files
  <leader>fg            Grep in project
  <leader>fb            Find open buffers
  <leader>fr            Recent files
  <leader>fh            Search help
  <leader>fk            Search all keymaps
  <leader>ft            Find TODOs
  ]t                    Next TODO
  [t                    Previous TODO

## TERMINAL
  <leader>tt            Terminal at bottom
  <leader>tv            Terminal on the side
  <leader>tf            Floating terminal
  <Esc><Esc>            Leave terminal mode
  <C-h/j/k/l>           Jump to another window from a terminal

## LSP  (starts when you open a matching file)
  gd                    Go to definition
  gD                    Go to declaration
  gr                    Find references
  gI                    Go to implementation
  K                     Hover documentation
  <leader>rn            Rename symbol
  <leader>ca            Code action

## COMPLETION
  <C-Space>             Open completion menu
  <Tab>                 Next item / jump to next snippet field
  <S-Tab>               Previous item / previous snippet field
  <CR>                  Confirm selected item
  <C-e>                 Close menu
  <C-f>                 Scroll docs down (cmp only)
  <C-b>                 Scroll docs up (cmp only)

## DIAGNOSTICS & LINT
  ]d                    Next diagnostic
  [d                    Previous diagnostic
  <leader>xd            Show diagnostic in a float
  <leader>xx            Diagnostics list (Trouble)
  <leader>xl            Run linter now

## GIT
  <leader>gg            Git status (Neogit)
  <leader>gd            Open diff view
  <leader>gq            Close diff view
  <leader>gh            History of current file
  ]h                    Next changed hunk
  [h                    Previous changed hunk
  <leader>hs            Stage hunk
  <leader>hr            Reset hunk
  <leader>hS            Stage whole file
  <leader>hR            Reset whole file
  <leader>hp            Preview hunk
  <leader>hb            Blame current line

## DEBUG
  <leader>db            Toggle breakpoint
  <leader>dc            Start / continue
  <leader>dn            Step over
  <leader>di            Step into
  <leader>do            Step out
  <leader>du            Toggle debug UI
  <leader>dx            Stop debugging

## RESOURCES  (<leader>m…)
  <leader>mm            Resource monitor (snapshot)
  <leader>ml            Resource monitor (live, every 2 s)
     r                    in monitor: refresh
     l                    in monitor: live on / off
     c                    in monitor: free Lua memory
     s                    in monitor: stop all LSP servers
  <leader>ms            Show RAM + LSP count in statusline
  <leader>mk            Kill all LSP servers
  <leader>mg            Free Lua memory
  <leader>mp            Plugin load profile
  <leader>mi            LSP health / info
  <leader>mf            Features menu (saved; restart for plugins)
  
## NVCHAD-STYLE  (features.nvchad_keys)
  <C-s>                 Save (normal, insert, visual)
  <C-c>                 Copy whole file to clipboard
  <Tab> / <S-Tab>       Next / previous buffer
  <leader>/             Toggle comment
  <C-b> / <C-e> (ins)   Start / end of line
  <C-h/j/k/l> (ins)     Move without leaving insert mode
  <C-n>                 Toggle file tree
  <leader>fw / fo / fz  Grep words / recent files / search this file
  <leader>fa            Find all files (incl. hidden)
  <leader>ma / cm / gt  Marks / git commits / git status
  <leader>th            Pick a theme (live preview)
  <leader>fm / ds / ch  Format / diagnostics list / cheatsheet
  <leader>un / ur       Toggle numbers / relative numbers
  <A-h> / <A-v> / <A-i> Toggle bottom / side / floating terminal
  <C-x> (terminal)      Leave terminal mode 

## TOGGLES  (<leader>u…  this session only)
  <leader>ul            LSP on / off (all servers)
  <leader>ud            Diagnostics on / off
  <leader>ut            Treesitter highlight (this buffer)
  <leader>uc            Auto completion on / off
  <leader>uf            Format on save on / off
  <leader>uo            Auto lint on / off
  <leader>ug            Git signs (this buffer)
  <leader>ua            Smooth scroll on / off

## COMMANDS
  :Features             Turn features / servers on or off
  :FeaturesReset        Back to default features
  :Monitor              Resource monitor
  :Cheatsheet           This guide
  :Lazy                 Plugin manager
  :Mason                Tool installer
  :MasonToolsInstall    Install all LSPs / formatters / linters
  :TSUpdate             Update Treesitter parsers
  :ConformInfo          Formatter status
  :checkhealth          Diagnose problems

# Resource Playbook
  1. Measure    <leader>ml shows nvim and every child process
                core nvim is usually 20-50 MB; big numbers are LSP servers
  2. Identify   lua-language-server.exe = lua_ls
                node.exe = pyright / yamlls / jsonls / bashls / ts_ls / dockerls
  3. Stop now   <leader>mk kills all servers (back with <leader>ul or reopening a file)
  4. Turn off   servers: :Features -> servers.<name>  (applies immediately)
  5. Plugins    :Features -> <plugin>, then restart; :Lazy profile shows what loads
  6. Big files  files over bigfile_kb skip Treesitter / LSP / lint automatically
  7. Idle       after lsp_idle_minutes unfocused, servers stop; they restart on return
  Rule          load on demand, run only the servers you need, measure before and after
]]

local function show_cheatsheet()
	open_float("Guide", vim.split(CHEATSHEET, "\n", { trimempty = true }), {
		width = 86,
		height = math.floor(vim.o.lines * 0.8),
		filetype = "markdown",
	})
end

vim.api.nvim_create_user_command("Cheatsheet", show_cheatsheet, { desc = "Shortcut guide" })
map("n", "<leader>?", show_cheatsheet, { desc = "Shortcut guide + resource playbook" })
