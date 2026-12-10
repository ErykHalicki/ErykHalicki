vim.cmd [[
  call plug#begin()
  Plug 'nvim-neo-tree/neo-tree.nvim', { 'branch': 'v3.x' }
  Plug 'gcmt/taboo.vim'
  Plug 'hrsh7th/nvim-cmp'
  Plug 'hrsh7th/cmp-buffer'
  Plug 'hrsh7th/cmp-path'
  Plug 'hrsh7th/cmp-nvim-lsp'
  Plug 'hrsh7th/cmp-cmdline'
  Plug 'neovim/nvim-lspconfig'
  Plug 'nvim-treesitter/nvim-treesitter'
  Plug 'nvimtools/none-ls.nvim'
  Plug 'nvim-lua/plenary.nvim'
  Plug 'scottmckendry/cyberdream.nvim'
  Plug 'ray-x/lsp_signature.nvim'
  Plug 'glepnir/lspsaga.nvim'
  Plug 'echasnovski/mini.icons'
  Plug 'MeanderingProgrammer/render-markdown.nvim'
  Plug 'HakonHarnes/img-clip.nvim'
  Plug '3rd/image.nvim'
  Plug '~/notes/nvim'
  Plug 'lervag/vimtex'
  Plug 'micangl/cmp-vimtex'
  Plug 'f3fora/cmp-spell'
  Plug 'nvim-lualine/lualine.nvim'
  Plug 'justinhj/battery.nvim'
  Plug 'MunifTanjim/nui.nvim'
  Plug 'rcarriga/nvim-notify'
  Plug 'folke/noice.nvim'
  call plug#end()
]]


require('mini.icons').setup()
MiniIcons.mock_nvim_web_devicons()

local function copy_node_path(state)
  local node = state.tree:get_node()
  if node.type ~= "file" and node.type ~= "directory" then return end
  local path = node:get_id()
  vim.fn.setreg("+", path)
  vim.notify("Copied " .. path)
end

local binary_exts = {
  pdf = true, png = true, jpg = true, jpeg = true, gif = true, webp = true, avif = true,
  heic = true, bmp = true, tiff = true, ico = true, mp4 = true, mov = true, mkv = true,
  webm = true, mp3 = true, wav = true, flac = true, m4a = true, zip = true, docx = true,
  xlsx = true, pptx = true, key = true, pages = true, numbers = true,
}

-- known binary extension, or a NUL byte in the first 8KB (the same sniff git uses)
local function is_binary_file(path)
  if binary_exts[vim.fn.fnamemodify(path, ":e"):lower()] then return true end
  local f = io.open(path, "rb")
  if not f then return false end
  local head = f:read(8000) or ""
  f:close()
  return head:find("\0", 1, true) ~= nil
end

-- :Tree trees are position=current, which neo-tree opens files into in place;
-- send their files to the last editor window instead, like the sidebar does
local function open_node(state)
  local node = state.tree:get_node()
  if node.type ~= "file" or state.current_position ~= "current" then
    require("neo-tree.sources.filesystem.commands").open(state)
    return
  end
  local winid, is_neo_tree = require("neo-tree.utils").get_appropriate_window(state)
  if is_neo_tree then
    vim.cmd("botright vnew")
  else
    vim.api.nvim_set_current_win(winid)
  end
  vim.cmd.edit(vim.fn.fnameescape(node:get_id()))
end

local function go_to_dir(state)
  vim.ui.input({ prompt = "Go to folder: ", default = state.path .. "/", completion = "dir" }, function(input)
    if not input or input == "" then return end
    local path = vim.fn.fnamemodify(vim.fn.expand(input), ":p"):gsub("/$", "")
    if vim.fn.isdirectory(path) == 0 then
      vim.notify("Not a folder: " .. path, vim.log.levels.WARN)
      return
    end
    require("neo-tree.sources.filesystem").navigate(state, path)
  end)
end

