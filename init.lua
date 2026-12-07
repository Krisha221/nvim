-- ============================================================================
-- Windows DevOps IDE (Neovim 0.11.3+)
-- Location: %LOCALAPPDATA%\nvim\init.lua
--
-- System Prerequisites:
--   Git, PowerShell 7 (or 5.1), Node.js/npm, Python 3, Go, Terraform CLI,
--   ripgrep (for Telescope grep), and a C compiler (for Treesitter).
-- ============================================================================

-- Set leader keys before loading plugins so mappings bind correctly
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- nvim-tree replaces netrw; disable netrw before anything loads
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

local map = vim.keymap.set
local function cmd(command)
	return "<cmd>" .. command .. "<CR>"
end

-- ============================================================================
-- 1. EDITOR OPTIONS
-- ============================================================================
local opt = vim.opt

-- Line numbers & UI
opt.number = true
opt.relativenumber = true
opt.termguicolors = true
opt.signcolumn = "yes" -- Prevent layout shift when git/diagnostic signs appear
opt.cursorline = true
-- opt.colorcolumn = "100"
opt.colorcolumn = ""
opt.laststatus = 3 -- Single global statusline across all splits
opt.showmode = false -- Mode is already shown in lualine
opt.wrap = false
opt.scrolloff = 8
opt.sidescrolloff = 8

-- Indentation (2 spaces default; formatters override per language)
opt.expandtab = true
opt.shiftwidth = 2
opt.tabstop = 2
opt.softtabstop = 2
opt.smartindent = true

-- Files & Undo
opt.swapfile = false
opt.backup = false
opt.undofile = true -- Persist undo history across sessions
opt.undolevels = 10000
opt.confirm = true -- Prompt to save instead of failing on :q

-- Windows & Splits
opt.splitright = true
opt.splitbelow = true
opt.mouse = "a"

-- Search & Completion
opt.ignorecase = true
opt.smartcase = true -- Case-sensitive if search contains uppercase
opt.completeopt = { "menu", "menuone", "noselect" }
opt.clipboard = "unnamedplus"

-- Timings
opt.updatetime = 250 -- Faster CursorHold & gitsigns updates
opt.timeoutlen = 400 -- Faster which-key popup

-- ============================================================================
-- 2. WINDOWS POWERSHELL INTEGRATION
-- ============================================================================
local ps = (vim.fn.executable("pwsh.exe") == 1 and "pwsh.exe")
	or (vim.fn.executable("powershell.exe") == 1 and "powershell.exe")

if ps then
	opt.shell = ps
	-- Values from :help shell-powershell. Don't "simplify" these:
	-- shellredir/shellpipe must exit with $LastExitCode or :make, :grep and
	-- :read !cmd break, and shellxquote must be empty.
	opt.shellcmdflag = "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -Command "
		.. "[Console]::InputEncoding=[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new();"
		.. "$PSDefaultParameterValues['Out-File:Encoding']='utf8';"
		.. "Remove-Alias -Force -ErrorAction SilentlyContinue tee;"
	opt.shellredir = '2>&1 | %%{ "$_" } | Out-File %s; exit $LastExitCode'
	opt.shellpipe = '2>&1 | %%{ "$_" } | tee %s; exit $LastExitCode'
	opt.shellquote = ""
	opt.shellxquote = ""
end

-- ============================================================================
-- 3. AUTOCOMMANDS
-- ============================================================================
local general_group = vim.api.nvim_create_augroup("DevOpsGeneral", { clear = true })

-- Briefly highlight yanked text
vim.api.nvim_create_autocmd("TextYankPost", {
	group = general_group,
	callback = function()
		vim.hl.on_yank({ timeout = 150 })
	end,
})

-- Restore last cursor position when reopening a file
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

-- ============================================================================
-- 4. CORE KEYMAPS (Non-Plugin)
-- ============================================================================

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

-- Terminal mode (works in any terminal, not just toggleterm ones)
map("t", "<Esc><Esc>", [[<C-\><C-n>]], { desc = "Exit terminal mode" })
map("t", "<C-h>", [[<C-\><C-n><C-w>h]], { desc = "Focus left window" })
map("t", "<C-j>", [[<C-\><C-n><C-w>j]], { desc = "Focus lower window" })
map("t", "<C-k>", [[<C-\><C-n><C-w>k]], { desc = "Focus upper window" })
map("t", "<C-l>", [[<C-\><C-n><C-w>l]], { desc = "Focus right window" })

