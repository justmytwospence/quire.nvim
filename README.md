# quire.nvim

Long-form prose writing for Neovim: one plugin for the writing surface, the editing pass and the revision history.

## Use

Three things to remember:

- `<Leader>z` turns the **writing page** on and off: a centred column like Goyo, only the sentence you are on lit, the line you are typing kept in the middle of the screen, and word counts and footnotes in the margins when the window is wide enough.
- `,c` turns the **prose checks** on and off: grammar, adverbs, passive voice, filler, cliches, sentence lengths and the rest, as underlines and colours. Rest the cursor on one to see what it means at the bottom of the screen (or in the right margin).
- `:Quire` opens a **menu** of everything else, with keys where they have one.

Everything in the menu:

- **Goals and streaks**: net words per day, a daily target and a streak, in your statusline.
- **Read aloud**: the paragraph, section or selection, sentence by sentence with the current sentence highlighted. Uses local Kokoro neural speech through mlx-audio on Apple Silicon, and falls back to macOS `say`.
- **Dictionary and synonyms**: `K` shows the macOS dictionary entry; synonyms come from Datamuse and replace the word under the cursor, keeping its case.
- **AI margin notes**: an editor model reads a paragraph, section or buffer and returns comments as diagnostics. It never rewrites your text. The default command is `pi -p`; any command that prints JSON works.
- **Snapshots and word diff**: named and automatic drafts stored outside your repository, and a word-level diff of the buffer against any snapshot, shown inline.
- **Sentence formatting**: soft wrap by default, undo breaks at punctuation, and optionally `gq` that puts one sentence per line (readable diffs).

## Requirements

- Neovim 0.12 or newer, and `curl`.
- [`harper-ls`](https://writewithharper.com) for grammar (`brew install harper`). Without it, the checks use Vim's spell checker.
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

`,c` shows the checks you have chosen. `:Quire check` ("Choose which checks to show" in the menu) opens a panel listing all of them with counts; `<CR>`, `<Space>` or `x` toggles one. Choices persist in `stdpath("data")/quire/checks.json`. `:Quire issues` lists every issue in a location list and `:Quire explain` (`,?`) says what is wrong under the cursor.

| Check | Marks | Default |
|---|---|---|
| `rhythm` | each sentence coloured by length: 1-4, 5-9, 10-17, 18-25, 26+ words | on |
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
| `page [on\|off]` | The writing page |
| `checks [on\|off]` | The prose checks |
| `check [name [on\|off]]` | The panel for choosing checks, or switch one |
| `issues`, `explain` | Every issue as a location list; what is wrong here |
| `goal [n]` | Show the status, or set the daily goal |
| `stats` | Today, streak, last week and document totals |
| `read [scope\|stop]` | Read aloud |
| `define [word]`, `synonyms [word]` | Dictionary and synonyms (default: word under cursor) |
| `notes [scope\|clear\|dismiss]` | AI margin notes |
| `snapshot [name]`, `snapshots` | Take a snapshot; pick one to diff against |
| `diff [name\|off]` | Toggle the word diff (default: latest named snapshot) |
| `sentences [scope]`, `unwrap [scope]` | One sentence per line, or join back |

## Keys

Buffer-local in prose buffers: `<Leader>z` (page), `<LocalLeader>c` (checks) and `K` (define). Change or drop them with `keys = { page = ..., checks = ..., define = ... }`, or `keys = false` for none.

## Statusline

`require("quire").statusline()` returns `312/500 words · 4d streak` (with ` · checks` while the checks are on) (empty outside prose buffers). With lualine:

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
    enabled = { filter = true },          -- defaults; the panel's saved choices win
    rhythm = { 4, 9, 17, 25 },            -- sentence length bucket bounds
    overused = { min_count = 3, min_length = 4 },
  },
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

The page is always centred, like Goyo: an 80-column text column (narrower in small windows), 85% of the screen height, no sign column. Margins use whatever room is left beside it: the left one needs a few columns, the right one 20. Without them, paragraph counts show at the end of each paragraph while the checks are on.

Stats are in `stdpath("data")/quire/stats.json` and snapshots in `stdpath("data")/quire/snapshots`.

## Highlight groups

`QuireDim`, `QuireMargin`, `QuireBackdrop`, `QuireLen1` to `QuireLen5` (sentence length), one group per check (`QuireAdverb`, `QuirePassive`, `QuireHedge`, `QuireFiller`, `QuireComplex`, `QuireWordy`, `QuireCliche`, `QuireRedundant`, `QuireExpletive`, `QuireOpener`, `QuireRepeat`, `QuireSticky`, `QuireMonotone`, `QuireTypo`, `QuireFilter`), the margin groups (`QuireCount*`, `QuireSection`, `QuireFootnote*`, `QuireNote*`, `QuireExplain*`), `QuireDiffAdd`, `QuireDiffDelete` and `QuireSpeaking`. All are defined with `default = true`, so your colorscheme can override them.

## Development

`make test` runs the headless suite. `nvim -u dev/init.lua file.md` loads the checkout.

MIT licensed.
