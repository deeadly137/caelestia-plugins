# Tailscale

Tailscale in the bar:

- **Status icon**: shown while Tailscale is running (dimmed when stopped, or hidden with a setting). A
  dot marks an exit node in use, or something that needs attention (logged out, waiting for
  approval, a failed action).
- **Popout** (hover the icon): connect/disconnect, this device and its IP (click to copy), exit node
  picker with local network access, offering this device as an exit node, devices with their status
  (direct or relayed, last seen, traffic, expired keys; click to copy an IP), Tailscale DNS, subnet
  routes, blocking incoming connections, Tailscale SSH, switching accounts, and the admin console.
- **Quick toggle** in the utilities panel to connect or disconnect.
- **IPC**: `qs -c caelestia ipc call tailscale toggle` (also `up`, `down`, `status`).

## Requirements

- A plugin-enabled Caelestia Shell build (`caelestia-shell-plugins-git`) **2.5.0.r217** or newer.
- The `tailscale` CLI and a running `tailscaled`.

## Permissions

Reading the status works as your user. Changing anything (connecting, exit node, settings, switching
or listing accounts) is only allowed for root or Tailscale's **operator**. When a change is refused
the popout says so and offers **Allow control**, which runs
`pkexec tailscale set --operator=$USER` once and asks for your password. Nothing privileged runs
unless you press it. You can do the same yourself with `sudo tailscale set --operator=$USER`.

## Settings

Refresh interval (the popout refreshes every 3 seconds while open), connection toasts, hiding the
bar icon while stopped, and listing offline devices.

## Credit

Feature set inspired by [caelestia-tailscale](https://github.com/martijnhe/caelestia-tailscale) by
martijnhe. That project has no license, so no code was taken from it; this plugin is a separate
implementation.

## License

GPL-3.0-only. See `LICENSE`.
