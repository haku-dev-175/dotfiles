# wt — git/jj worktrees under ~/.ai-workspace (see wt.sh).
{ pkgs, machineConfig, ... }:

{
  home.packages = [
    (pkgs.writeShellApplication {
      name = "wt";
      runtimeInputs = with pkgs; [ git jujutsu coreutils gawk gnused ];
      text = ''
        : "''${WT_JJ=${if machineConfig.wtJj then "1" else ""}}"
      '' + builtins.readFile ./wt.sh;
    })
  ];

  # A child process can't cd its shell, so the binary hands the target back.
  programs.fish.functions.wt = {
    description = "git/jj worktrees under ~/.ai-workspace";
    body = ''
      set -l f (mktemp)
      WT_CD_FILE=$f command wt $argv
      set -l s $status
      set -l d (cat $f)
      rm -f $f
      test -n "$d"; and cd $d
      return $s
    '';
  };

  xdg.configFile."fish/completions/wt.fish".text = ''
    complete -c wt -f
    # Worktree names, described by the folder they live in (repo for ~/.ai-workspace ones).
    function __wt_names
        command wt 2>/dev/null | string replace -r '.*/([^/]+)/([^/]+)$' '$2'\t'$1'
    end
    complete -c wt -n __fish_use_subcommand -a '(printf "%s\t%s\n" new create rm remove; __wt_names)'
    complete -c wt -n '__fish_seen_subcommand_from rm' -a '(__wt_names)'
    complete -c wt -n '__fish_seen_subcommand_from rm' -l force
  '';
}
