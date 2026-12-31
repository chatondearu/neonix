# neo-nix: thin host overlay on ai-dev-kit (ADR-005). Skills come from the
# flake input via nix/maid.nix (not nixosModules.default: that re-imports
# nix-maid). cdamux.projectsRoot is single-valued upstream; append extra
# [[projects.roots]] here.
# Login restore of dormant agents is host-only: PRD-195 lists auto-restore as a non-goal.
{
  inputs,
  pkgs,
  lib,
  config,
  ...
}: {
  imports = [
    inputs.ai-dev-kit.nixosModules.cdaAitools
    inputs.ai-dev-kit.nixosModules.browserQA
  ];

  # nix-ld libraries for Playwright's downloaded browsers (kit #560).
  aiDevKit.browserQA.enable = true;

  cda.aitools = {
    enable = true;
    user = "chaton";
    repoPath = "${inputs.ai-dev-kit}";
    configRoot = "/home/chaton/.config/cda-aitools";
    installMethod = "nix";
    enablePackages = true;
    deploy.enable = true;
    cdamux = {
      projectsRoot = "/hdd/dev";
      # Explicit state root so panes inherit it (#391). Same path as the XDG fallback.
      home = "/home/chaton/.local/state/cdamux";
      # Alt-N → dedicated cdamux-nav (ADR-014 / kit #349); needs deploy.enable
      navBind.enable = true;
      hooks.enable = true;
    };
    kissHooks.enable = true;
    # mise trusted_config_paths + direnv whitelist for projectsRoot (/hdd/dev),
    # extraRoots and the cdamux worktrees dir (kit #569).
    trust.enable = true;
    tmux = {
      clipboard = "wayland";
      # persist.enable toggles resurrect+continuum together; continuum restore
      # revives status=done panes (cdamux/docs/restore.md, kit #479 / PR #480).
      persist.enable = false;
    };
    mosh.enable = true;
    cdamuxd.enable = true;
    graphify = {
      enable = true;
      installMethod = "nix";
    };
    # Official Coolify CLI on PATH (kit #344). URL + token live in
    # age.secrets.coolify-token (never in the Nix store).
    coolify.enable = true;
    # rtk binary on PATH (kit option cda.aitools.rtk).
    rtk.enable = true;
    moshiHook = {
      enable = false;
    };
    systemdUser.conditionUser = "!dms-greeter";
  };

  users.users.chaton.maid = lib.mkMerge [
    (import "${inputs.ai-dev-kit}/nix/maid.nix" {
      repoPath = "${inputs.ai-dev-kit}";
      skillDirs = [
        ".cursor/skills"
        ".claude/skills"
        ".config/opencode/skills"
        ".gemini/config/skills"
      ];
    })
    {
      file.xdg_config."cdamux/config.toml".source = lib.mkForce (
        pkgs.writeText "cdamux-config.toml" (
          builtins.replaceStrings ["@PROJECTS_ROOT@"] ["/hdd/dev"] (
            builtins.readFile "${inputs.ai-dev-kit}/aitools/templates/cdamux/config.toml"
          )
          + ''

            [[projects.roots]]
            path = "/home/chaton/etc/nixos"
            label = "nixos"

            # Fil 2026-12-06, global orch cap.
            [orchestrator]
            max_workers = 12

            # Both worker keys need a kit rev newer than 779237d.
            [worker.projects."/home/chaton/etc/nixos"]
            default_nix_cache = true

            # Command prefixes Claude workers may run in this project (ADR-019).
            [worker.projects."/hdd/dev/chatondearu/fluffmind"]
            dev_shell = true
            allow = [
              "pnpm install",
              "pnpm lint",
              "pnpm typecheck",
              "pnpm test",
              "pnpm build",
              "pnpm --filter ./apps/web run typecheck",
              "pnpm run test:parity",
            ]

            [worker.projects."/hdd/dev/neomatix/neomatixlimited-app"]
            allow = ["pnpm install", "pnpm run build", "pnpm run generate"]

            [worker.projects."/hdd/dev/chatondearu/nomorecallcenter"]
            allow = [
              "pnpm install",
              "pnpm build",
              "pnpm run test",
              "pnpm run typecheck",
              "pnpm db:generate",
              "pnpm smoke",
              "pnpm --filter @nmcc/shared run test",
              "pnpm --filter @nmcc/app run typecheck",
              "pnpm stats:acceptance",
              "pnpm auth:acceptance",
              "pnpm lists:acceptance",
              "pnpm rules:acceptance",
              "pnpm admin:acceptance",
              "pnpm ui:parity",
              "pnpm ui:parity:tokens",
              "pnpm ui:parity:components",
              "pnpm ui:parity:captures",
              "pnpm exec playwright",
            ]

            [worker.projects."/hdd/dev/barajeuxonline/bajometer"]
            allow = ["pnpm install", "pnpm lint", "pnpm test", "pnpm dev"]

            [worker.projects."/hdd/dev/chatondearu/ai-dev-kit"]
            github_read = true
          ''
        )
      );
    }
  ];

  # After login: last global orch + resumable workers (ADR-009; never --all).
  systemd.user.services.cdamux-restore-dormant = {
    description = "Restore last global orch and resumable workers (ADR-009)";
    after = ["default.target"];
    wantedBy = ["default.target"];
    unitConfig.ConditionUser = "!dms-greeter";
    serviceConfig = {
      Type = "oneshot";
      # System binary — avoid ~/.nix-profile shadowing an old cdamux.
      ExecStart = "/run/current-system/sw/bin/cdamux restore --last-orch";
      Environment = [
        "PATH=/run/current-system/sw/bin:%h/.local/bin"
        "CDAMUX_HOME=/home/chaton/.local/state/cdamux"
      ];
    };
  };

  systemd.user.services.coolify-env-sync = {
    description = "Bootstrap Coolify CLI context from agenix secret";
    after = ["default.target"];
    wantedBy = ["default.target"];
    unitConfig.ConditionUser = "!dms-greeter";
    unitConfig.ConditionPathExists = config.age.secrets.coolify-token.path;
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "/run/current-system/sw/bin/coolify-env-sync";
      Environment = ["PATH=/run/current-system/sw/bin"];
      EnvironmentFile = ["-${config.age.secrets.coolify-token.path}"];
    };
  };
}
