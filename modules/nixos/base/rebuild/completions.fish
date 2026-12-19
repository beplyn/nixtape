# rebuild [--host HOST] [--local] [--update] [THEME]: no files, themes as the argument, hosts after --host
complete -c rebuild -f
complete -c rebuild -s H -l host -x -a '@hosts@' -d "build another host's system (no switch)"
complete -c rebuild -s l -l local -d 'leave the shared theme alone'
complete -c rebuild -s u -l update -d 'bump flake inputs and neovim plugins'
complete -c rebuild -a '@themes@' -d 'theme'