require('neo-tree').setup({
  -- off: its version schedules a bare `q!` per WinClosed, so a noice float closing alongside `:x`
  -- queued a second one that closed whatever tab you landed in (often TR). See the WinClosed below
  close_if_last_window = false,
  -- ask in the command line (with Tab completion) instead of neo-tree's own popups
  use_popups_for_input = false,
  open_files_do_not_replace_types = { "terminal", "Trouble", "qf", "edgy", "notestree" },
  window = {
    mappings = {
      -- NERDTree-style `m` menu: press m, a popup lists the actions, press a letter to pick
      ["m"] = { "show_help", nowait = false, config = { title = "Menu", prefix_key = "m" } },
      ["ma"] = { "add", desc = "add file (end with / for a folder)", config = { show_path = "absolute" } },
      ["mA"] = { "add_directory", desc = "add folder", config = { show_path = "absolute" } },
      ["mm"] = { "move", desc = "move", config = { show_path = "absolute" } },
      ["mr"] = { "rename", desc = "rename" },
      ["mc"] = { "copy", desc = "copy", config = { show_path = "absolute" } },
      ["md"] = { "delete", desc = "delete" },
      ["my"] = { "copy_to_clipboard", desc = "yank (copy) to clipboard" },
      ["mx"] = { "cut_to_clipboard", desc = "cut to clipboard" },
      ["mp"] = { "paste_from_clipboard", desc = "paste from clipboard" },
      ["mi"] = { "show_file_details", desc = "file info" },
      ["mR"] = { "refresh", desc = "refresh tree" },
      ["Y"] = { copy_node_path, desc = "copy path to clipboard" },
      ["mY"] = { copy_node_path, desc = "copy path to clipboard" },
      -- file-changing actions only live in the `m` menu, so a stray keypress can't touch files
      ["a"] = "none",
      ["A"] = "none",
      ["d"] = "none",
      ["T"] = "none",
      ["U"] = "none",
      ["r"] = "none",
      ["y"] = "none",
      ["x"] = "none",
      ["p"] = "none",
      ["c"] = "none",
    },
  },
  filesystem = {
    -- refresh the tree when files change outside nvim (terminal, lazygit, claude)
    use_libuv_file_watcher = true,
    window = {
      mappings = {
        ["u"] = "navigate_up",
        ["mh"] = { "toggle_hidden", desc = "show/hide hidden files" },
        ["mg"] = { go_to_dir, desc = "go to folder (type a path)" },
        ["b"] = "none",
        ["<cr>"] = { open_node, desc = "open" },
        -- double-clicking the root folder goes up to its parent
        ["<2-LeftMouse>"] = { function(state)
          local node = state.tree:get_node()
          if node:get_depth() == 1 then
            require("neo-tree.sources.filesystem.commands").navigate_up(state)
          elseif node.type == "file" and is_binary_file(node:get_id()) then
            vim.cmd({ cmd = "Open", args = { node:get_id() } })
          else
            open_node(state)
          end
        end, desc = "open (binaries via :Open), or go up if on the root folder" },
      },
    },
  },
  default_component_configs = {
    indent = {
      expander_collapsed = '▸',
      expander_expanded = '▾',
    },
  },
})

-- neo-tree takes typed paths literally, so ~/foo would create a folder named "~"; expand it first.
-- Full-path prompts also get nvim's own file completion, which understands ~ and absolute paths.
do
  local inputs = require("neo-tree.ui.inputs")
  local neo_input = inputs.input
  inputs.input = function(prompt, default_value, callback, options, completion)
    if type(default_value) == "string" and default_value:sub(1, 1) == "/" then
      completion = "file"
    end
    return neo_input(prompt, default_value, function(value)
      if type(value) == "string" and (value == "~" or value:sub(1, 2) == "~/") then
        value = vim.env.HOME .. value:sub(2)
      end
      callback(value)
    end, options, completion)
  end
end

-- :Tree [dir] stacks another independent tree under the lowest one in the sidebar
vim.api.nvim_create_user_command("Tree", function(opts)
  local dir = vim.fn.fnamemodify(vim.fn.expand(opts.args ~= "" and opts.args or vim.fn.getcwd()), ":p")
  local last
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.bo[vim.api.nvim_win_get_buf(w)].filetype == "neo-tree" then last = w end
  end
  if not last then
    vim.cmd("Neotree show dir=" .. vim.fn.fnameescape(dir))
    return
  end
  vim.api.nvim_set_current_win(last)
  -- neo-tree pins its window height, so unpin it or the split steals lines from the notes panel
  vim.wo[last].winfixheight = false
  vim.cmd(("belowright %dnew"):format(math.max(math.floor(vim.api.nvim_win_get_height(last) / 2), 1)))
  vim.wo[last].winfixheight = true
  vim.cmd("Neotree position=current dir=" .. vim.fn.fnameescape(dir))
end, { nargs = "?", complete = "dir" })

vim.api.nvim_create_autocmd("VimEnter", {
  pattern = "*",
  callback = function()
    if not vim.g.start_in_progress then vim.cmd("Neotree show") end
  end,
})

vim.api.nvim_create_autocmd("TabNew", {
  pattern = "*",
  callback = function()
    -- :Start opens its own trees one at a time (see wait_for_tree)
    if not vim.g.start_in_progress then vim.cmd("Neotree show") end
  end,
})

-- close a tab once only sidebars (neo-tree, notes tree) are left in it, and only that tab
local sidebar_fts = { ["neo-tree"] = true, notestree = true }
local function is_float(w) return vim.api.nvim_win_get_config(w).relative ~= "" end
vim.api.nvim_create_autocmd("WinClosed", {
  callback = function(args)
    local closing = tonumber(args.match)
    if not closing or not vim.api.nvim_win_is_valid(closing) or is_float(closing) then return end
    local tab = vim.api.nvim_win_get_tabpage(closing)
    vim.schedule(function()
      if vim.g.start_in_progress or not vim.api.nvim_tabpage_is_valid(tab) then return end
      local any = false
      for _, w in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
        if not is_float(w) then
          if not sidebar_fts[vim.bo[vim.api.nvim_win_get_buf(w)].filetype] then return end
          any = true
        end
      end
      if not any then return end
      if #vim.api.nvim_list_tabpages() > 1 then
        vim.cmd.tabclose(vim.api.nvim_tabpage_get_number(tab))
      else
        local ok, err = pcall(vim.cmd, "qa")
        if not ok then vim.notify(err, vim.log.levels.WARN) end
      end
    end)
  end,
})

