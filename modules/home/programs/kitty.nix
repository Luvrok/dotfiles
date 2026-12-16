{ fontSize, appearance, ... }:

{
  # todo: source http proxy
  programs.kitty = {
    enable = true;
    shellIntegration.mode = "no-rc no-cursor";
    settings = {
      font_size = "${toString fontSize}.0";

      clear_all_shortcuts = "yes";

      window_padding_width = 2.5;
      confirm_os_window_close = 0;

      # the only see-through window: a little for the wallpaper, the text
      # stays opaque. hyprland leaves every other window opaque
      background_opacity = "0.98";

      enable_audio_bell = "no";
      visual_bell_duration = "0";
      bell_on_tab = "no";

      cursor_trail = 1;
      cursor_trail_decay = "0.45 0.45";
      cursor_shape = "block";
      cursor_blink_interval = 0.5;

      auto_reload_config = -1;
    };

    # the colors of the theme and the family of the font, both through the
    # state links theme-apply and font-apply repoint
    extraConfig = ''
      include ~/.local/state/hypr-theme/kitty.conf
      include ~/.local/state/hypr-font/kitty.conf
    '';

    keybindings = {
      "ctrl+c" = "copy_or_interrupt";
      "ctrl+shift+c" = "copy_to_clipboard";
      "ctrl+v" = "paste_from_clipboard";
      "ctrl+q" = "exit";
      # the zoom is native, the second action only shows the size: kitty
      # does not expose the current zoom, so the script tracks it itself.
      # every size change must go through it
      "ctrl+shift+equal" =
        "combine : change_font_size all +2 : remote_control_script ~/.local/bin/kitty-font +2";
      "ctrl+shift+plus" =
        "combine : change_font_size all +2 : remote_control_script ~/.local/bin/kitty-font +2";
      "ctrl+shift+minus" =
        "combine : change_font_size all -2 : remote_control_script ~/.local/bin/kitty-font -2";
      "ctrl+shift+0" =
        "combine : change_font_size all 0 : remote_control_script ~/.local/bin/kitty-font 0";
    };

    # ctrl+wheel zoom. wheel_up/wheel_down in mouse_map need kitty 0.50, an
    # older pin ignores these lines instead of failing. grabbed,ungrabbed
    # keeps it working over programs that capture the mouse
    mouseBindings = {
      "ctrl+wheel_up press ungrabbed,grabbed" =
        "combine : change_font_size all +1 : remote_control_script ~/.local/bin/kitty-font +1";
      "ctrl+wheel_down press ungrabbed,grabbed" =
        "combine : change_font_size all -1 : remote_control_script ~/.local/bin/kitty-font -1";
    };
  };
}
