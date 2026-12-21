# Echo Chamber

Turn based deck building game.

Simply explained: you select what cards you want to play before each turn and they will execute in order. Your goal is to explore world, defeat enemies and obtain upgrades and new cards.

Try it on [echo-chamber.adamix.me](https://echo-chamber.adamix.me) or [adamixdev.itch.io/echochamber](https://adamixdev.itch.io/echochamber).

## Backstory

This game was initially made for [hackclub haven gamejam](https://haven.hackclub.com/prague) in less than 24 hours. I started rewriting it in odin w/ raylib but then I found out about [taiyaki](https://taiyaki.hackclub.com/) and decided to improve echo chamber and participate in it. 

You can find the original code at [AdamBurdik/echo-chamber-haven](https://github.com/AdamBurdik/echo-chamber-haven)

## User Guide

If you dont care about the technical stuff, check out [user-guide.md](./user-guide.md)

---

## Dependencies

**raylib + raygui** - https://www.raylib.com

Im using raylib submodule, cause compiling had some issues on my machine. 

## How to build

You need [odin](https://odin-lang.org/) compiler installed. (Working version [dev-2026-12](https://github.com/odin-lang/Odin/releases/tag/dev-2026-12))

1. Clone the repo
```bash
git clone --recurse-submodules --shallow-submodules https://github.com/AdamBurdik/echo-chamber.git && cd echo-chamber
```

2. Build for desktop (linux/macos)
```bash
./build_desktop.sh
```

2. Build for desktop (windows)
```bash
./build_desktop.bat
```

Executable will be located in build/desktop/echo_chamber

3. Build for web (linux/macos)
```bash
./build_web.sh
```

3. Build for web (windows)
```bash
./build_web.bat
```

Web files will be located in build/web/

## Licence

MIT except for all files derivated from karl-zylinski/odin-raylib-web

Check out [LICENCE](./LICENCE)


## Credits
- Font used: [tiny5](https://fonts.google.com/specimen/Tiny5)
- Starting template: [github.com/karl-zylinski/odin-raylib-web](https://github.com/karl-zylinski/odin-raylib-web)
- Original tileset texture: [https://www.facebook.com/ArtOfTMT/](https://www.facebook.com/ArtOfTMT/posts/made-a-pixel-art-16x16-dungeon-tileset-20-tiles-total-including-variants-im-givi/118405532845641/)


## AI Usage

Mainly for searchig stuff, basically faster search engine. In the beggining I used it bit more, cause I had troubles setting up the odin raylib template properly to load fonts and everything.