-- Diagnostics (Built-in)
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
-- 5. PLUGIN MANAGER BOOTSTRAP (lazy.nvim)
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

-- ============================================================================
-- 6. PLUGINS (Grouped by Function with Co-located Keymaps)
-- ============================================================================
require("lazy").setup({

	-- --------------------------------------------------------------------------
	-- UI & Navigation
	-- --------------------------------------------------------------------------
	{
		"folke/tokyonight.nvim",
		priority = 1000,
		config = function()
			vim.cmd.colorscheme("tokyonight-night")
		end,
	},

	{
		"nvim-lualine/lualine.nvim",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		opts = {
			options = { globalstatus = true }, -- matches laststatus = 3
		},
	},

	{
		"folke/which-key.nvim",
		event = "VeryLazy",
		opts = {},
	},

	{
		"nvim-tree/nvim-tree.lua",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		-- Load at startup: netrw is disabled, so `nvim .` needs the tree ready
		lazy = false,
		keys = {
			{ "<leader>e", cmd("NvimTreeToggle"), desc = "Toggle file tree" },
		},
		opts = {
			view = { width = 30 },
			renderer = { group_empty = true },
			git = { enable = true },
		},
	},

	{
		"nvim-telescope/telescope.nvim",
		dependencies = { "nvim-lua/plenary.nvim" },
		cmd = "Telescope", -- so :Telescope works before any key is pressed
		keys = {
			{ "<leader>ff", cmd("Telescope find_files"), desc = "Find files" },
			{ "<leader>fg", cmd("Telescope live_grep"), desc = "Search project (grep)" },
			{ "<leader>fb", cmd("Telescope buffers"), desc = "Find open buffers" },
			{ "<leader>fr", cmd("Telescope oldfiles"), desc = "Recent files" },
			{ "<leader>fh", cmd("Telescope help_tags"), desc = "Search help tags" },
		},
		opts = {},
	},

	{
		"nvim-mini/mini.animate", -- repo moved from echasnovski/
		event = "VeryLazy",
		config = function()
			local animate = require("mini.animate")
			animate.setup({
				cursor = { timing = animate.gen_timing.linear({ duration = 80, unit = "total" }) },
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
	-- Syntax & Treesitter
	-- --------------------------------------------------------------------------
	-- NOTE: the master branch is frozen and supports Neovim 0.11 only.
	-- Before upgrading to Neovim 0.12, switch to the main branch (new API).
	{
		"nvim-treesitter/nvim-treesitter",
		branch = "master",
		lazy = false,
		build = ":TSUpdate",
		config = function()
			require("nvim-treesitter.configs").setup({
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
				highlight = { enable = true },
				indent = { enable = true },
			})
		end,
	},

	-- --------------------------------------------------------------------------
	-- Terminal (Each layout uses a separate ID so they don't overwrite each other)
	-- --------------------------------------------------------------------------
	{
		"akinsho/toggleterm.nvim",
		version = "*",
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
	-- Git Integration
	-- --------------------------------------------------------------------------
	{
		"lewis6991/gitsigns.nvim",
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
		cmd = "Neogit",
		dependencies = { "nvim-lua/plenary.nvim", "sindrets/diffview.nvim" },
		keys = {
			{ "<leader>gg", cmd("Neogit"), desc = "Open Git status (Neogit)" },
		},
		opts = {},
	},

	{
		"sindrets/diffview.nvim",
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
	-- LSP, Tool Installer & Diagnostics UI
	-- --------------------------------------------------------------------------
	{
		"mason-org/mason.nvim",
		opts = {},
	},

	{
		"WhoIsSethDaniel/mason-tool-installer.nvim",
		dependencies = { "mason-org/mason.nvim" },
		opts = {
			ensure_installed = {
				"stylua",
				"ruff",
				"shfmt",
				"prettier",
				"shellcheck",
				"yamllint",
				"hadolint",
				"debugpy",
			},
		},
	},

	{
		"neovim/nvim-lspconfig",
		dependencies = { "hrsh7th/cmp-nvim-lsp" },
		config = function()
			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("DevOpsLspKeys", { clear = true }),
				callback = function(event)
					local function lmap(lhs, rhs, desc, extra)
						map(
							"n",
							lhs,
							rhs,
							vim.tbl_extend("force", {
								buffer = event.buf,
								silent = true,
								desc = desc,
							}, extra or {})
						)
					end

					lmap("gd", vim.lsp.buf.definition, "Go to definition")
					lmap("gD", vim.lsp.buf.declaration, "Go to declaration")
					-- nowait: skips the wait for 0.11's built-in grn/gra/grr/gri maps
					lmap("gr", vim.lsp.buf.references, "Find references", { nowait = true })
					lmap("gI", vim.lsp.buf.implementation, "Go to implementation")
					lmap("K", function()
						vim.lsp.buf.hover({ border = "rounded" })
					end, "Hover documentation")
					lmap("<leader>rn", vim.lsp.buf.rename, "Rename symbol")
					lmap("<leader>ca", vim.lsp.buf.code_action, "Code action")
				end,
			})

			vim.lsp.config("*", {
				capabilities = require("cmp_nvim_lsp").default_capabilities(),
			})

			vim.lsp.config("lua_ls", {
				settings = {
					Lua = {
						runtime = { version = "LuaJIT" },
						diagnostics = { globals = { "vim" } },
						workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME } },
						telemetry = { enable = false },
					},
				},
			})
		end,
	},

	{
		"mason-org/mason-lspconfig.nvim",
		dependencies = { "mason-org/mason.nvim", "neovim/nvim-lspconfig" },
		opts = {
			ensure_installed = {
				"lua_ls",
				"pyright",
				"bashls",
				"yamlls",
				"jsonls",
				"terraformls",
				"dockerls",
				"docker_compose_language_service",
				"ts_ls",
			},
			automatic_enable = true,
		},
	},

	{
		"folke/trouble.nvim",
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
			format_on_save = {
				timeout_ms = 2000,
				lsp_format = "fallback",
			},
		},
	},

	{
		"mfussenegger/nvim-lint",
		event = { "BufReadPre", "BufNewFile" },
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
				callback = function()
					lint.try_lint(nil, { ignore_errors = true })
				end,
			})
		end,
	},

	-- --------------------------------------------------------------------------
	-- Autocompletion & Snippets
	-- --------------------------------------------------------------------------
	{
		"hrsh7th/nvim-cmp",
		event = "InsertEnter",
		dependencies = {
			"hrsh7th/cmp-nvim-lsp",
			"hrsh7th/cmp-buffer",
			"hrsh7th/cmp-path",
			"L3MON4D3/LuaSnip",
			"saadparwaiz1/cmp_luasnip",
			"rafamadriz/friendly-snippets",
		},
		config = function()
			local cmp = require("cmp")
			local luasnip = require("luasnip")
			require("luasnip.loaders.from_vscode").lazy_load()

			cmp.setup({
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
				sources = cmp.config.sources({
					{ name = "nvim_lsp" },
					{ name = "luasnip" },
					{ name = "path" },
				}, {
					{ name = "buffer" },
				}),
			})
		end,
	},

	-- --------------------------------------------------------------------------
	-- Debugging (DAP)
	-- --------------------------------------------------------------------------
	{
		"mfussenegger/nvim-dap",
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

			local debugpy = vim.fn.stdpath("data") .. "/mason/packages/debugpy/venv/Scripts/python.exe"
			require("dap-python").setup(vim.fn.executable(debugpy) == 1 and debugpy or "python")

			-- Wrapped: listeners receive (session, body), which dapui.open/close
			-- would otherwise take as their options table.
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
		opts = {
			view = {
				display_mode = "border", -- Draws neat vertical borders (│) between columns
			},
			keymaps = {
				-- Excel-like cell navigation
				jump_next_field_end = { "<Tab>", mode = { "n", "v" } },
				jump_prev_field_end = { "<S-Tab>", mode = { "n", "v" } },
				jump_next_row = { "<Enter>", mode = { "n", "v" } },
				jump_prev_row = { "<S-Enter>", mode = { "n", "v" } },
			},
		},
		cmd = { "CsvViewEnable", "CsvViewDisable", "CsvViewToggle" },
	},
})

