# Shell Assets

Change the shell's pictures from the plugin's settings page (Nexus → Plugins → Shell Assets), instead
of editing files or `shell.json` by hand (from [vacuited's shell](https://github.com/vacuited/shell), GPL-3.0):

- **Profile picture**: replaces `~/.face`, shown on the dashboard and the lock screen.
- **Logo**: the Caelestia logo, your distro's logo, or any image.
- **Session GIF** and **media GIF**: the animations on the session screen and the dashboard's
  media tab.
- **No notifications** pictures for the sidebar and the lock screen.

A chosen file is copied to `~/.local/share/caelestia/assets/` and the setting points at the copy,
so moving or deleting the original does not break it. The shell's own files are never written to.
The reset button puts the shell's default back and removes the copy.
