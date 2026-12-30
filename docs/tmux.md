# tmux

A session holds windows (tabs), and a window holds panes (splits). Programs keep running when you
detach. `C-a x` means: press `Ctrl+a`, let go, then press `x`.

| In the shell              | Does                                       |
|---------------------------|--------------------------------------------|
| `tmux new -A -s main`     | open the session `main`, or make it        |
| `tmux ls`                 | list sessions                              |
| `tmux attach`             | back to the last session                   |
| `tmux kill-session -t main` | end a session and everything in it       |

| Sessions  | Does                                  |
|-----------|---------------------------------------|
| `C-a d`   | detach (leave it running)             |
| `C-a s`   | pick a session from a list            |
| `C-a $`   | rename the session                    |

| Windows           | Does                          |
|-------------------|-------------------------------|
| `C-a c`           | new window                    |
| `C-a 1`…`9`       | go to that window             |
| `C-a n` / `C-a p` | next / previous               |
| `C-a l`           | the one you were just in      |
| `C-a ,`           | rename                        |
| `C-a &`           | close (asks first)            |

| Panes              | Does                                   |
|--------------------|----------------------------------------|
| `C-a %` / `C-a "`  | split side by side / top and bottom    |
| `C-a` arrow        | move to the pane that way (or click it) |
| `C-a Ctrl+`arrow   | resize (or drag the border)            |
| `C-a z`            | fullscreen the pane, and back          |
| `C-a x`            | close (asks first); `exit` works too   |

| Scroll and copy   | Does                                     |
|-------------------|------------------------------------------|
| mouse wheel, `C-a [` | scroll back; `q` leaves               |
| `/`, then `n` / `N` | search down, next / previous match     |
| `Space`, move, `Enter` | select and copy (or drag the mouse) |
| `C-a ]`           | paste                                    |

| Other         | Does                                                       |
|---------------|------------------------------------------------------------|
| `C-a ?`       | every key                                                  |
| `C-a C-a`     | a real `Ctrl+a` (start of line in the shell)               |

Config: `dotfiles/tmux/.config/tmux/tmux.conf.tmpl`, then run `theme` to apply it.
