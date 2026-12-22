{ config, pkgs, lib, ... }:

let
  # A link into the checkout, not into the Nix store: a live edit lands in the repo.
  # The repo must be cloned at ~/Projects/dotfiles.
  link = path: config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Projects/dotfiles/home/${path}";
  # Pin the checker at switch time. Never execute code from a revision being pushed.
  checker = pkgs.runCommand "dotfiles-guidance" {} ''
    mkdir -p "$out"
    cp ${../scripts/check_guidance.py} "$out/check_guidance.py"
    cp ${../scripts/check_skills.py} "$out/check_skills.py"
    cp ${../scripts/check_readmes.py} "$out/check_readmes.py"
    cp ${../scripts/check_typed_skills.py} "$out/check_typed_skills.py"
  '';
  check = pkgs.writeShellScript "dotfiles-guidance" ''
    exec ${pkgs.python3}/bin/python3 -IB ${checker}/check_guidance.py "$@"
  '';
  stop = ''"$HOME/.local/libexec/dotfiles-guidance" --stop'';
  dossier = pkgs.buildGoModule {
    pname = "dossier";
    version = "0.2.0";
    src = ../dossier;
    vendorHash = null;
  };
  categories = builtins.attrNames (builtins.readDir ../plugins);
  skills = lib.concatMap (category:
    let dir = ../plugins + "/${category}/skills";
    in map (name: { inherit category name; })
      (lib.filter (name: builtins.pathExists (dir + "/${name}/SKILL.md"))
        (builtins.attrNames (builtins.readDir dir)))) categories;
  skillLinks = base: builtins.listToAttrs (map (skill: {
    name = "${base}/${skill.name}";
    value.source = config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/Projects/dotfiles/plugins/${skill.category}/skills/${skill.name}";
  }) skills);