-- ============================================================================
-- 7. SHORTCUT CHEAT SHEET
-- ============================================================================
-- Leader key = Space. Pressing <space> in normal mode opens which-key menu.
--
-- GENERAL
-- <leader>w        Save file
-- <leader>q        Quit window
-- ZZ               Save if changed and quit
-- ZQ               Quit without saving
-- <leader>v        Open init.lua
-- <leader>nh       Clear search highlights
-- n / N            Next / previous search result
-- <C-d> / <C-u>    Half-page down / up
--
-- EDITING
-- J / K            Move visual selection down / up
-- <leader>y        Copy to system clipboard
-- <leader>Y        Copy line to clipboard
-- <leader>P        Paste from clipboard
-- <leader>p        Paste over selection, preserve register
-- <leader>F        Format current file
-- u / <C-r>        Undo / redo
--
-- COMMENTING (Neovim Native Built-in Feature)
-- Neovim includes a powerful built-in commenting operator (no external plugin needed).
-- It automatically detects the correct comment syntax for your filetype
-- (e.g., `--` for Lua, `//` for Go/JS, `#` for Python/Bash/Terraform).
--
-- gcc              Toggle comment on the current line
-- gc{motion}       Comment every line the motion touches (always whole lines),
--                  e.g. gcap = paragraph, gc3j = this line plus the next 3
-- gc (visual)      Comment the selected lines
--
-- WINDOWS AND BUFFERS
-- <leader>sv       Vertical split
-- <leader>sh       Horizontal split
-- <leader>sx       Close split
-- <C-h/j/k/l>      Navigate windows
-- <leader>bn       Next buffer
-- <leader>bp       Previous buffer
-- <leader>bd       Close buffer
--
-- FILE TREE
-- <leader>e        Toggle NvimTree
--
-- FIND (TELESCOPE)
-- <leader>ff       Find files
-- <leader>fg       Search project (grep)
-- <leader>fb       Find open buffers
-- <leader>fr       Recent files
-- <leader>fh       Help tags
-- <leader>ft       Find TODOs
--
-- TERMINAL
-- <leader>tt       Bottom terminal
-- <leader>tv       Vertical terminal
-- <leader>tf       Floating terminal
-- <Esc><Esc>       Exit terminal mode
-- <C-h/j/k/l>      Jump to another window straight from a terminal
--
-- LSP
-- gd               Go to definition
-- gD               Go to declaration
-- gr               Find references
-- gI               Go to implementation
-- K                Hover documentation
-- <leader>rn       Rename symbol
-- <leader>ca       Code action
--
-- COMPLETION
-- <C-Space>        Open completion
-- <Tab>            Next item / snippet jump
-- <S-Tab>          Previous item / snippet jump
-- <CR>             Confirm completion
-- <C-e>            Close completion
-- <C-f> / <C-b>    Scroll documentation
--
-- DIAGNOSTICS AND LINTING
-- ]d / [d          Next / previous diagnostic
-- <leader>xd       Show diagnostic float
-- <leader>xx       Trouble diagnostics toggle
-- <leader>xl       Run linter
-- ]t / [t          Next / previous TODO
--
-- GIT
-- <leader>gg       Git status (Neogit)
-- <leader>gd       Review diff (Diffview)
-- <leader>gh       Current file history
-- <leader>gq       Close diff
-- ]h / [h          Next / previous Git hunk
-- <leader>hs       Stage hunk
-- <leader>hr       Reset hunk
-- <leader>hS       Stage buffer
-- <leader>hR       Reset buffer
-- <leader>hp       Preview hunk
-- <leader>hb       Blame current line
--
-- DEBUGGING
-- <leader>db       Toggle breakpoint
-- <leader>dc       Start / continue debugging
-- <leader>dn       Step over
-- <leader>di       Step into
-- <leader>do       Step out
-- <leader>du       Toggle debug UI
-- <leader>dx       Stop debugging
--
-- USEFUL COMMANDS
-- :checkhealth
-- :Mason
-- :Lazy
-- :TSUpdate
-- :ConformInfo
--
--
-- sometimes screen looks like it's split after using `nvim tree toggle` then to clear it use `:set colorcolumn=`
--
-- ============================================================================
