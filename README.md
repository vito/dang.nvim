# dang.nvim

Neovim plugin for the [Dang](https://github.com/vito/dang) language,
providing Tree-sitter highlighting and LSP support.

## Requirements

- Neovim >= 0.11 (Dang's parser uses Tree-sitter ABI 15)
- [nvim-treesitter](https://github.com/nvim-treesitter/nvim-treesitter)
- `dang` binary in your `$PATH` (for LSP)

## Installation

### lazy.nvim

```lua
{
  "https://github.com/vito/dang.nvim",
  dependencies = { "nvim-treesitter/nvim-treesitter" },
  config = function()
    require("dang").setup()
  end,
}
```

### Manual

Clone into your Neovim packages directory and call `require("dang").setup()`.

### Installing and refreshing the parser

Install the Tree-sitter parser, which is built from the `main` branch of
[vito/dang](https://github.com/vito/dang), with:

```vim
:TSInstall dang
```

After updating this plugin, reinstall the parser and restart Neovim:

```vim
:TSInstall! dang
```

The `!` is needed: the parser follows a branch rather than a pinned revision, so
`:TSUpdate` reports it as up to date however old it is.

The highlight query needs a parser that knows every syntax node it names. With
one that is too old, the whole query fails, so `.dang` files have no
highlighting at all rather than missing only the newer syntax. The current query
names Dang 2.6's `extend type`, so refresh any parser built before Dang's `main`
had it. To see the error, run:

```vim
:lua vim.treesitter.query.get("dang", "highlights")
```

## What it does

- Registers the `dang` filetype for `*.dang` files
- Installs the Tree-sitter grammar and queries (highlights, folds, indents, locals)
- Uses Dang's standard two-space indentation with spaces, not tabs
- Starts the Dang LSP (`dang --lsp`) automatically for `.dang` files

## Configuration

```lua
require("dang").setup({
  lsp = true, -- set to false to disable LSP
})
```

## Testing

Run the Neovim highlight and indent tests, which use the installed parser, with:

```bash
./scripts/test-highlights
./scripts/test-indent
```

Highlighting is also covered by Dang's parent-repo golden corpus, which runs
headless Neovim against this plugin:

```bash
cd ../.. && go test ./editors -run 'TestEditors/TestNeovimHighlights'
```

Tree-sitter's generic query tests (`tree-sitter query --test`) can validate
captures, but actual indentation and highlighting behavior are
Neovim-specific, so the end-to-end checks live here or in the parent repo.