-- neo-tree's file watcher only redraws trees in the current tab and just marks the rest dirty,
-- so files made from the claude/lazygit/terminal tabs never showed up. Redraw on coming back.
vim.api.nvim_create_autocmd("TabEnter", {
  callback = function()
    require("neo-tree.sources.manager").refresh("filesystem")
  end,
})

-- GENERAL EDITOR SETTINGS

vim.o.termguicolors = true
vim.cmd("syntax enable")
vim.cmd("filetype plugin indent on")
vim.opt.mouse = 'a'
vim.opt.clipboard:append { 'unnamed', 'unnamedplus' }

-- no display means a remote session: the clipboard goes through the terminal (OSC 52), which
-- termbridge hands to the clipboard of the machine you're sitting at
if vim.fn.has('mac') == 0 and not (vim.env.DISPLAY or vim.env.WAYLAND_DISPLAY) then
  local osc52 = require('vim.ui.clipboard.osc52')
  vim.g.clipboard = {
    name = 'OSC 52',
    copy = { ['+'] = osc52.copy('+'), ['*'] = osc52.copy('*') },
    paste = { ['+'] = osc52.paste('+'), ['*'] = osc52.paste('*') },
  }
end
vim.opt.tabstop = 4
vim.opt.shiftwidth = 4
vim.opt.expandtab = true
vim.opt.number = true
vim.opt.hlsearch = false
vim.opt.showmode = false
vim.opt.cmdheight = 0

-- reload buffers changed on disk (e.g. edits made by claude in another tab)
vim.opt.autoread = true
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold" }, {
  command = "checktime",
})

-- Let a bell from a :terminal job through to the outer terminal, while keeping
-- every editing bell (end of buffer, bad command, completion, ...) silent.
-- Neovim defaults to belloff=all, which swallows terminal bells too; this is
-- that default list minus "term" and "shell".
vim.opt.belloff = "backspace,cursor,complete,copy,ctrlg,error,esc,hangul,lang,mess,showmatch,operator,register,spell,wildmode"

-- skip the slow sound-alike pass and cap suggestions; cmp-spell calls spellsuggest() on every keystroke
vim.opt.spellsuggest = "fast,8"

-- TERMINAL MODE ESC MAPPING
vim.keymap.set("t", "<Esc><Esc>", [[<C-\><C-n>]])

-- SPLIT NAVIGATION: Shift+Arrow moves focus between windows
vim.keymap.set("n", "<S-Up>",    "<C-w>k", {})
vim.keymap.set("n", "<S-Down>",  "<C-w>j", {})
vim.keymap.set("n", "<S-Left>",  "<C-w>h", {})
vim.keymap.set("n", "<S-Right>", "<C-w>l", {})
vim.keymap.set("t", "<S-Up>",    [[<C-\><C-n><C-w>k]], {})
vim.keymap.set("t", "<S-Down>",  [[<C-\><C-n><C-w>j]], {})
vim.keymap.set("t", "<S-Left>",  [[<C-\><C-n><C-w>h]], {})
vim.keymap.set("t", "<S-Right>", [[<C-\><C-n><C-w>l]], {})

require("cyberdream").setup({
    transparent = false,

    -- Reduce the overall saturation of colours for a more muted look
    saturation = 0.6, -- accepts a value between 0 and 1. 0 will be fully desaturated (greyscale) and 1 will be the full color (default)

    -- Enable italics comments
    italic_comments = true,

    -- Replace all fillchars with ' ' for the ultimate clean look
    hide_fillchars = false,

    -- Apply a modern borderless look to pickers like Telescope, Snacks Picker & Fzf-Lua
    borderless_pickers = false,

    -- Set terminal colors used in `:terminal`
    terminal_colors = true,

    -- Disable or enable colorscheme extensions
    extensions = {
        telescope = true,
        notify = true,
        mini = true,
    },

colors = {
    bg = "#000000",             
    bg_alt = "#000000",
    bg_highlight = "#586e75",
    bg_solid = "#000000",
    fg = "#e6ffe6",
    grey = "#839496",
    blue = "#268bd2",
    green = "#82f042",
    cyan = "#2aa198",
    red = "#99ffcc",
    yellow = "#EFA110",
    magenta = "#99ffcc",
    pink = "#99ffcc",
    orange = "#EFA110",
    purple = "#EFA110",
}
})


vim.cmd("colorscheme cyberdream")


vim.api.nvim_set_hl(0, "@type",         { fg = "#EFA110", italic = true })
vim.api.nvim_set_hl(0, "@type.builtin", { fg = "#EFA110", italic = true })
vim.api.nvim_set_hl(0, "Constant", { fg = "#EFA110" })
vim.api.nvim_set_hl(0, "String", { fg = "#EFA110" })

-- syntax highlighting

