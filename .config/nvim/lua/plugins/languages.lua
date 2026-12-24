-- Small adjustments to the LazyVim language extras enabled in lazyvim.json.
return {
  -- Outside a git repo (most of ~/.config) taplo has no root and flags every file as "excluded".
  -- Fall back to the file's own directory.
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        taplo = {
          root_dir = function(bufnr, on_dir)
            local root = vim.fs.root(bufnr, { ".taplo.toml", "taplo.toml", ".git" })
            on_dir(root or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
          end,
        },
      },
    },
  },

  -- Skip the line-length rule, which flags nearly every prose paragraph.
  {
    "mfussenegger/nvim-lint",
    opts = {
      linters = {
        ["markdownlint-cli2"] = {
          args = { "--config", vim.fn.stdpath("config") .. "/nvim.markdownlint.yaml", "-" },
        },
      },
    },
  },
}
