# Rice Menu

Rice Menu is a native macOS launcher for installed apps and your own commands. Browse commands in folders, or type a name to find anything below the current folder. Inspired by [Omarchy](https://omarchy.org/).

## Build and run

Requires macOS 14 or later and the Xcode Command Line Tools with Swift 5.9 or later. Run `xcode-select --install` if you don't have the tools.

```sh
git clone https://github.com/fmguerreiro/rice-menu.git
cd rice-menu
swift build -c release
.build/release/rice-menu
```

The launcher finds apps in `/Applications`, `/System/Applications` and `~/Applications`, including apps one folder deep. No configuration needed. Use the arrow keys and Return to choose an entry. Escape goes back a level or closes the panel at the root.

## Add commands

Try the [example menu](examples/menu.json) with `.build/release/rice-menu --config examples/menu.json`. To load your menu by default, save it at `~/.config/rice-menu/menu.json`.

The file is a JSON array. Each entry has a `title` and either a nonempty `items` array for a folder or a `command` array. The command starts with an absolute executable path, followed by one string per argument. Rice Menu runs commands from your home directory and passes arguments as written, without expanding `~` or shell variables. Use a config file you trust: selecting a command runs it as your user.

Set `"confirm": true` on a command to put it behind a separate confirmation row. That row only appears inside the command's menu, not in search. Rice Menu rejects unknown fields, including a misspelled `confirm`.

## Bind a shortcut

Rice Menu doesn't install a hotkey or run in the background. Point your hotkey tool at the built binary, or copy it somewhere permanent:

```sh
mkdir -p "$HOME/.local/bin"
install -m 755 .build/release/rice-menu "$HOME/.local/bin/rice-menu"
```

For [skhd](https://github.com/koekeishiya/skhd), for example:

```text
ctrl + alt + cmd - space : "$HOME/.local/bin/rice-menu"
```

Use a shortcut that isn't already taken. If you want Command–Space, disable or change Spotlight's shortcut first in System Settings → Keyboard → Keyboard Shortcuts → Spotlight.

Run Rice Menu from Terminal to see configuration or launch errors.

To test app discovery, search and command configuration, select the full Xcode installation as your active developer tools and run `swift test`.
