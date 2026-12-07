-- ============================================================================
-- Session persistence (persistence.nvim)
-- ============================================================================
-- Per-directory sessions: open buffers, window splits, tabs, sizes, folds and
-- cursor positions, keyed by cwd (and git branch). Composes with the sway
-- session restore, which reopens each kitty terminal in its own directory and
-- relaunches a bare `nvim` there (see /etc/nixos/home/programs/sway-session.nix),
-- so the matching session is auto-loaded for each restored terminal.
--
-- Persistent undo (undofile) is configured separately in `options.lua`.

-- What `:mksession` captures. persistence.save() is just `:mks!`, so it honors
-- this global option rather than any plugin setting. Trim the Neovim default
-- (blank,buffers,curdir,folds,help,tabpages,winsize,terminal) to drop `help` and
-- `terminal`, which would otherwise restore stale help/terminal buffers.
vim.opt.sessionoptions = { 'buffers', 'curdir', 'folds', 'tabpages', 'winsize' }

local persistence = require('persistence')

-- Several nvim can start at once (the sway session restore opens one per terminal);
-- persistence.setup()'s mkdir of its session dir then races and a loser throws E739
-- "file already exists", aborting the rest of init. Pre-create it ourselves (pcall
-- tolerates a concurrent winner) so setup() always finds it present.
pcall(vim.fn.mkdir, vim.fn.stdpath('state') .. '/sessions', 'p')

-- Defaults: sessions are keyed per cwd + git branch and saved on VimLeavePre.
persistence.setup()

-- Auto-resume the cwd's session when nvim starts with no file arguments, so a
-- bare `nvim` (exactly what the sway restore launches) reopens where you left
-- off. `nvim <file>` and `nvim <dir>` (oil) are left untouched. `nested` lets the
-- restored buffers fire FileType/BufRead so ftplugins and LSP still attach.
vim.api.nvim_create_autocmd('VimEnter', {
  nested = true,
  callback = function()
    if vim.fn.argc() == 0 then
      persistence.load()
    end
  end,
})

-- persistence saves on VimLeavePre, but at logout/reboot nvim is signalled and
-- may be killed before that fires. Save on a timer too (like the sway session
-- backstop) so a recent session is always on disk. Guard it with the same
-- condition persistence uses for its exit save -- at least one real, named file
-- buffer -- so an empty or special-buffer-only state never overwrites a good
-- session. `timer_start` runs in the main loop and is cleaned up on exit.
local SKIP_FILETYPES = { gitcommit = true, gitrebase = true, jj = true }

local function has_saveable_buffer()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    -- An oil directory view (buftype=acwrite, unlisted) is worth saving on its
    -- own: the session restores it via `edit <dir>`. Without this, an nvim that
    -- only has oil open (e.g. `nvim .`) would never save a session.
    if vim.bo[buf].filetype == 'oil' then
      return true
    end
    if vim.bo[buf].buftype == ''
      and not SKIP_FILETYPES[vim.bo[buf].filetype]
      and vim.api.nvim_buf_get_name(buf) ~= '' then
      return true
    end
  end
  return false
end

vim.fn.timer_start(30000, function()
  if has_saveable_buffer() then
    pcall(persistence.save)
  end
end, { ['repeat'] = -1 })

-- persistence's own VimLeavePre save skips oil (its filter requires a file
-- buffer), so also save on exit whenever has_saveable_buffer() is true — covers
-- an oil-only nvim (e.g. `nvim .`) quit before the 30s timer fires.
vim.api.nvim_create_autocmd('VimLeavePre', {
  callback = function()
    if has_saveable_buffer() then
      pcall(persistence.save)
    end
  end,
})