-- Compat shim: nvim-treesitter's `master` branch is frozen for Neovim <=0.11
-- and its query_predicates.lua (set-lang-from-info-string!, downcase!, etc.)
-- assumes match[id] is a single TSNode. Neovim 0.12 dropped the old `all=false`
-- opt that used to collapse captures for it, so match[id] is now always a
-- TSNode[] list, which crashes those handlers (e.g. on markdown code fences).
-- Unwrap list captures back to a single node before handlers run.
do
  local tsquery = vim.treesitter.query
  local function unwrap_match(match)
    return setmetatable({}, {
      __index = function(_, id)
        local v = match[id]
        if type(v) == "table" then
          return v[#v]
        end
        return v
      end,
    })
  end

  local add_predicate = tsquery.add_predicate
  tsquery.add_predicate = function(name, handler, opts)
    add_predicate(name, function(match, ...)
      return handler(unwrap_match(match), ...)
    end, opts)
  end

  local add_directive = tsquery.add_directive
  tsquery.add_directive = function(name, handler, opts)
    add_directive(name, function(match, ...)
      return handler(unwrap_match(match), ...)
    end, opts)
  end
end

require'nvim-treesitter.configs'.setup {
  ensure_installed = { "cpp", "python", "markdown", "markdown_inline", "latex" },
  highlight = {
    enable = true,
    additional_vim_regex_highlighting = false,
  },
}

-- formatting

local null_ls = require("null-ls")

null_ls.setup({
  sources = {
    null_ls.builtins.formatting.clang_format,
    null_ls.builtins.formatting.black.with({
      extra_args = { "--fast" }  -- optional, makes black faster
    }),
  },
  on_attach = function(client, bufnr)
    if client:supports_method("textDocument/formatting") then
      vim.api.nvim_create_autocmd("BufWritePre", {
        buffer = bufnr,
        callback = function()
          vim.lsp.buf.format({ bufnr = bufnr, async = false })
        end,
      })
    end
  end,
})

require('render-markdown').setup({})
require('render-markdown').enable()

-- inline images in markdown via sixel (ttyd runs with enableSixel); needs ImageMagick on this machine
do
  local ok, image = pcall(require, 'image')
  if ok and vim.fn.executable('magick') == 1 then
    -- image.nvim reads getwininfo().leftcol, which Neovim <= 0.10 doesn't provide; fill it from winsaveview
    local getwininfo = vim.fn.getwininfo
    vim.fn.getwininfo = function(...)
      local infos = getwininfo(...)
      for _, info in ipairs(infos) do
        if info.leftcol == nil then
          info.leftcol = vim.api.nvim_win_call(info.winid, function()
            return vim.fn.winsaveview().leftcol
          end)
        end
      end
      return infos
    end
    -- ttyd's pty reports no pixel size, so image.nvim assumes 8x16px cells; use the browser's real cell size instead
    local term = require('image.utils').term
    local get_size = term.get_size
    vim.g.image_cell_px = vim.g.image_cell_px or { 7, 14 }
    term.get_size = function()
      local size = get_size()
      if not size then return size end
      local w, h = vim.g.image_cell_px[1], vim.g.image_cell_px[2]
      return vim.tbl_extend('force', size, {
        cell_width = w,
        cell_height = h,
        screen_x = size.screen_cols * w,
        screen_y = size.screen_rows * h,
      })
    end
    vim.api.nvim_create_user_command('ImageCell', function(opts)
      local w, h = opts.fargs[1], opts.fargs[2]
      if not (tonumber(w) and tonumber(h)) then
        return vim.notify('cell px: ' .. table.concat(vim.g.image_cell_px, 'x') .. '  (usage: :ImageCell W H)')
      end
      vim.g.image_cell_px = { tonumber(w), tonumber(h) }
      require('image').clear()
      vim.cmd('edit')
    end, { nargs = '*' })
    -- image.nvim re-renders on the next tick after every scroll/edit; wait for a pause instead (trailing edge, per target)
    local scheduler = require('image/utils/render_scheduler')
    local timers = {}
    local clear_scheduler = scheduler.clear
    scheduler.schedule = function(key, callback)
      local timer = timers[key] or vim.uv.new_timer()
      timers[key] = timer
      timer:stop()
      timer:start(vim.g.image_render_debounce_ms or 150, 0, vim.schedule_wrap(callback))
    end
    scheduler.clear = function()
      for _, timer in pairs(timers) do timer:stop() end
      clear_scheduler()
    end
    image.setup({
      backend = 'sixel',
      processor = 'magick_cli',
      integrations = {
        markdown = {
          enabled = true,
          only_render_image_at_cursor = false,
          download_remote_images = false,
          clear_in_insert_mode = true,
          filetypes = { 'markdown' },
        },
      },
      max_width_window_percentage = 60,
      max_height_window_percentage = 50,
      window_overlap_clear_enabled = true,
    })
  end
end

-- notes vault: Obsidian-style image paste + `notes` CLI wrapper

require('img-clip').setup({
  default = {
    dir_path = "media",
    relative_to_current_file = true,
    use_absolute_path = false,
    file_name = "%Y-%m-%d-%H-%M-%S",
    prompt_for_file_name = false,
  },
})
vim.keymap.set("n", "<leader>v", "<cmd>PasteImage<CR>", { desc = "paste image" })

-- in markdown, `p` pastes the clipboard image if there is one, otherwise normal put
vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function(ev)
    vim.keymap.set("n", "p", function()
      local info = vim.fn.has('mac') == 1 and vim.fn.system({ "osascript", "-e", "clipboard info" }) or ''
      if info:match("PNGf") or info:match("TIFF") then
        vim.cmd("PasteImage")
      else
        vim.api.nvim_feedkeys(vim.v.count1 .. '"' .. vim.v.register .. "p", "n", false)
      end
    end, { buffer = ev.buf, desc = "paste (image-aware)" })
  end,
})

