# quire.nvim

Long-form prose writing for Neovim: one plugin for the writing surface, the editing pass and the revision history.

- **Draft mode**: a centered column, only the current sentence bright, typewriter scrolling, and no diagnostics or spell checking to interrupt you.
- **Edit mode**: the same page with full margins, Harper grammar diagnostics, and every prose check you switch on (below).
- **Margins**: on the left, each paragraph's word count, a sentence-length sparkline and its grade, plus a running total beside every heading; on the right, footnotes beside their references, AI notes, and an explanation of whatever is under the cursor. Draft mode keeps them quiet (counts and footnotes only).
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

## Checks

Edit mode draws the checks you have switched on. `:Quire check` (or `,c`) opens a panel listing all of them with counts; `<CR>`, `<Space>` or `x` toggles one. Choices persist in `stdpath("data")/quire/checks.json`. `:Quire issues` lists every issue in a location list and `:Quire explain` (`,?`) says what is wrong under the cursor.

| Check | Marks | Default |
|---|---|---|
| `rhythm` | each sentence coloured by length: 1-4, 5-9, 10-17, 18-25, 26+ words | on |
| `difficulty` | hard and very hard sentences (Flesch-Kincaid and length), as a background | off |
| `grammar` | Harper's grammar and spelling diagnostics | on |
| `adverb`, `passive` | -ly adverbs; passive voice | on |
| `hedge`, `filler` | "seems", "sort of"; "very", "really", "of course" | on |
| `complex`, `wordy`, `redundant` | "utilize" for "use"; "in order to"; "end result" | on |
| `cliche` | "at the end of the day" and sixty more | on |
| `expletive` | "There are" and "It is ... that" openings | on |
| `opener`, `monotony` | the same first word twice running; three sentences in a row of one length | on |
| `overused` | a word used three or more times in a paragraph | on |
| `sticky` | sentences made mostly of glue words | on |
| `typography` | double spaces, spaces before punctuation, "--" for a dash, "?!" | on |
| `filter` | "saw", "felt", "noticed" (fiction) | off |

## Commands

`:Quire` on its own (or `,h`) opens a menu of everything below with its key. `:Quire <subcommand>` runs one directly. Commands that act on text take a range, or a scope: `paragraph` (default), `section` or `buffer`.

| Command | What it does |
|---|---|
| `help` | The menu |
| `draft`, `edit` | Toggle a mode; `off` returns to plain |
| `zen`, `focus`, `typewriter` | Toggle one feature |
| `check [name [on\|off]]` | The check panel, or switch one check |
| `issues`, `explain` | Every issue as a location list; what is wrong here |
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

`h` menu, `d` draft, `e` edit, `z` zen, `f` focus, `c` checks, `i` issues, `?` explain, `r` read (visual: selection), `s` stop, `t` synonyms, `n` notes (visual: selection), `N` notes on section, `x` dismiss note, `S` snapshot, `D` diff, `g` stats, `w` sentences. Also `K` define, `]r` and `[r` next and previous note.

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
  zen = { width = 80, height = 0.85, typewriter = true },
  focus = { scope = "sentence", dim_cterm = 244 }, -- "paragraph"; dim_cterm is the colour of unfocused text
  goals = { daily = 500, day_starts_at = 4 },
  checks = {
    enabled = { difficulty = true },      -- defaults; the panel's saved choices win
    rhythm = { 4, 9, 17, 25 },            -- sentence length bucket bounds
    overused = { min_count = 3, min_length = 4 },
  },
  readability = { hard = 10, very_hard = 14, long = 25, very_long = 35 },
  paragraphs = { long = 150, very_long = 250 }, -- margin count colours
  margins = { left = 16, right = 40 },
  harper = { dialect = "American" },
  notes = {
    -- Any command that prints {"notes":[{"quote","kind","note"}]}:
    build_cmd = function(system, text) return { "my-editor", system, text } end,
    style_file = "~/.config/quire/style.md", -- appended to the editor's instructions
  },
  speech = { backend = "auto", voice = "af_heart", speed = 1.0 },
})
```

The page is always centred, like Goyo: an 80-column text column (narrower in small windows), 85% of the screen height, no sign column. Margins use whatever room is left beside it: the left one needs a few columns, the right one 20. Without them, paragraph counts show at the end of each paragraph in edit mode.

Stats are in `stdpath("data")/quire/stats.json` and snapshots in `stdpath("data")/quire/snapshots`.

## Highlight groups

`QuireDim`, `QuireMargin`, `QuireBackdrop`, `QuireLen1` to `QuireLen5` (sentence length), `QuireHard`, `QuireVeryHard`, one group per check (`QuireAdverb`, `QuirePassive`, `QuireHedge`, `QuireFiller`, `QuireComplex`, `QuireWordy`, `QuireCliche`, `QuireRedundant`, `QuireExpletive`, `QuireOpener`, `QuireRepeat`, `QuireSticky`, `QuireMonotone`, `QuireTypo`, `QuireFilter`), the margin groups (`QuireCount*`, `QuireGrade*`, `QuireSection`, `QuireFootnote*`, `QuireNote*`, `QuireExplain*`), `QuireDiffAdd`, `QuireDiffDelete` and `QuireSpeaking`. All are defined with `default = true`, so your colorscheme can override them.

## Development

`make test` runs the headless suite. `nvim -u dev/init.lua file.md` loads the checkout.

MIT licensed.
