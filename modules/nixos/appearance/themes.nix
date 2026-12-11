# the palettes, one entry per theme and mode. every app takes its colors from
# here: the gtk flat theme, qt6ct, the bar and the menus (quickshell), kitty,
# zathura, hyprlock, yazi, the nvim desktop scheme and the hyprland borders.
# a theme is a block here and nothing else
#
# tokens and the job each one does. the ratios are WCAG, measured against the
# background the token is drawn on; every theme here keeps them
#   bg/bg1/bg2/bg3  window, views and inputs, buttons and popups, scrollbars
#   border          separators, and hyprland's inactive window border
#   fg              text, 4.5:1
#   fg2             secondary text, 4.5:1
#   dim             labels and hints, 4.5:1
#   gray            disabled, no minimum
#   sel             the accent: a selected row, a tag, a tile, a key, the
#                   focused window's border. 3:1 against bg
#   selFg           text and icons on sel only, 4.5:1 against sel. never a
#                   text on a dark or light surface: that is fg. gruvbox-dark
#                   keeps the cream the desktop had on the orange, below the
#                   ratio by choice: the look outranks it there
#   red/orange/yellow/yellow2/green/blue/purple/aqua  syntax and status
#   warn/danger     warning and error text on a panel (bg2), 4.5:1 there too
{
  # the hex of the dark flat theme, kept as it was. selFg is the cream the
  # shell had on the orange: the theme's look, about 3.4:1, kept by choice
  gruvbox-dark = {
    mode = "dark";
    nvim = "gruvbox";
    kitty = "gruvbox-dark";
    palette = {
      bg = "#171717";
      bg1 = "#1f1f1f";
      bg2 = "#262626";
      bg3 = "#3a3a3a";
      border = "#3c3836";
      fg = "#ebdbb2";
      fg2 = "#a89984";
      gray = "#665c54";
      dim = "#928374";
      sel = "#d65d0e";
      selFg = "#fbf1c7";
      red = "#cc241d";
      orange = "#fe8019";
      yellow = "#d79921";
      yellow2 = "#b57614";
      green = "#98971a";
      blue = "#458588";
      purple = "#d3869b";
      warn = "#d79921";
      danger = "#d86d58";
      aqua = "#689d6a";
    };
  };

  gruvbox-light = {
    mode = "light";
    nvim = "gruvbox";
    kitty = "gruvbox-light";
    palette = {
      bg = "#fbf1c7";
      bg1 = "#f2e5bc";
      bg2 = "#ebdbb2";
      bg3 = "#d5c4a1";
      border = "#d5c4a1";
      fg = "#3c3836";
      fg2 = "#6b5f56";
      gray = "#928374";
      dim = "#6b5f56";
      sel = "#d65d0e";
      selFg = "#171717";
      red = "#cc241d";
      orange = "#fe8019";
      yellow = "#d79921";
      yellow2 = "#b57614";
      green = "#98971a";
      blue = "#458588";
      purple = "#b16286";
      warn = "#7f5a13";
      danger = "#bd211b";
      aqua = "#689d6a";
    };
  };

  kanagawa = {
    mode = "dark";
    nvim = "kanagawa-wave";
    kitty = "kanagawa";
    palette = {
      bg = "#1f1f28";
      bg1 = "#16161d";
      bg2 = "#2a2a37";
      bg3 = "#363646";
      border = "#54546d";
      fg = "#dcd7ba";
      fg2 = "#c8c093";
      gray = "#54546d";
      dim = "#888780";
      sel = "#ffa066";
      selFg = "#1f1f28";
      red = "#c34043";
      orange = "#ffa066";
      yellow = "#c0a36e";
      yellow2 = "#e6c384";
      green = "#76946a";
      blue = "#7e9cd8";
      purple = "#957fb8";
      warn = "#c0a36e";
      danger = "#cd7c72";
      aqua = "#6a9589";
    };
  };

  kanagawa-lotus = {
    mode = "light";
    nvim = "kanagawa-lotus";
    kitty = "kanagawa_light";
    palette = {
      bg = "#f2ecbc";
      bg1 = "#e7dba0";
      bg2 = "#dcd7ba";
      bg3 = "#c9cbd1";
      border = "#c9cbd1";
      fg = "#545464";
      fg2 = "#605d53";
      gray = "#8a8980";
      dim = "#5e5e57";
      sel = "#cc6d00";
      selFg = "#16161d";
      red = "#c84053";
      orange = "#cc6d00";
      yellow = "#77713f";
      yellow2 = "#836f4a";
      green = "#6f894e";
      blue = "#4d699b";
      purple = "#b35b79";
      warn = "#635e35";
      danger = "#a53544";
      aqua = "#597b75";
    };
  };

  tokyo-night = {
    mode = "dark";
    nvim = "tokyonight-night";
    kitty = "tokyo_night_night";
    palette = {
      bg = "#1a1b26";
      bg1 = "#16161e";
      bg2 = "#24283b";
      bg3 = "#414868";
      border = "#414868";
      fg = "#c0caf5";
      fg2 = "#a9b1d6";
      gray = "#414868";
      dim = "#7b82a3";
      sel = "#ff9e64";
      selFg = "#1a1b26";
      red = "#f7768e";
      orange = "#ff9e64";
      yellow = "#e0af68";
      yellow2 = "#faba4a";
      green = "#9ece6a";
      blue = "#7aa2f7";
      purple = "#bb9af7";
      warn = "#e0af68";
      danger = "#f7768e";
      aqua = "#7dcfff";
    };
  };

  tokyo-night-day = {
    mode = "light";
    nvim = "tokyonight-day";
    kitty = "tokyo_night_day";
    palette = {
      bg = "#e1e2e7";
      bg1 = "#d5d8e7";
      bg2 = "#c4c8da";
      bg3 = "#b7c1e3";
      border = "#b7c1e3";
      fg = "#2c4c98";
      fg2 = "#46537f";
      gray = "#a1a6c5";
      dim = "#46537f";
      sel = "#b15c00";
      selFg = "#ffffff";
      red = "#f52a65";
      orange = "#b15c00";
      yellow = "#8c6c3e";
      yellow2 = "#a27629";
      green = "#587539";
      blue = "#2e7de9";
      purple = "#9854f1";
      warn = "#68502e";
      danger = "#a31c43";
      aqua = "#007197";
    };
  };

  # the palette of opencode's cursor theme (packages/tui/src/theme/assets/
  # cursor.json in the opencode source), the one used in the editor. the ui is
  # black, greys and white, so its accent is a light grey: a focused window or
  # a selected row has to show against the dark greys, and its text on that
  # grey is near black
  cursor = {
    mode = "dark";
    # no upstream colorscheme: nvim draws one from this palette
    nvim = "desktop";
    kitty = null;
    palette = {
      bg = "#181818";
      bg1 = "#141414";
      bg2 = "#262626";
      bg3 = "#333333";
      border = "#363636";
      fg = "#e4e4e4";
      fg2 = "#b8b8b8";
      gray = "#6b6b6b";
      dim = "#9a9a9a";
      sel = "#8a8a8a";
      selFg = "#141414";
      red = "#e34671";
      orange = "#d2943e";
      yellow = "#f1b467";
      yellow2 = "#f8c762";
      green = "#3fa266";
      blue = "#81a1c1";
      purple = "#aaa0fa";
      warn = "#f1b467";
      danger = "#e36084";
      aqua = "#82d2ce";
    };
  };

  cursor-light = {
    mode = "light";
    nvim = "desktop";
    kitty = null;
    palette = {
      bg = "#fcfcfc";
      bg1 = "#f3f3f3";
      bg2 = "#ededed";
      bg3 = "#e0e0e0";
      border = "#d4d4d4";
      fg = "#141414";
      fg2 = "#4a4a4a";
      gray = "#8a8a8a";
      dim = "#6a6a6a";
      sel = "#5c5c5c";
      selFg = "#fcfcfc";
      red = "#cf2d56";
      orange = "#db704b";
      yellow = "#c08532";
      yellow2 = "#c08532";
      green = "#1f8a65";
      blue = "#3c7cab";
      purple = "#9e94d5";
      warn = "#8d6329";
      danger = "#c92c54";
      aqua = "#55a583";
    };
  };
}
