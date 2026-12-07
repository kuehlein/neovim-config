-- ============================================================================
-- Session persistence (persistence.nvim)
-- ============================================================================
-- Per-directory sessions: open buffers, window splits, tabs, sizes, folds and
-- cursor positions, keyed by cwd (and git branch). Composes with the sway
-- session restore, which reopens each kitty terminal in its own directory and
-- relaunches a bare `nvim` there (see /etc/nixos/home/programs/sway-session.nix),
-- so the matching session is auto-loaded for each restored terminal; a dir with
-- no file session falls back to oil (see the VimEnter autocmd below).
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

local SKIP_FILETYPES = { gitcommit = true, gitrebase = true, jj = true }

-- Is a real, named file buffer open? Gates both the autosave (don't persist an
-- empty/special-only state) and the oil fallback below.
local function has_file_buffer()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buf].buftype == ''
      and not SKIP_FILETYPES[vim.bo[buf].filetype]
      and vim.api.nvim_buf_get_name(buf) ~= '' then
      return true
    end
  end
  return false
end

-- On a bare `nvim` (no file args — exactly what the sway restore launches),
-- resume the cwd's session, then fall back to oil if nothing was restored:
--   * a file session reopens its buffers/splits/folds (left as-is);
--   * a dir that only had oil open saves no useful session (mksession can't
--     capture oil's unlisted buffer — `nvim .` is dropped via %argdel), so just
--     reopen oil on the cwd rather than landing on the empty intro screen.
-- `nested` lets restored buffers fire FileType/BufRead so ftplugins + LSP attach.
vim.api.nvim_create_autocmd('VimEnter', {
  nested = true,
  callback = function()
    if vim.fn.argc() ~= 0 then
      return
    end
    persistence.load()
    if not has_file_buffer() then
      vim.cmd('edit .') -- oil.nvim renders the directory
    end
  end,
})

-- persistence saves on VimLeavePre, but at logout/reboot nvim is signalled and
-- may be killed before that fires. Save on a timer too (like the sway session
-- backstop) so a recent session is always on disk — only while a real file buffer
-- is open, so an empty or oil-only state never overwrites a good session.
-- `timer_start` runs in the main loop and is cleaned up on exit.
vim.fn.timer_start(30000, function()
  if has_file_buffer() then
    pcall(persistence.save)
  end
end, { ['repeat'] = -1 })
