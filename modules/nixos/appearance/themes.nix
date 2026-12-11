# the palettes, one entry per theme and mode. every app takes its colors from
# here: the gtk flat theme, qt6ct, the bar and the menus (quickshell), kitty,
# zathura, hyprlock, the hyprland borders. adding a theme is a block here and
# nothing else; the menu and theme-apply pick it up on the next rebuild
#
# tokens, from the gruvbox flat theme the desktop already had:
#   bg/bg1/bg2/bg3  window, views and inputs, buttons and popups, scrollbars
#   border          separators, hyprland's inactive window border
#   fg/fg2/gray     text, dim labels, disabled
#   sel/selFg       accent (selection, focus) and the text on it
#   red/orange/yellow/yellow2/green/blue/purple/aqua  the syntax and status
{
  # the hex of the dark flat theme, kept as it was: everything else was built
  # against these numbers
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
      fg2 = "#7c6f64";
      gray = "#928374";
      dim = "#7c6f64";
      sel = "#d65d0e";
      selFg = "#fbf1c7";
      red = "#cc241d";
      orange = "#fe8019";
      yellow = "#d79921";
      yellow2 = "#b57614";
      green = "#98971a";
      blue = "#458588";
      purple = "#b16286";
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
      dim = "#727169";
      sel = "#ffa066";
      selFg = "#1f1f28";
      red = "#c34043";
      orange = "#ffa066";
      yellow = "#c0a36e";
      yellow2 = "#e6c384";
      green = "#76946a";
      blue = "#7e9cd8";
      purple = "#957fb8";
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
      fg2 = "#716e61";
      gray = "#8a8980";
      dim = "#8a8980";
      sel = "#cc6d00";
      selFg = "#f2ecbc";
      red = "#c84053";
      orange = "#cc6d00";
      yellow = "#77713f";
      yellow2 = "#836f4a";
      green = "#6f894e";
      blue = "#4d699b";
      purple = "#b35b79";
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
      dim = "#565f89";
      sel = "#ff9e64";
      selFg = "#1a1b26";
      red = "#f7768e";
      orange = "#ff9e64";
      yellow = "#e0af68";
      yellow2 = "#faba4a";
      green = "#9ece6a";
      blue = "#7aa2f7";
      purple = "#bb9af7";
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
      fg = "#3760bf";
      fg2 = "#6172b0";
      gray = "#a1a6c5";
      dim = "#6172b0";
      sel = "#b15c00";
      selFg = "#e1e2e7";
      red = "#f52a65";
      orange = "#b15c00";
      yellow = "#8c6c3e";
      yellow2 = "#a27629";
      green = "#587539";
      blue = "#2e7de9";
      purple = "#9854f1";
      aqua = "#007197";
    };
  };
}
