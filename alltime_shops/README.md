# Luau mod template

A start for an Animal Crossing: New Horizons (3.0.3) mod in Luau, with types for the editor.

## Start

1. "Use this template" above, then clone your repository in the `mods` folder:

   ```
   git clone https://github.com/you/my_mod
   ```
2. Open the cloned folder in [Visual Studio Code](https://code.visualstudio.com) and install the extension it
   recommends, [Luau Language Server](https://github.com/JohnnyMorganz/luau-lsp).
3. Turn the mod on and start the game.
4. Where mods can be loaded again while the game runs ([API.md](API.md#while-you-write-a-mod)), saving a file does it.

What `print` writes and the mod's errors are in the log.

## What is here

| | |
|---|---|
| `main.luau` | The mod. Players are shown the comment it starts with; `require("./file")` is another file |
| `metadata.json` | Its name, author, version... |
| `romfs/` | Make one for the game's files it replaces |
| [`API.md`](API.md) | What a mod can use |
| `types/`, `.luaurc`, `.vscode/` | For the editor; not part of the mod. For newer ones, copy `types/` from this template |

## Share

Players get the zip of the repository (Code, Download ZIP) or of a release. It has the mod alone: `.gitattributes`
leaves the rest out.
