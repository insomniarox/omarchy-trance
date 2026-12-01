# Trance for Omarchy

A bar widget for [Trance](https://github.com/insomniarox/trance), the music
visualizer. A click opens a card that installs Trance, starts and quits it,
changes its preset, and says when a newer Trance is out.

Everything goes through the `trance` command (`trance version --json`,
`next`, `previous`, `random`, `current`, `quit`, `open`); the plugin never
speaks to Trance's socket itself. Nothing runs while the card is closed: the
check for a newer release, a request for headers only from GitHub, happens
when the card opens.

Installing runs `sudo pacman -U` on the newest release's
`trance-x86_64.pkg.tar.zst` in Omarchy's floating terminal. A package
installed from a file isn't updated by `pacman -Syu`, so the card offers
updates itself.

## Developing

The repo is linked into the shell's plugin folder:

    ln -s ~/Work/trance_plugin ~/.config/omarchy/plugins/insomniarox.trance
    omarchy plugin enable insomniarox.trance
    omarchy bar put insomniarox.trance --section right

The shell notices a save but keeps the widget it built ("Local plugin
changed" in its log, and the old widget on the bar, even after
`omarchy-shell shell reloadPlugins`), so `omarchy restart shell` is what
shows a change. Check it with `omarchy plugin validate .` and
`omarchy agent look plugin .`, which draws the bar strip only, not the card.