do
  local ok, notes = pcall(require, "notes")   -- only if ~/notes is cloned
  if ok then notes.setup({ cli = "notes", prefix = "<leader>n" }) end
end

-- statusline

-- bibcite.lua and prose_stats.lua live next to this file in the dotfiles repo; ~/.config/nvim/init.lua is a symlink to it
local dotfiles_dir = vim.fn.fnamemodify(vim.fn.resolve(debug.getinfo(1, 'S').source:sub(2)), ':h')
local prose_stats = dofile(dotfiles_dir .. '/prose_stats.lua')
prose_stats.setup()

require('battery').setup({})
require('lualine').setup({
  options = {
    theme = 'cyberdream',
    globalstatus = true,
    section_separators = '',
    component_separators = '',
  },
  sections = {
    lualine_a = { 'mode' },
    lualine_b = { 'branch', 'diff' },
    lualine_c = { 'filename' },
    lualine_x = { prose_stats.component, 'filetype' },
    lualine_y = { { require('battery').get_status_line } },
    lualine_z = { { function() return os.date('%H:%M') end } },
  },
})

-- cmdline / messages in floating UI so lualine sits flush at the bottom

require('notify').setup({ background_colour = "#000000" })
require('noice').setup({
  cmdline = {
    view = "cmdline_popup",
  },
  lsp = {
    override = {
      ["vim.lsp.util.convert_input_to_markdown_lines"] = true,
      ["vim.lsp.util.stylize_markdown"] = true,
      ["cmp.entry.get_documentation"] = true,
    },
  },
  presets = {
    bottom_search = false,
    long_message_to_split = true,
  },
})

-- autocomplete

local cmp = require('cmp')

-- cmp's preview only replaces text before the cursor, so mid-word it would leave the
-- rest of the word dangling; just highlight there and let <CR> do the replacing
local function select_behavior()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  local mid_word = vim.api.nvim_get_current_line():sub(col + 1):match('^[%w_]') ~= nil
  return mid_word and cmp.SelectBehavior.Select or cmp.SelectBehavior.Insert
end

cmp.setup({
  -- wait for a pause in typing/deleting before querying sources (defaults 60/30)
  performance = { debounce = 350, throttle = 200, fetching_timeout = 200 },

  mapping = {
    ['<Tab>'] = function(fallback)
      if cmp.visible() then
        cmp.select_next_item({ behavior = select_behavior() })
      else
        fallback()
      end
    end,

    ['<S-Tab>'] = function(fallback)
      if cmp.visible() then
        cmp.select_prev_item({ behavior = select_behavior() })
      else
        fallback()
      end
    end,

    ['<CR>'] = cmp.mapping.confirm({ select = true }),
  },

  sources = {
    { name = 'nvim_lsp' },
    { name = 'buffer' },
    { name = 'path' },
  }
})

require('cmp_vimtex').setup({})

cmp.register_source('bibcite', dofile(dotfiles_dir .. '/bibcite.lua').new())