in
{
  home.username = "cj";
  home.homeDirectory = if pkgs.stdenv.isDarwin then "/Users/cj" else "/home/cj";
  home.stateVersion = "26.05";

  programs.home-manager.enable = true;

  # The Claude Code hooks need jq.
  home.packages = [
    pkgs.jq
    dossier
    (if pkgs.stdenv.isDarwin then pkgs.ghostty-bin else pkgs.ghostty)
    pkgs.starship
    pkgs.git
    pkgs.gh
    pkgs.mise
    pkgs.colima
    pkgs.docker-client
    pkgs.neovim
    pkgs.muon # Meson language server for Neovim
    pkgs.tmux
    pkgs.lazygit
  ];

  # Writes ~/.config/nix/nix.conf, so later runs need no --extra-experimental-features.
  nix.package = pkgs.nix;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  home.file = skillLinks ".agents/skills" // skillLinks ".gemini/config/skills" // {
    ".claude.personal".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.claude";
    ".local/libexec/dossier".source = "${dossier}/bin/dossier";
    ".gemini/GEMINI.md".text = builtins.readFile ./agents.md;
    ".local/libexec/dotfiles-guidance".source = check;
    "Projects/dotfiles/.git/hooks/pre-push".source = pkgs.writeShellScript "dotfiles-pre-push" ''
      exec ${check} --pre-push
    '';
    ".zshrc".source = link "zshrc";

    ".claude/CLAUDE.md".text = builtins.readFile ./agents.md;
    # claude_work (CLAUDE_CONFIG_DIR=~/.claude.work) gets the same rules; hooks and status line
    # stay in ~/.claude and claude/settings.work.json points at them.
    ".claude.work/CLAUDE.md".text = builtins.readFile ./agents.md;
    ".codex/AGENTS.md".text = builtins.readFile ./agents.md;

    ".claude/statusline-command.sh".source = link "claude/statusline-command.sh";
    ".claude/output-styles".source = link "claude/output-styles";
    # One link per hook: the live hooks folder also holds machine-only hooks.
    ".claude/hooks/deny-1m-subagent.sh".source = link "claude/hooks/deny-1m-subagent.sh";
    ".claude/hooks/deny-max-effort.sh".source = link "claude/hooks/deny-max-effort.sh";
    ".claude/hooks/deny-linear-engineering-text.sh".source = link "claude/hooks/deny-linear-engineering-text.sh";
    ".claude/hooks/deny-migrations.sh".source = link "claude/hooks/deny-migrations.sh";
    ".claude/hooks/deny-go-ahead-questions.sh".source = link "claude/hooks/deny-go-ahead-questions.sh";
    ".claude/hooks/thread-needs-model-and-effort.sh".source = link "claude/hooks/thread-needs-model-and-effort.sh";
    ".claude/hooks/settings-drift.sh".source = link "claude/hooks/settings-drift.sh";
    # check-facts.sh runs its helper from the folder it is in, so both are linked.
    ".claude/hooks/check-facts.sh".source = link "claude/hooks/check-facts.sh";
    ".claude/hooks/check-facts-seen.py".source = link "claude/hooks/check-facts-seen.py";

    # nvim writes nvim-pack-lock.json into its config folder; it stays on the machine.
    ".config/nvim/init.lua".source = link "config/nvim/init.lua";
    ".config/nvim/lua".source = link "config/nvim/lua";
    ".config/tmux".source = link "config/tmux";

    ".config/ghostty/config".source = link "config/ghostty/config";
    ".config/starship.toml".source = link "config/starship.toml";
    # Zed itself is installed outside Nix. Zed writes settings.json from its UI. It writes to the link target, so the link stays.
    ".config/zed/settings.json".source = link "config/zed/settings.json";
    ".config/zed/keymap.json".source = link "config/zed/keymap.json";
    # [user] and machine paths go in ~/.config/git/local, which is not in the repo.
    ".gitconfig".source = link "config/git/gitconfig";
    ".config/git/ignore".source = link "config/git/ignore";
    # hosts.yml holds the gh token and stays on the machine.
    ".config/gh/config.yml".source = link "config/gh/config.yml";
    ".config/mise/config.toml".source = link "config/mise/config.toml";
  };

  # Codex writes private project paths to this file. Seed a local copy only once.
  home.activation.codexDefaults = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    target="$HOME/.codex/config.toml"
    if [ ! -e "$target" ] && [ ! -L "$target" ]; then
      run install -m 600 ${./codex/config.toml} "$target"
    fi
  '';

  # Append our own command once. Keep positions of existing Codex hooks (trust is indexed).
  home.activation.agentHooks = lib.hm.dag.entryAfter [ "claudeSettings" "linkGeneration" ] ''
    register_agent_hooks() {
      live="$1"
      src=/dev/null
      [ -f "$live" ] && src="$live"
      tmp="$(mktemp)"
      ${pkgs.jq}/bin/jq -n --arg cmd ${lib.escapeShellArg stop} --arg kind "$2" --arg memory '"$HOME/.local/libexec/dossier" hook '"$2"  '
        (first(inputs) // {}) |
        if $kind == "agy" then
          .["dotfiles-dossier"].SessionStart = [{type:"command",command:$memory}] |
          .["dotfiles-guidance"].Stop = [{type:"command",command:$cmd}]
        else
          (if any(.hooks.SessionStart[]?.hooks[]?; .command == $memory) then .
           else .hooks.SessionStart += [{hooks:[{type:"command",command:$memory,timeout:5}]}] end) |
          if any(.hooks.Stop[]?.hooks[]?; .command == $cmd) then .
          else .hooks.Stop += [{hooks:[{type:"command",command:$cmd,timeout:5}]}] end
        end
      ' "$src" > "$tmp"
      if ! cmp -s "$tmp" "$live"; then
        run mkdir -p "$(dirname "$live")"
        run install -m 600 "$tmp" "$live.hm-tmp"
        run mv "$live.hm-tmp" "$live"
      fi
      rm -f "$tmp"
    }
    register_agent_hooks "$HOME/.claude/settings.json" claude
    register_agent_hooks "$HOME/.claude.work/settings.json" claude
    register_agent_hooks "$HOME/.codex/hooks.json" codex
    register_agent_hooks "$HOME/.gemini/config/hooks.json" agy
  '';

  # Claude Code rewrites each profile's settings.json itself, so it is not a link. Only the keys
  # of the source file are synced: claude/settings.shared.json into ~/.claude (claude_personal),
  # claude/settings.work.json into ~/.claude.work (claude_work). They replace the live values.
  # Under "permissions" only the listed sub-keys replace, so the live allow and deny lists stay.
  # Every other live key keeps its value and its place. A new key goes at the end.
  # Argument 3 is retired keys, deleted only while the live value matches, so a value set on the
  # machine later stays.
  home.activation.claudeSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    sync_settings() {
      shared="$1" dir="$2" retired="$3"
      live="$dir/settings.json"
      src=/dev/null
      [ -f "$live" ] && src="$live"
      tmp="$(mktemp)"
      ${pkgs.jq}/bin/jq -n --slurpfile shared "$shared" --argjson retired "$retired" '
        $shared[0] as $s
        | (first(inputs) // {})
        | with_entries(select(.key as $k | .value as $v
            | ($retired | has($k)) and $retired[$k] == $v | not))
        | reduce ($s | keys[]) as $k (.;
            .[$k] = if $k == "permissions" then (.permissions // {}) * $s.permissions else $s[$k] end)
      ' "$src" > "$tmp"
      if ! cmp -s "$tmp" "$live"; then
        run mkdir -p "$dir"
        run install -m 600 "$tmp" "$live.hm-tmp"
        run mv "$live.hm-tmp" "$live"
      fi
      rm -f "$tmp"
    }
    sync_settings ${./claude/settings.shared.json} "$HOME/.claude" \
      '{"autoMemoryEnabled":true,"effortLevel":"medium","fallbackModel":["opus","sonnet"]}'
    sync_settings ${./claude/settings.work.json} "$HOME/.claude.work" '{}'
  '';
}
