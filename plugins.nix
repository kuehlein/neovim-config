{ pkgs }:
let
  inherit (pkgs) vimPlugins vimUtils;

  # Custom build until `harpoon-2` is available in nixpkgs
  # See docs/TECH_DEBT.md for details and update instructions
  harpoon-2 = vimUtils.buildVimPlugin {
    doCheck = false;
    pname = "harpoon2";
    src = pkgs.fetchFromGitHub {
      hash = "sha256-qQSPVMdldksNZDPZvnTiXxty+GSUqMGz8nYEFDRezrQ=";
      owner = "ThePrimeagen";
      repo = "harpoon";
      rev = "87b1a3506211538f460786c23f98ec63ad9af4e5";
    };
    version = "unstable";
  };

  # Have Nix manage installing language parsers instead of Treesitter
  treesitter = (
    vimPlugins.nvim-treesitter.withPlugins (p: [
      p.bash
      p.c
      p.comment
      p.css
      p.dart
      p.haskell
      p.html
      p.javascript
      p.json
      p.lua
      p.nix
      p.rust
      p.sql
      p.toml
      p.tsx
      p.typescript
      p.yaml
    ])
  );

  # Some plugins may require peer dependencies that are duplicates.
  # We filter the duplicates out here.
  plugins = pkgs.lib.unique (
    builtins.concatLists (
      builtins.attrValues {
        autoCompletion = with vimPlugins; [ mini-completion ];
        claude = with vimPlugins; [ claudecode-nvim ];
        dap = with vimPlugins; [
          nvim-dap
          nvim-dap-ui
          nvim-nio
        ];
        db = with vimPlugins; [
          vim-dadbod
          vim-dadbod-completion
          vim-dadbod-ui
        ];
        flutter = with vimPlugins; [
          flutter-tools-nvim
          plenary-nvim
        ];
        git = with vimPlugins; [
          mini-diff
          vim-fugitive
        ];
        fileTree = with vimPlugins; [ oil-nvim ];
        fuzzy_find = with vimPlugins; [ fzf-lua ];
        harpoon = with vimPlugins; [
          harpoon-2
          plenary-nvim
        ];
        hex_colors = with vimPlugins; [ nvim-colorizer-lua ];
        image = with vimPlugins; [ image-nvim ];
        lsp = with vimPlugins; [ lazydev-nvim nvim-lspconfig ];
        obsidian = with vimPlugins; [ obsidian-nvim ];
        pairs = with vimPlugins; [ mini-pairs ];
        persistence = with vimPlugins; [ persistence-nvim ];
        preview = with vimPlugins; [ render-markdown-nvim ];
        snippets = with vimPlugins; [ mini-snippets ];
        textObjects = with vimPlugins; [ mini-ai ];
        theme = with vimPlugins; [
          gruvbox-nvim
          lualine-nvim
        ];
        treesitter = [ treesitter ];
        undo = with vimPlugins; [ undotree ];
      }
    )
  );
in
{
  inherit plugins;
}
