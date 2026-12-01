# Trance for Omarchy

A bar widget for [Trance](https://github.com/insomniarox/trance), the music
visualizer. A click opens a card that installs Trance, starts and quits it,
changes its preset, and says when a newer Trance is out.

## Install

    omarchy plugin add https://github.com/insomniarox/omarchy-trance --enable

It asks where on the bar the widget goes. Then click it: if Trance isn't
installed yet, the card's Install button does that.

## Remove

    omarchy plugin remove insomniarox.trance

That removes the widget only. Trance itself stays installed; remove it with
`sudo pacman -R trance`.

## What it needs and does

- Omarchy with its shell plugins (Quattro), on Arch for x86_64: Trance's
  package is built for Arch.
- `curl`, which Omarchy has, and Trance, which the card installs.
- **Install and Update** open Omarchy's floating terminal, which downloads
  the newest release's `trance-x86_64.pkg.tar.zst` from GitHub and runs
  `sudo pacman -U` on that file, so sudo asks for your password there. It's
  downloaded first because pacman, given the link itself, also asks for a
  signature file the release doesn't have, and stops. A package installed
  from a file isn't updated by `pacman -Syu`, so the card offers updates
  itself.
- **The update check** asks GitHub for the address its latest release
  redirects to, headers only, when the card opens, and never otherwise.
  Nothing runs while the card is closed.
- **Everything else** goes through the `trance` command: `version --json`,
  `next`, `previous`, `random`, `current`, `quit` and `open`. The plugin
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

## License

MIT, as Trance is.
