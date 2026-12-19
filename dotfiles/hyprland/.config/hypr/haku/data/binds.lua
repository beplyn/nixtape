return {
  {
    ["arg"] = "wezterm",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + Return",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call panels toggle launcher",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + space",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call panels toggle clipboard",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + v",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call panels toggle dashboard",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + d",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call launcher open '>'",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + SHIFT + p"
  },
  {
    ["arg"] = "qs -c haku ipc call hints bar",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + ALT + f"
  },
  {
    ["arg"] = "qs -c haku ipc call notifications toggle",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + n",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call notifications toggleDnd",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + SHIFT + n",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call recorder toggle",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + SHIFT + r",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call replay save",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + ALT + r",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "qs -c haku ipc call panels toggle wallpapers",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + w",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "screenshot area",
    ["dsp"] = "exec_cmd",
    ["key"] = "Print",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "screenshot area",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + SHIFT + s",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "screenshot output",
    ["dsp"] = "exec_cmd",
    ["key"] = "SHIFT + Print",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call window close 2>/dev/null || hyprctl eval 'hl.dispatch(hl.dsp.window.close())'",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + q",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "[ \"$(hyprland-dialog --title 'Quit Hyprland' --text 'Quit Hyprland?' --buttons 'Quit;Cancel')\" = Quit ] && hyprshutdown -t 'Quitting Hyprland…'",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + SHIFT + e",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "loginctl lock-session",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + ALT + l",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call panels toggle power",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + x",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call panels toggle hotkeys",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + slash",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call panels toggle overview",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + Tab",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = {
      ["mode"] = "maximized"
    },
    ["dsp"] = "window.fullscreen",
    ["key"] = "SUPER + f",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["mode"] = "fullscreen"
    },
    ["dsp"] = "window.fullscreen",
    ["key"] = "SUPER + SHIFT + f",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["action"] = "toggle"
    },
    ["dsp"] = "window.float",
    ["key"] = "SUPER + ALT + x",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = nil,
    ["dsp"] = "haku.cycle_width",
    ["key"] = "SUPER + r",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["msg"] = "colresize -0.1",
      ["tiling"] = {
        ["arg"] = {
          ["relative"] = true,
          ["x"] = -100,
          ["y"] = 0
        },
        ["dsp"] = "window.resize"
      }
    },
    ["dsp"] = "haku.scrolling",
    ["key"] = "SUPER + minus",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["msg"] = "colresize +0.1",
      ["tiling"] = {
        ["arg"] = {
          ["relative"] = true,
          ["x"] = 100,
          ["y"] = 0
        },
        ["dsp"] = "window.resize"
      }
    },
    ["dsp"] = "haku.scrolling",
    ["key"] = "SUPER + equal",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["relative"] = true,
      ["x"] = 0,
      ["y"] = -100
    },
    ["dsp"] = "window.resize",
    ["key"] = "SUPER + SHIFT + minus",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["relative"] = true,
      ["x"] = 0,
      ["y"] = 100
    },
    ["dsp"] = "window.resize",
    ["key"] = "SUPER + SHIFT + equal",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["msg"] = "colresize -0.1",
      ["tiling"] = {
        ["arg"] = {
          ["relative"] = true,
          ["x"] = -100,
          ["y"] = 0
        },
        ["dsp"] = "window.resize"
      }
    },
    ["dsp"] = "haku.scrolling",
    ["key"] = "SUPER + KP_Subtract",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["msg"] = "colresize +0.1",
      ["tiling"] = {
        ["arg"] = {
          ["relative"] = true,
          ["x"] = 100,
          ["y"] = 0
        },
        ["dsp"] = "window.resize"
      }
    },
    ["dsp"] = "haku.scrolling",
    ["key"] = "SUPER + KP_Add",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["msg"] = "consume_or_expel prev",
      ["tiling"] = {
        ["arg"] = {
          ["prev"] = true
        },
        ["dsp"] = "window.swap"
      }
    },
    ["dsp"] = "haku.scrolling",
    ["key"] = "SUPER + bracketleft",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["msg"] = "consume_or_expel next",
      ["tiling"] = {
        ["arg"] = {
          ["next"] = true
        },
        ["dsp"] = "window.swap"
      }
    },
    ["dsp"] = "haku.scrolling",
    ["key"] = "SUPER + bracketright",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["direction"] = "left"
    },
    ["dsp"] = "focus",
    ["key"] = "SUPER + h",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["direction"] = "right"
    },
    ["dsp"] = "focus",
    ["key"] = "SUPER + l",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "up",
    ["dsp"] = "haku.focus_or_workspace",
    ["key"] = "SUPER + k",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "down",
    ["dsp"] = "haku.focus_or_workspace",
    ["key"] = "SUPER + j",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = "+1"
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + u",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = "-1"
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + i",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "left",
    ["dsp"] = "haku.move_column",
    ["key"] = "SUPER + SHIFT + h",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "right",
    ["dsp"] = "haku.move_column",
    ["key"] = "SUPER + SHIFT + l",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["direction"] = "up"
    },
    ["dsp"] = "window.move",
    ["key"] = "SUPER + SHIFT + k",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["direction"] = "down"
    },
    ["dsp"] = "window.move",
    ["key"] = "SUPER + SHIFT + j",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["monitor"] = "+1"
    },
    ["dsp"] = "workspace.move",
    ["key"] = "SUPER + ALT + u",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["monitor"] = "-1"
    },
    ["dsp"] = "workspace.move",
    ["key"] = "SUPER + ALT + i",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = 1,
    ["dsp"] = "haku.move_window_to_workspace",
    ["key"] = "SUPER + SHIFT + u",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = -1,
    ["dsp"] = "haku.move_window_to_workspace",
    ["key"] = "SUPER + SHIFT + i",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["monitor"] = "l"
    },
    ["dsp"] = "focus",
    ["key"] = "SUPER + CTRL + h",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["monitor"] = "r"
    },
    ["dsp"] = "focus",
    ["key"] = "SUPER + CTRL + l",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "l",
    ["dsp"] = "haku.move_window_to_monitor",
    ["key"] = "SUPER + CTRL + SHIFT + h",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "r",
    ["dsp"] = "haku.move_window_to_monitor",
    ["key"] = "SUPER + CTRL + SHIFT + l",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["offset"] = 1
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + CTRL + u",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["offset"] = -1
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + CTRL + i",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 1
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + 1",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 1
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + SHIFT + 1",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 2
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + 2",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 2
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + SHIFT + 2",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 3
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + 3",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 3
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + SHIFT + 3",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 4
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + 4",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 4
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + SHIFT + 4",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 5
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + 5",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 5
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + SHIFT + 5",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 6
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + 6",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 6
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + SHIFT + 6",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 7
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + 7",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 7
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + SHIFT + 7",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 8
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + 8",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 8
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + SHIFT + 8",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 9
    },
    ["dsp"] = "split.focus",
    ["key"] = "SUPER + 9",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = {
      ["workspace"] = 9
    },
    ["dsp"] = "haku.move_column_to_workspace",
    ["key"] = "SUPER + SHIFT + 9",
    ["opts"] = {
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+",
    ["dsp"] = "exec_cmd",
    ["key"] = "XF86AudioRaiseVolume",
    ["opts"] = {
      ["locked"] = true,
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-",
    ["dsp"] = "exec_cmd",
    ["key"] = "XF86AudioLowerVolume",
    ["opts"] = {
      ["locked"] = true,
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",
    ["dsp"] = "exec_cmd",
    ["key"] = "XF86AudioMute",
    ["opts"] = {
      ["locked"] = true,
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "mic-mute",
    ["dsp"] = "exec_cmd",
    ["key"] = "XF86AudioMicMute",
    ["opts"] = {
      ["locked"] = true
    }
  },
  {
    ["arg"] = "mic-mute",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + m",
    ["opts"] = {
      ["locked"] = true
    }
  },
  {
    ["arg"] = "brightnessctl set 5%+",
    ["dsp"] = "exec_cmd",
    ["key"] = "XF86MonBrightnessUp",
    ["opts"] = {
      ["locked"] = true,
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "brightnessctl set 5%-",
    ["dsp"] = "exec_cmd",
    ["key"] = "XF86MonBrightnessDown",
    ["opts"] = {
      ["locked"] = true,
      ["repeating"] = true
    }
  },
  {
    ["arg"] = "qs -c haku ipc call layouts next 2>/dev/null || hyprctl eval 'local w = hl.get_active_workspace(); hl.workspace_rule({ workspace = tostring(w.id), layout = w.tiled_layout == \"scrolling\" and \"dwindle\" or \"scrolling\" })'",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + t",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = {
      ["next"] = false
    },
    ["dsp"] = "window.cycle_next",
    ["key"] = "SUPER + SHIFT + Tab",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "scratch",
    ["dsp"] = "workspace.toggle_special",
    ["key"] = "SUPER + grave",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = {
      ["follow"] = false,
      ["workspace"] = "special:scratch"
    },
    ["dsp"] = "window.move",
    ["key"] = "SUPER + SHIFT + grave",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = nil,
    ["dsp"] = "window.center",
    ["key"] = "SUPER + o",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = nil,
    ["dsp"] = "window.pin",
    ["key"] = "SUPER + p",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = nil,
    ["dsp"] = "group.toggle",
    ["key"] = "SUPER + g",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = {
      ["action"] = "toggle"
    },
    ["dsp"] = "group.lock",
    ["key"] = "SUPER + SHIFT + g",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = nil,
    ["dsp"] = "group.prev",
    ["key"] = "SUPER + comma",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = nil,
    ["dsp"] = "group.next",
    ["key"] = "SUPER + SHIFT + comma",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "qs -c haku ipc call tools charms",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + period",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "qs -c haku ipc call tools colour",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + y",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "qs -c haku ipc call tools ocr",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + SHIFT + t",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "qs -c haku ipc call tools emoji",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + e",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "qs -c haku ipc call panels toggle ai",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + a",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "qs -c haku ipc call panels dashboard 2",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + SHIFT + d",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "hyprsysteminfo",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + SHIFT + y",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "hyprpwcenter",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + ALT + a",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = 4000,
    ["dsp"] = "haku.night_light",
    ["key"] = "SUPER + ALT + n",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "pypr toggle term",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + ALT + Return",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "pypr zoom",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + ALT + z",
    ["opts"] = {
      ["repeating"] = false
    }
  },
  {
    ["arg"] = "hyprshade toggle palette",
    ["dsp"] = "exec_cmd",
    ["key"] = "SUPER + ALT + s",
    ["opts"] = {
      ["repeating"] = false
    }
  }
}
