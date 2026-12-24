# Trance for Omarchy

A bar widget for [Trance](https://github.com/insomniarox/trance), the music
visualizer. Its five bars are lit while Trance's window is open, and in the
theme's accent colour while the wallpaper is switched on, darker without the
window.
Scroll them to change the preset, or middle-click for a random one.

A click opens a panel, built from Omarchy's own panel parts:

- a switch that starts and quits Trance, with what it shows and its version;
- previous, random and next, a mash-up, and Hold, which keeps the preset;
- every preset in a searchable list, with what kind of picture each is;
- your Favorites and, behind the Lists icon, the lists you made, each a
  searchable list that shows the preset you pick, from Trance 0.4.7 on;
- what Trance listens to, from Trance 0.4.4 on;
- Trance as your wallpaper, off, on or glass, from Trance 0.4.7 on;
- Install when Trance is missing, and Update when a newer one is out.

In the panel, the arrow keys and Enter reach every control, and N, P, R, M
and Shift+H are next, previous, random, mash-up and hold (H alone moves left,
as in Omarchy's own panels). To open it from a key, bind
`omarchy-shell insomniarox.trance toggle`, for example in
`~/.config/hypr/bindings.lua`:

    o.bind("SUPER + ALT + T", "Trance panel", hl.dsp.exec_cmd("omarchy-shell insomniarox.trance toggle"))

## Wallpaper

On draws Trance behind your windows on every screen; Glass draws it over your
own wallpaper, which shows through. Either starts with the session and shows
the preset rotation of Trance's window. It comes and goes by itself:

- it runs while a media player plays, and stops a minute after the last one
  stops. Only players that speak MPRIS count, which most do. Plain mpv and most
  games don't;
- it stops on battery, while every screen shows a fullscreen window, while
  Trance's own window is on a workspace in view, and while a screensaver is up.

Your own wallpaper is there whenever it isn't. The card says what it waits for.
A video background goes on playing underneath.

## Screensaver

Omarchy can't start another screensaver than its own on idle yet. To start
Trance's from a key, from Trance 0.4.5 on, hold Omarchy's lock file so that its
own doesn't come up on top:

    o.bind("SUPER + ALT + V", "Trance screensaver", hl.dsp.exec_cmd("flock -nF $XDG_RUNTIME_DIR/omarchy-screensaver.lock trance screensaver"))

The `F` keeps it one process: without it, a killed `flock` leaves Trance's
screensaver up and the lock held. The lock screen still comes at its time. A key
bound to something else, such as volume, doesn't close it; moving the mouse
does.

## Install

    omarchy plugin add https://github.com/insomniarox/omarchy-trance --enable

It asks where on the bar the widget goes. Then click it: if Trance isn't
installed yet, the card's Install button does that.

## Remove

    omarchy plugin remove insomniarox.trance

That removes the widget and its wallpaper only. Trance itself stays installed; remove it with
`sudo pacman -R trance`.

## What it needs and does

- Omarchy with its shell plugins (Quattro), on Arch for x86_64: Trance's
  package is built for Arch.
- `curl`, which Omarchy has, and Trance, which the card installs.
- **Install and Update** open Omarchy's floating terminal, which downloads
  the one package `release.sha256` names from its tagged release on GitHub,
  checks it against the SHA-256 beside the name, and only then runs
  `sudo pacman -U` on it, so sudo asks for your password there. A failed
  download or a wrong checksum stops it before sudo. A package installed from
  a file isn't updated by `pacman -Syu`, so the card offers updates itself.
- **A newer Trance** than `release.sha256` names comes with an update of this
  plugin. Update then runs `omarchy plugin update insomniarox.trance` first,
  which shows what changed and asks. Open the card again, and Update installs
  Trance.
- **The update check** asks GitHub for the address its latest release
  redirects to, headers only, when the card opens, and never otherwise.
  Nothing runs while the card is closed and the wallpaper is off.
- **The wallpaper** is `trance wallpaper`, run by the plugin's service through
  `setpriv`, so that it ends with the shell. The service follows the
  compositor's windows and layers, the media players and the power supply while
  the wallpaper is on, and nothing while it's off. Its setting is one word in
  `~/.local/state/omarchy/trance-wallpaper`.
- **Everything else** goes through the `trance` command: `version --json`,
  `current --json`, `list --json`, `sources --json`, `next`, `previous`,
  `random`, `mashup`, `lock`, `preset`, `source`, `quit` and `open`. Whether
  Trance runs comes from the compositor's list of windows, so the bar knows
  without asking. The plugin
  never speaks to Trance's socket itself. Quit is refused while the preset
  shown has unsaved changes: save or discard them in Trance's window first.

## Developing

From a clone of this repo, link it into the shell's plugin folder:

    ln -s "$PWD" ~/.config/omarchy/plugins/insomniarox.trance
    omarchy plugin enable insomniarox.trance
    omarchy bar put insomniarox.trance --after omarchy.tray

The shell notices a save but keeps the widget it built ("Local plugin
changed" in its log, and the old widget on the bar, even after
`omarchy-shell shell reloadPlugins`), so `omarchy restart shell` is what
shows a change. Check it with `omarchy plugin validate .` and
`omarchy agent look plugin .`, which draws the bar strip only, not the card.

After a release of Trance, `release.sha256` gets its package: the line
`sha256sum trance-*-x86_64.pkg.tar.zst` prints for the downloaded file.

## License

MIT, as Trance is.
