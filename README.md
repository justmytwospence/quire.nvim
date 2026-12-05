# quire.nvim

Long-form prose writing for Neovim: one plugin for the writing surface, the editing pass and the revision history.

- **Draft mode**: a centered column, only the current sentence bright, typewriter scrolling, and no diagnostics or spell checking to interrupt you.
- **Edit mode**: Harper grammar diagnostics, a Hemingway-style readability heatmap (long and hard sentences, adverbs, passive voice, qualifiers, a reading grade per paragraph) and overused-word highlighting.
- **Goals and streaks**: net words per day, a daily target and a streak, in your statusline.
- **Read aloud**: the paragraph, section or selection, sentence by sentence with the current sentence highlighted. Uses local Kokoro neural speech through mlx-audio on Apple Silicon, and falls back to macOS `say`.
- **Dictionary and synonyms**: `K` shows the macOS dictionary entry; synonyms come from Datamuse and replace the word under the cursor, keeping its case.
- **AI margin notes**: an editor model reads a paragraph, section or buffer and returns comments as diagnostics. It never rewrites your text. The default command is `pi -p`; any command that prints JSON works.
- **Snapshots and word diff**: named and automatic drafts stored outside your repository, and a word-level diff of the buffer against any snapshot, shown inline.
- **Sentence formatting**: soft wrap by default, undo breaks at punctuation, and optionally `gq` that puts one sentence per line (readable diffs).

## Requirements

- Neovim 0.12 or newer, and `curl`.
- [`harper-ls`](https://writewithharper.com) for grammar (`brew install harper`). Without it, edit mode uses Vim's spell checker.
- [`uv`](https://docs.astral.sh/uv/) (`uvx`) for Kokoro speech. The first read installs mlx-audio and downloads the model.
- macOS for the dictionary helper (needs `swiftc`); `say` and `afplay` for the speech fallback and playback.
- `pi` (or your own `build_cmd`) for AI notes.

## Install

With lazy.nvim:

```lua
{
  "justmytwospence/quire.nvim",
  ft = { "markdown", "text" },
  cmd = "Quire",
  opts = {},
}
```

Run `:checkhealth quire` to see what is available.

## Commands

`:Quire <subcommand>` (default `draft`). Commands that act on text take a range, or a scope: `paragraph` (default), `section` or `buffer`.

| Command | What it does |
|---|---|
| `draft`, `edit` | Toggle a mode; `off` returns to plain |
| `zen`, `focus`, `typewriter`, `heatmap`, `repeats` | Toggle one feature |
| `goal [n]` | Show the status, or set the daily goal |
| `stats` | Today, streak, last week and document totals |
| `read [scope\|stop]` | Read aloud |
| `define [word]`, `synonyms [word]` | Dictionary and synonyms (default: word under cursor) |
| `notes [scope\|clear\|dismiss]` | AI margin notes |
| `snapshot [name]`, `snapshots` | Take a snapshot; pick one to diff against |
| `diff [name\|off]` | Toggle the word diff (default: latest named snapshot) |
| `sentences [scope]`, `unwrap [scope]` | One sentence per line, or join back |

## Keymaps

Buffer-local in prose buffers (`keys = false` turns them off). `<LocalLeader>` keys:

`d` draft, `e` edit, `z` zen, `f` focus, `r` read (visual: selection), `s` stop, `t` synonyms, `n` notes (visual: selection), `N` notes on section, `x` dismiss note, `S` snapshot, `D` diff, `g` stats, `w` sentences. Also `K` define, `]r` and `[r` next and previous note.

## Statusline

`require("quire").statusline()` returns `DRAFT 312/500 words · 4d streak` (empty outside prose buffers). With lualine:

```lua
{ function() return require("quire").statusline() end, cond = function() return package.loaded.quire ~= nil end }
```

## Configuration

The defaults are in [`lua/quire/config.lua`](lua/quire/config.lua). The ones you are most likely to change:

```lua
require("quire").setup({
  wrap = "soft",                          -- "sentence": gq puts one sentence per line
  zen = { width = 80, typewriter = true },
  focus = { scope = "sentence" },         -- or "paragraph"
  goals = { daily = 500, day_starts_at = 4 },
  readability = { hard = 10, very_hard = 14, long = 25, very_long = 35 },
  harper = { dialect = "American" },
  notes = {
    -- Any command that prints {"notes":[{"quote","kind","note"}]}:
    build_cmd = function(system, text) return { "my-editor", system, text } end,
    style_file = "~/.config/quire/style.md", -- appended to the editor's instructions
  },
  speech = { backend = "auto", voice = "af_heart", speed = 1.0 },
})
```

Stats are in `stdpath("data")/quire/stats.json` and snapshots in `stdpath("data")/quire/snapshots`.

## Highlight groups

`QuireDim`, `QuireBackdrop`, `QuireHard`, `QuireVeryHard`, `QuireAdverb`, `QuirePassive`, `QuireQualifier`, `QuireRepeat`, `QuireGrade`, `QuireDiffAdd`, `QuireDiffDelete`, `QuireSpeaking`. All are defined with `default = true`, so your colorscheme can override them.

## Development

`make test` runs the headless suite. `nvim -u dev/init.lua file.md` loads the checkout.

MIT licensed.
