# Custom Plugins

This document describes the plugins made specifically for this configuration.

## Custom Plugins - Index

**Quick Navigation:**
- [Marks](#marks) - Increase usability of marks
- [Terminal](#terminal) - Convenient shortcut for terminal
- [Notepad](#notepad) - Convenient shortcut for notepad
- [Input Method](#input-method) - fcitx5 follows Vim modes

---

## Marks

Displays buffer-local marks in the sign column. Also, adds the ability to toggle marks on and off with the same motion.

**`h + <char>`** - Toggle mark in local buffer (a-z marks).
  - Default `m` command overwritten due to Colemak DH navigation.
  - Enhanced with toggle functionality: press again on same line to remove mark.
  - For global marks across files, use [Harpoon](#harpoon).

---

## Terminal

Opens a persistent, floating terminal. Good for running a process in the background.

- `<leader>t` - Toggle open terminal.
- `<Esc>` - Close terminal (when it is open).

---

## Notepad

Opens a persistent, per-workspace markdown scratch notepad in a floating window. Each workspace gets its own note, which is auto-persisted to disk so it survives across sessions.

- `<leader>n` - Toggle open notepad.
- `<Esc>` - Close notepad (when it is open and in normal mode).
  - When in insert mode, `<Esc>` will toggle to normal mode.
- `<C-s>` - Open a dialogue to save the note to the current workspace.
  - The dialogue allows the user to type the name and file extension of the new file.
  - `<Enter>` - Saves the new file.
  - `<Esc>` / `q` - Exits the save dialogue.

---

## Input Method

Keeps fcitx5 (pinyin / hangul) out of Normal mode, where it would compose keystrokes instead of running commands (`lua/ime.lua`).

- Leaving Insert mode (`<Esc>`, `<C-c>`, `<C-o>`) switches to the base layout. Entering Insert mode again restores the input method if it was on when you left.
- The command line and Terminal mode keep whatever you toggle by hand, but leaving them also switches to the base layout. A `/` search or a terminal prompt typed in CJK won't leave Normal mode composing.
- Starting Neovim, resuming it with `fg`, and focusing its window also switch to the base layout.
- Does nothing when `fcitx5-remote` isn't installed, outside a graphical session, or over SSH.
