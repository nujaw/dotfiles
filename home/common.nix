{ pkgs, config, lib, ... }:
let
  dotfilesDir = "${config.home.homeDirectory}/dotfiles";
  # Agent config is linked out-of-store (like ryoppippi) so edits in the
  # repo take effect immediately, without re-running home-manager.
  link = path: config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/${path}";
  skillNames = [
    "address-pr-review"
    "ask-other-agent"
    "auto-dev"
    "clean-storage"
    "commit"
    "create-pr"
    "edit-skills"
    "fix-ci"
    "japanese-summary"
    "merge-main"
    "missing-tools"
    "nix-github-rate-limit"
    "nushell"
    "orca-computer-use"
    "orchestration"
    "react-server-components"
    "report-upstream-bug"
    "review-loop"
    "t3-delegate"
    "tdd"
    "typescript"
    "useeffect"
    "vitest"
    "web-fetch"
    "worktree"
  ];
in
{
  # Let home-manager manage itself
  programs.home-manager.enable = true;

  home.packages = with pkgs; [
    # Search & file utilities
    ripgrep
    fd
    jq
    dust
    vivid # LS_COLORS theme generator
    fixjson # repair and format broken JSON
    gifski # high-quality GIF encoder
    tirith # terminal security gate (malicious skills/commands)
    tuicr # TUI code review
    nh # nix/home-manager helper
    git-wt # git worktree helper

    # VCS
    git-lfs
    ghq

    # Essentials
    tmux
    curl
    comma # `, <command>` runs a package without installing it
    trash-cli

    # Editor (config stays LazyVim, unmanaged here)
    neovim

    # Development languages & package managers
    nodejs_24
    bun
    pnpm
    uv
  ];

  # Stage 2: config files under home-manager.

  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "nujaw";
        email = "54585875+nujaw@users.noreply.github.com";
      };
      credential = {
        "https://github.com".helper = [ "" "!gh auth git-credential" ];
        "https://gist.github.com".helper = [ "" "!gh auth git-credential" ];
      };
    };
  };

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
  };

  programs.gh = {
    enable = true;
    extensions = [ pkgs.gh-poi ]; # delete merged local branches
  };

  programs.starship = {
    enable = true;
    settings = {
      add_newline = false;
      format = "$directory$git_branch$git_status$nix_shell$cmd_duration$character";
      directory = {
        truncation_length = 3;
        truncate_to_repo = true;
      };
      git_branch = {
        format = "[$branch]($style) ";
        style = "bold purple";
      };
      git_status = {
        format = "([$all_status$ahead_behind]($style) )";
        style = "bold red";
      };
      nix_shell = {
        format = "[nix:$name]($style) ";
        style = "bold blue";
      };
      cmd_duration = {
        min_time = 2000;
        format = "[took $duration]($style) ";
        style = "bold yellow";
      };
      character = {
        success_symbol = "[❯](bold green)";
        error_symbol = "[❯](bold red)";
      };
    };
  };

  # Modern CLI tools with zsh integration (fish-like experience on zsh).
  programs.fzf = {
    enable = true; # Ctrl+R history / Ctrl+T files / Alt+C cd
    defaultCommand = "fd --type f --hidden --exclude .git";
    fileWidgetCommand = "fd --type f --hidden --exclude .git";
    fileWidgetOptions = [ "--preview 'bat --color=always --style=numbers --line-range=:100 {}'" ];
    changeDirWidgetCommand = "fd --type d --hidden --exclude .git";
    changeDirWidgetOptions = [ "--preview 'eza --tree --level=2 --color=always {}'" ];
  };
  programs.zoxide.enable = true; # `z <partial>` directory jump
  programs.bat.enable = true;
  programs.eza.enable = true;

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # Adapted from ryoppippi/dotfiles (MIT). Custom commands needing
  programs.lazygit =
    let
      gitLogFormat = ''git log --pretty=format:"%Cgreen%h %Creset%cd %Cblue[%cn] %Creset%s%C(yellow)%d%C(reset)" --graph --date=relative --decorate'';
    in
    {
      enable = true;
      settings = {
        gui = {
          nerdFontsVersion = "3";
          skipRewordInEditorWarning = true;
        };
        git = {
          allBranchesLogCmds = [ "${gitLogFormat} --all" ];
          branchLogCmd = "${gitLogFormat} {{branchName}} --";
          overrideGpg = true;
          pagers = [
            {
              colorArg = "always";
              pager = "delta --color-only --paging=never";
            }
          ];
        };
        customCommands = [
          {
            key = "I";
            context = "localBranches";
            description = "gh poi";
            command = "gh poi";
          }
          {
            key = "d";
            context = "worktrees";
            description = "Move worktree to trash";
            loadingText = "Trashing worktree";
            output = "log";
            prompts = [
              {
                type = "confirm";
                title = "Trash worktree";
                body = ''
                  Move worktree to trash?

                  Path:   {{.SelectedWorktree.Path}}
                  Branch: {{.SelectedWorktree.Branch}}
                '';
              }
            ];
            command = ''
              {{- if .SelectedWorktree.IsMain -}}
              echo "Cannot trash the main worktree" >&2; exit 1
              {{- else if .SelectedWorktree.IsCurrent -}}
              echo "Cannot trash the current worktree" >&2; exit 1
              {{- else -}}
              trash-put {{.SelectedWorktree.Path | quote}} && git worktree prune
              {{- end -}}
            '';
          }
        ];
      };
    };

  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/.local/share/mise/shims"
  ];

  programs.zsh = {
    enable = true;
    autosuggestion.enable = true; # fish-like history suggestion
    syntaxHighlighting.enable = true; # fish-like command coloring
    historySubstringSearch.enable = true; # type prefix, then up/down
    history = {
      size = 100000;
      save = 100000;
      ignoreDups = true;
      ignoreSpace = true;
      share = true;
    };
    shellAliases = {
      ls = "eza";
      ll = "eza -l --git";
      la = "eza -la --git";
      lt = "eza --tree --level=2";
      cat = "bat --paging=never";
    };
    sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
      T3CODE_TELEMETRY_ENABLED = "false";
      T3CODE_OTEL_SDK_DISABLED = "true";
    };
    initContent = ''
      export PATH="$HOME/.local/bin:$PATH"
      eval "$(mise activate zsh)"
      zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
      zstyle ':completion:*' menu select
      export LS_COLORS="$(vivid generate molokai)"
      eval "$(tirith init --shell zsh)"
    '';
  };

  # Claude Code agent config. settings.json is linked too; Claude Code
  # rewrites it on model/theme changes, so the repo will show diffs.
  home.file = {
    ".claude/CLAUDE.md".source = link "claude/CLAUDE.md";
    ".claude/keybindings.json".source = link "claude/keybindings.json";
    ".claude/settings.json".source = link "claude/settings.json";
    ".config/claude/shared".source = link "agents/shared";
    ".config/nvim".source = link "nvim";
    # Sets up a repository for /auto-dev (pre-push check, AGENTS.md, verify.sh).
    ".local/bin/agent-init-repo".source = link "agents/bin/agent-init-repo";
    ".config/mise/config.toml".source = link "mise/config.toml";
  }
  // builtins.listToAttrs (
    map (name: {
      name = ".claude/skills/${name}";
      value.source = link "claude/skills/${name}";
    }) skillNames
  );

  # T3 Code settings: declared keys are merged into ~/.t3/userdata/settings.json
  # on each switch (ryoppippi's approach). T3 rewrites the file from its UI,
  # so it cannot be a symlink; undeclared keys are left alone.
  home.activation.mergeT3Settings = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    SETTINGS_FILE="$HOME/.t3/userdata/settings.json"
    if [ -f "$SETTINGS_FILE" ]; then
      TEMP_FILE="$(mktemp "$HOME/.t3/userdata/.settings.json.XXXXXX")"
      if ${pkgs.jq}/bin/jq '.idleCompaction = "beforeCacheExpires" | .removeAgentCreditsOnMerge = true' "$SETTINGS_FILE" > "$TEMP_FILE"; then
        mv "$TEMP_FILE" "$SETTINGS_FILE"
      else
        rm -f "$TEMP_FILE"
        echo "warning: T3 settings merge failed, left unchanged" >&2
      fi
    fi
  '';
}
