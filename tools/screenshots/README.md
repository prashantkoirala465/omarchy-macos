# Screenshots

Regenerates the images in [`docs/images`](../../docs/images).

```sh
zsh tools/screenshots/capture.zsh /tmp/shots    # ~5 min, hands off the Mac
zsh tools/screenshots/export.zsh /tmp/shots     # crop and compress into docs/images
```

`capture.zsh` opens three demo terminals (fastfetch without your user or Mac name, Neovim, btop) on
workspace 3, turns on BarPanel's demo mode (`barpanel demo on`: sample Wi-Fi networks and IP,
device names without their owner's name), then shoots the desktop, each bar panel, the launcher
and every theme. It restores your theme and workspace and turns demo mode off at the end, even if
interrupted.

It needs **Screen Recording** for the terminal you run it from. Turn on Do Not Disturb first, pause
any media (the bar shows the track title), and **look at every image before committing**: the
script hides what it knows about, not everything that could be on your screen.

The whole set is about 10 MB, mostly the 26 theme shots; keep new images to similar sizes.