-- cmp-spell only looks at the word up to the cursor; this wrapper hands it the whole
-- word around the cursor and makes the chosen suggestion replace all of it
do
  local cmp_spell = require('cmp-spell')
  local whole_word = setmetatable({}, { __index = cmp_spell.new() })

  function whole_word:get_position_encoding_kind()
    return 'utf-8'
  end

  function whole_word:complete(params, callback)
    local ctx = params.context
    local rest = ctx.cursor_after_line:match('^[%w_\128-\255]*')
    local range = {
      start = { line = ctx.cursor.line, character = params.offset - 1 },
      ['end'] = { line = ctx.cursor.line, character = ctx.cursor.col - 1 + #rest },
    }
    local word = (ctx.cursor_before_line:match('[%w_\128-\255]*$') or '') .. rest
    if word == '' or vim.fn.spellbadword(word)[1] == '' then
      return callback({ items = {}, isIncomplete = false })
    end
    local word_ctx = setmetatable({ cursor_before_line = ctx.cursor_before_line .. rest }, { __index = ctx })
    local word_params = setmetatable({ context = word_ctx }, { __index = params })
    cmp_spell.complete(self, word_params, function(response)
      for _, item in ipairs(response.items) do
        item.textEdit = { newText = item.label, range = range }
      end
      callback(response)
    end)
  end

  cmp.register_source('spell_word', whole_word)
end

-- inside \cite{...} only bibcite shows; the second group is the fallback everywhere else
cmp.setup.filetype('tex', {
  sources = cmp.config.sources(
    { { name = 'bibcite' } },
    { { name = 'vimtex' }, { name = 'spell_word', option = { keep_all_entries = true } }, { name = 'buffer' }, { name = 'path' } }
  ),
})

-- on a cursor move in insert mode (not one caused by typing), close the menu and, once the
-- cursor rests, re-run spell completion for the word under it; bibcite goes first so
-- \cite{...} still gets keys. Running it on every arrow press made held arrows crawl
local recheck_sources = cmp.config.sources(
  { { name = 'bibcite' } },
  { { name = 'spell_word', option = { keep_all_entries = true } } }
)
local recheck_group = vim.api.nvim_create_augroup('spell_recheck', { clear = true })

-- cmp-spell reads suggestions from vim's spell checker, so spell has to be on in these buffers
vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'markdown', 'tex', 'plaintex', 'text', 'gitcommit' },
  callback = function(args)
    vim.opt_local.spell = true
    vim.opt_local.spelllang = 'en_ca'

    local last_tick = vim.b[args.buf].changedtick
    local timer = vim.uv.new_timer()
    vim.api.nvim_clear_autocmds({ group = recheck_group, buffer = args.buf })
    vim.api.nvim_create_autocmd('CursorMovedI', {
      group = recheck_group,
      buffer = args.buf,
      callback = function()
        local tick = vim.b[args.buf].changedtick
        if tick ~= last_tick then
          last_tick = tick
          return
        end
        timer:stop()
        if cmp.visible() then cmp.close() end
        local pos = vim.api.nvim_win_get_cursor(0)
        timer:start(300, 0, vim.schedule_wrap(function()
          if vim.api.nvim_get_current_buf() ~= args.buf or vim.fn.mode() ~= 'i' then return end
          if vim.b[args.buf].changedtick ~= last_tick then return end
          local now = vim.api.nvim_win_get_cursor(0)
          if now[1] ~= pos[1] or now[2] ~= pos[2] then return end
          local col = now[2]
          local line = vim.api.nvim_get_current_line()
          local word_char = '[%w_\128-\255]'
          if line:sub(col, col):match(word_char) or line:sub(col + 1, col + 1):match(word_char) then
            cmp.complete({ config = { sources = recheck_sources } })
          end
        end))
      end,
    })
    vim.api.nvim_create_autocmd('InsertLeave', {
      group = recheck_group,
      buffer = args.buf,
      callback = function() timer:stop() end,
    })
  end,
})

cmp.setup.filetype({ 'markdown', 'text', 'gitcommit' }, {
  sources = {
    { name = 'spell_word', option = { keep_all_entries = true } },
    { name = 'buffer' },
    { name = 'path' },
  },
})

-- LSP setup
local lspconfig = require('lspconfig')

-- Python LSP (pyright)
lspconfig.pyright.setup({
  settings = {
    python = {
      analysis = {
        typeCheckingMode = "off",  -- or "off" to disable completely
        diagnosticSeverityOverrides = {
          reportGeneralTypeIssues = "none",
        },
      },
    },
  },
  on_attach = function(client, bufnr)
    -- Signature help while typing
    require('lsp_signature').on_attach({
      bind = true,
      floating_window = true,
      hint_enable = false,
    }, bufnr)
  end,
  capabilities = require('cmp_nvim_lsp').default_capabilities(),
})

vim.keymap.set('n', 'K', vim.lsp.buf.hover, {})
vim.keymap.set('n', 'gd', vim.lsp.buf.definition, {})
vim.keymap.set('n', 'vc', '<cmd>VimtexCompile<CR>', {})

for i = 1, 9 do
  vim.keymap.set('n', tostring(i), i .. 'gt', {})
end

-- vimtex
vim.cmd([[
function! VimtexFollowAltMain() abort
  let l:alt = getbufvar('#', 'vimtex', {})
  if empty(l:alt) || !exists('b:vimtex') || l:alt.tex ==# b:vimtex.tex | return | endif
  let l:file = expand('%:p')
  for l:src in l:alt.get_sources()
    if l:file ==# simplify(l:alt.root . '/' . l:src)
      let b:vimtex_id = getbufvar('#', 'vimtex_id')
      let b:vimtex = l:alt
      return
    endif
  endfor
endfunction
augroup vimtex_follow_alt_main
  autocmd!
  autocmd BufEnter *.tex call VimtexFollowAltMain()
augroup END
]])
-- vimtex's matchparen reparses delimiters on every cursor move; treesitter replaces its regex syntax
vim.g.vimtex_matchparen_enabled = 0
vim.g.vimtex_syntax_enabled = 0
vim.g.vimtex_quickfix_mode = 0
vim.g.vimtex_view_method = 'general'
vim.g.vimtex_view_general_viewer = 'true'
vim.api.nvim_create_autocmd('User', {
  pattern = 'VimtexEventView',
  callback = function() vim.cmd('Open ' .. vim.fn.eval('b:vimtex.viewer.out()')) end,
})

-- CUSTOM COMMANDS
-- the file itself goes through the terminal, so it opens in the browser of the machine you're
-- sitting at however many ssh hops away nvim is (termbridge on that machine receives it)
local function term_send(seq)
  if vim.env.TMUX then seq = '\027Ptmux;' .. (seq:gsub('\027', '\027\027')) .. '\027\\' end
  if vim.api.nvim_ui_send then
    vim.api.nvim_ui_send(seq)
  else
    vim.api.nvim_chan_send(2, seq)
  end
