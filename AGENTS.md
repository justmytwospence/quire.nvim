# quire.nvim

Long-form prose plugin for Neovim (Lua). Layout: `plugin/quire.lua` (the `:Quire` command), `lua/quire/*.lua` (one module per feature), `helper/define.swift` (macOS dictionary), `tests/`.

- Run `make test` before every commit; it must end with `N passed, 0 failed`.
- Develop with `nvim -u dev/init.lua file.md`. Never edit the installed copy under `~/.local/share/nvim/lazy`.
- Pure logic (`text.lua`, the `analyze` functions, `clean`, `format`, `parse`, `place`) takes no buffer and is tested directly; rows are 1-based and columns are 0-based bytes.
- Release: push `main`, then bump the `commit` pin for `justmytwospence/quire.nvim` in `~/Projects/dotfiles/home/dot_config/nvim/init.lua` in a dotfiles worktree and land it with `bin/land`.
