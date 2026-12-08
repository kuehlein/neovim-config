-- ============================================================================
-- fcitx5 input method <-> modal editing
-- ============================================================================
-- A CJK input method (pinyin / hangul) composes keystrokes, which breaks
-- Normal mode: hjkl, `:`, Esc etc. get composed instead of acting as commands.
-- So drop to the base layout whenever Neovim leaves a mode you type text in,
-- and restore the method when going back into Insert mode if it was on when
-- you last left it.
--
--   Insert, Replace, Select   remembered, restored on the way back in
--   Command line, Terminal    left as you toggle it by hand (so fzf-lua's
--                             terminal prompt never opens in pinyin), but
--                             still dropped on the way out
--
-- Starting, resuming (`fg`) and regaining focus also drop to the base layout,
-- in case the method was left on in the shell or another terminal tab.
--
-- ModeChanged rather than InsertEnter/InsertLeave: InsertLeave doesn't fire
-- for i_CTRL-C, and neither covers the command line or Terminal mode.
--
-- No-op without fcitx5-remote, outside a graphical session, or over SSH (where
-- fcitx5-remote would steer the desktop's input method, not yours).

local exe = vim.fn.exepath('fcitx5-remote')
if exe == ''
  or not (vim.env.WAYLAND_DISPLAY or vim.env.DISPLAY)
  or vim.env.SSH_CONNECTION or vim.env.SSH_TTY
then
  return
end

local TIMEOUT = 1000 -- ms. A call takes ~2ms; this only bounds a hung daemon.

local group = vim.api.nvim_create_augroup('Fcitx5Ime', { clear = true })
local disabled = false
local was_active = false -- method was on when Insert mode was last left
local pending            -- async `-o`, possibly still in flight
local session            -- current typing mode; `.live` once it waited for a key

-- After a crash or timeout, stop for the session instead of paying for it on
-- every mode change.
local function disable(why)
  if disabled then return end
  disabled = true
  pcall(vim.api.nvim_del_augroup_by_id, group)
  vim.schedule(function()
    vim.notify(('ime.lua: fcitx5-remote %s; input method switching is off until restart'):format(why),
      vim.log.levels.WARN)
  end)
end

-- Start `fcitx5-remote --check [flag]`. `--check` makes it exit 1 without
-- calling fcitx5 when the daemon isn't running; a plain call would
-- D-Bus-activate (launch) it.
local function spawn(flag)
  local ok, obj = pcall(vim.system, { exe, '--check', flag }, { text = true, timeout = TIMEOUT })
  if ok then return obj end
  disable('could not be run')
end

-- Run it to completion: stdout on success, nil if fcitx5 isn't running.
local function call(flag)
  local obj = spawn(flag)
  if not obj then return end
  local res = obj:wait()
  if not res or res.code == 124 then return disable('timed out') end
  if res.code == 0 and res.signal == 0 then return res.stdout end
  if res.code ~= 1 then -- 1: not running
    disable(('failed (exit %d, signal %d)'):format(res.code, res.signal))
  end
end

-- `fcitx5-remote` prints 2 when a method is active, 1 for the base layout.
local function is_active()
  local out = call()
  if out then return vim.trim(out) == '2' end
end

-- Kind of mode, by the first character of mode() (:h mode()).
local KINDS = {
  i = 'insert', R = 'insert', s = 'insert', S = 'insert', ['\19'] = 'insert', -- Insert, Replace, Select
  c = 'text', t = 'text', -- Command line, Terminal
}
local function kind(mode)
  return KINDS[mode:sub(1, 1)] or 'normal'
end

-- Into a typing mode. Deferred until Neovim next waits for a key, so a round
-- trip within one batch of keys (`.`, a macro, `:normal`, a mapping like
-- `o<Esc>`) never spawns anything, and can't race the `-c` in leave().
local function enter(restore)
  local this = {}
  session = this
  vim.schedule(function()
    if session ~= this or disabled then return end -- already left again
    this.live = true
    if restore and was_active then pending = spawn('-o') end
  end)
end

-- Out of a typing mode (or into a different kind of one).
local function leave(remember)
  local this = session
  session = nil
  if not (this and this.live) then return end -- never waited for a key: nothing to undo
  if pending then -- an `-o` landing after the `-c` would leave the method on
    pending:wait()
    pending = nil
  end
  local on = is_active()
  if on == nil then return end
  if remember then was_active = on end
  if on then call('-c') end
end

vim.api.nvim_create_autocmd('ModeChanged', {
  group = group,
  callback = function()
    local from, to = kind(vim.v.event.old_mode), kind(vim.v.event.new_mode)
    if from == to then return end
    if from ~= 'normal' then leave(from == 'insert') end
    if to ~= 'normal' then enter(to == 'insert') end
  end,
})

-- Starting or resuming (`fg`): arriving with the method on -- from the shell
-- Neovim was started or `fg`-ed from, or another terminal tab -- would leave
-- Normal mode composing. Drop it, but DON'T remember it: Neovim usually opens to
-- edit code, not to pick up the shell's Chinese.
vim.api.nvim_create_autocmd({ 'VimEnter', 'VimResume' }, {
  group = group,
  callback = function()
    if kind(vim.api.nvim_get_mode().mode) == 'normal' and is_active() then
      call('-c')
    end
  end,
})

-- Regaining focus: the method may have been switched on while Neovim was
-- unfocused and in Normal mode -- picking a language from the taskbar unfocuses
-- Neovim, and Normal mode is where you usually are when you do. Drop it so
-- Normal mode stays clean, but REMEMBER it, so going into Insert restores what
-- you just picked.
vim.api.nvim_create_autocmd('FocusGained', {
  group = group,
  callback = function()
    if kind(vim.api.nvim_get_mode().mode) == 'normal' and is_active() then
      was_active = true
      call('-c')
    end
  end,
})