end

-- transfers go one at a time: the escape codes carry no id, so interleaved chunks would mix files.
-- termbridge acks every chunk; keeping a few in flight stops nvim queueing a whole video in memory
-- faster than ssh drains it, and no ack at all means nothing on the other end is listening
local open_queue = {}
local open_watch = {}
local function open_next()
  local job = open_queue[1]
  if not job then return end
  local path = job.path
  local f = io.open(path, 'rb')
  if not f then
    table.remove(open_queue, 1)
    return vim.schedule(open_next)
  end
  local size = f:seek('end')
  f:seek('set')
  local inflight, done, timer = 0, false, vim.uv.new_timer()
  local ack
  local function finish(msg)
    vim.api.nvim_del_autocmd(ack)
    timer:stop()
    timer:close()
    f:close()
    table.remove(open_queue, 1)
    if msg then
      open_queue = {}
      if open_watch[path] and not job.show then
        open_watch[path]:close()
        open_watch[path] = nil
      end
      return job.show and vim.notify(msg, vim.log.levels.ERROR)
    end
    vim.schedule(open_next)
  end
  local function pump()
    while not done and inflight < 4 do
      local data = f:read(768 * 1024)
      if not data then
        done = true
        term_send('\027]1337;FileEnd\007')
        break
      end
      inflight = inflight + 1
      term_send('\027]1337;FilePart=' .. vim.base64.encode(data) .. '\007')
    end
    if done and inflight == 0 then return finish() end
    timer:start(5000, 0, vim.schedule_wrap(function()
      finish('Open: no reply from termbridge (is this terminal running under it?)')
    end))
  end
  ack = vim.api.nvim_create_autocmd('TermResponse', {
    callback = function(ev)
      local seq = type(ev.data) == 'table' and ev.data.sequence or ev.data
      if not seq then return end
      if seq:find('1337;FileAck', 1, true) then
        inflight = inflight - 1
        pump()
      elseif seq:find('1337;FileSend', 1, true) then
        if size > 20 * 1024 * 1024 then
          vim.notify(string.format('Open: sending %.0f MB', size / 1024 / 1024))
        end
        pump()
      elseif seq:find('1337;FileLocal', 1, true) then
        finish()
      end
    end,
  })
  -- key names the source, so termbridge saves every send of it to the same local file. id lets it
  -- spot that it can see this very file (same path, device and inode) and open it in place, in which
  -- case it answers FileLocal and no data is sent; otherwise it answers FileSend
  local st = vim.uv.fs_stat(path)
  term_send('\027]1337;MultipartFile=name=' .. vim.base64.encode(vim.fn.fnamemodify(path, ':t'))
    .. ';size=' .. size .. ';inline=0;key=' .. vim.base64.encode(vim.uv.os_gethostname() .. ':' .. path)
    .. ';id=' .. vim.base64.encode(string.format('%d:%d:', st.dev, st.ino) .. path)
    .. ';open=' .. (job.show and 1 or 0) .. '\007')
  timer:start(5000, 0, vim.schedule_wrap(function()
    finish('Open: no reply from termbridge (is this terminal running under it?)')
  end))
end

local function open_enqueue(path, show)
  for i = 2, #open_queue do
    if open_queue[i].path == path then
      open_queue[i].show = open_queue[i].show or show
      return
    end
  end
  table.insert(open_queue, { path = path, show = show })
  if #open_queue == 1 then open_next() end
end

-- an :Open'ed file is resent quietly whenever it changes (e.g. vimtex recompiling), over the copy
-- termbridge already has, so refreshing the browser tab shows the new version. Polling stat works on
-- any filesystem; waiting for it to sit still for half a second skips half-written PDFs
local function open_follow(path)
  if open_watch[path] then return end
  local poll, settle = vim.uv.new_fs_poll(), vim.uv.new_timer()
  poll:start(path, 1000, function(err)
    if err then return end
    settle:start(500, 0, vim.schedule_wrap(function()
      -- pdflatex writes %%EOF last, so a PDF without it is still being written; its next write retriggers
      if path:lower():match('%.pdf$') then
        local f = io.open(path, 'rb')
        local tail = f and f:seek('set', math.max(0, f:seek('end') - 32)) and f:read('*a') or ''
        if f then f:close() end
        if not tail:find('%%EOF', 1, true) then return end
      end
      open_enqueue(path, false)
    end))
  end)
  open_watch[path] = {
    close = function()
      poll:close()
      settle:close()
    end,
  }
end

vim.api.nvim_create_user_command('Open', function(opts)
  local path = vim.fn.fnamemodify(opts.args ~= '' and opts.args or vim.fn.expand('%:p'), ':p')
  if vim.fn.filereadable(path) == 0 then
    return vim.notify('Open: cannot read ' .. path, vim.log.levels.ERROR)
  end
  open_enqueue(path, true)
  open_follow(path)
end, { nargs = '?', complete = 'file' })


-- neo-tree debounces every filesystem navigate under one global key, and a finished show hops focus
-- back to the window it started in, so a second show fired before the first lands gets dropped or
-- steals focus later. Block until the current tab's tree has rendered and the debounce window passed.
local function wait_for_tree()
  local manager = require("neo-tree.sources.manager")
  vim.wait(3000, function()
    local state = manager.get_state("filesystem")
    return state._ready and state.winid and vim.api.nvim_win_is_valid(state.winid)
  end, 10)
  vim.wait(150)
end

-- opens a new tab running claude, named "Claude N" with the lowest N no open tab is using,
-- placed right after the last Claude tab so they stay grouped
local function open_claude_tab()
  local used, last_claude = {}, nil
  for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
    local n = vim.t[tab].claude_index
    if n then
      used[n] = true
      last_claude = tab
    end
  end
  local n = 0
  while used[n] do n = n + 1 end

  vim.cmd("silent! tabnew")
  local tab = vim.api.nvim_get_current_tabpage()
  if last_claude then
    vim.cmd("silent! tabmove " .. vim.api.nvim_tabpage_get_number(last_claude))
  end
  vim.t[tab].claude_index = n
  -- the TabNew autocmd may have put a tree in this tab; run the terminal in the main window
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
    if vim.bo[vim.api.nvim_win_get_buf(w)].filetype ~= "neo-tree" then
      vim.api.nvim_set_current_win(w)
      break
    end
  end
  vim.cmd("silent! terminal")
  vim.cmd("silent! TabooRename Claude " .. n)
  vim.fn.chansend(vim.b.terminal_job_id, "claude\n")
  return tab, vim.api.nvim_get_current_win()
end

-- :Claude opens another claude tab with a tree on its left
vim.api.nvim_create_user_command("Claude", function()
  local _, win = open_claude_tab()
  if not vim.g.start_in_progress then
    vim.schedule(function()
      if not vim.api.nvim_win_is_valid(win) then return end
      vim.api.nvim_set_current_win(win)
      local has_tree = false
      for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        if vim.bo[vim.api.nvim_win_get_buf(w)].filetype == "neo-tree" then has_tree = true end
      end
      if not has_tree then pcall(vim.cmd, "Tree") end
      wait_for_tree()
      vim.api.nvim_set_current_win(win)
      vim.cmd("startinsert")
    end)
  end
end, {})

-- startup command: tabs end up as Claude | TR | Editor | lazygit, with Claude focused
vim.api.nvim_create_user_command("Start", function()
  vim.g.start_in_progress = true

  -- the editor is built in the first tab, where `nvim <file>` already loaded the file
  local editor_tab = vim.api.nvim_get_current_tabpage()
  vim.cmd("silent! TabooRename Editor")

  vim.cmd("silent! tabnew")
  vim.cmd("silent! terminal")
  vim.cmd("silent! TabooRename TR")
  local tr_tab = vim.api.nvim_get_current_tabpage()

  local claude_tab, claude_win = open_claude_tab()

  vim.cmd("silent! tabnew")
  vim.cmd("silent! terminal")
  vim.cmd("silent! TabooRename lazygit")
  vim.fn.chansend(vim.b.terminal_job_id, "lazygit\n")

  vim.api.nvim_set_current_tabpage(claude_tab)
  vim.cmd("silent! tabmove 0")
  vim.api.nvim_set_current_tabpage(tr_tab)
  vim.cmd("silent! tabmove 1")
  vim.api.nvim_set_current_tabpage(editor_tab)
  vim.cmd("redraw")

  -- `-c Start` runs before VimEnter; lay out the trees once startup is done
  vim.schedule(function()
    vim.api.nvim_set_current_tabpage(editor_tab)
    pcall(vim.cmd, "Neotree show")
    wait_for_tree()
    pcall(vim.cmd, "NotesTree")
    pcall(vim.cmd, "wincmd l")

    vim.api.nvim_set_current_tabpage(claude_tab)
    if vim.api.nvim_win_is_valid(claude_win) then
      vim.api.nvim_set_current_win(claude_win)
      pcall(vim.cmd, "Tree")
      wait_for_tree()
      vim.api.nvim_set_current_win(claude_win)
      vim.cmd("startinsert")
    end
    vim.g.start_in_progress = false
  end)
end, {})

--close everything command
vim.api.nvim_create_user_command('Nuke', function()
  vim.cmd('wa')
  -- not bufdo: deleting a terminal can leave a tab with only a tree, which close_if_last_window
  -- closes mid-loop, so bufdo stops early and xa hits E948 on the terminals it never reached
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == 'terminal' then
      pcall(vim.api.nvim_buf_delete, buf, { force = true })
    end
  end
  vim.cmd('silent! Neotree close')
  vim.cmd('xa')
end, {})

-- lowercase aliases for :Start and :Nuke
vim.cmd([[cnoreabbrev <expr> start (getcmdtype() == ':' && getcmdline() ==# 'start') ? 'Start' : 'start']])
vim.cmd([[cnoreabbrev <expr> nuke  (getcmdtype() == ':' && getcmdline() ==# 'nuke')  ? 'Nuke'  : 'nuke']])
