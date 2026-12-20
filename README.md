# C&C Remastered score screen fix

In the original Command & Conquer, the end-of-mission score screen shows a number next to each
bar: how many units and buildings each side lost. In the Remastered Collection those numbers
never appear. Only the bars are drawn.

This is a one-byte fix for that. It works for both Tiberian Dawn and Red Alert.

<table>
  <tr><th></th><th>Before</th><th>After</th></tr>
  <tr>
    <th>Tiberian Dawn</th>
    <td><img src="cnc_borked_bars.png" alt="Tiberian Dawn before the fix: no numbers next to the bars"></td>
    <td><img src="cnc_fixed_bars.png" alt="Tiberian Dawn after the fix: casualties 0 and 14, buildings lost 0 and 3"></td>
  </tr>
  <tr>
    <th>Red Alert</th>
    <td><img src="ra_borked_bars.png" alt="Red Alert before the fix: only the Soviet buildings-lost number shows"></td>
    <td><img src="ra_fixed_bars.png" alt="Red Alert after the fix: casualties 1 and 13, buildings lost 0 and 5"></td>
  </tr>
</table>

In Red Alert, the last number on the screen (Soviet buildings lost) already showed before the
fix. The rest stayed blank. Full screenshots are [further down](#full-screenshots).

## What's wrong

The remaster's score screen does try to show the numbers. It counts each one up while its bar
fills, just like the original. But the number text uses the same "typewriter" effect as the
headings (letters appearing one at a time behind a green cursor), and:

1. every frame, the score screen sets the number to the current count, which restarts the
   typewriter from zero letters;
2. when the bar finishes, it sets the final count one last time (restarting the typewriter
   again) and then stops updating that row.

Nothing ever advances the typewriter after that, so the number stays at zero letters: blank.
The headings and the Leadership, Efficiency and Total Score numbers work because their text is
set once and the typewriter is left to run.

The fix changes the number text from typewriter mode to "show instantly". The numbers then
count up next to the bars and end on the real totals.

## Applying it

1. Close the game.
2. Download `Patch-ScoreScreen.ps1` and read it. It's short.
3. In PowerShell, run:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\Patch-ScoreScreen.ps1
   ```

   It finds the game through Steam. If it can't, pass the folder:
   `-GamePath "D:\SteamLibrary\steamapps\common\CnCRemastered"`.
   If it says it can't write to the game folder, run PowerShell as administrator.

The script:

- only patches the exact `ClientG.exe` it was made for (SHA-256 below), and stops without
  changing anything otherwise;
- checks that the two bytes it changes are what it expects;
- saves the original as `ClientG.exe.orig` next to it;
- checks the patched file's SHA-256, and puts the original back if it doesn't match.

### Undoing it

```powershell
powershell -ExecutionPolicy Bypass -File .\Patch-ScoreScreen.ps1 -Undo
```

Or use **Verify integrity of game files** in Steam, which also restores the original.

### Doing it by hand

In any hex editor, open `ClientG.exe` and change the byte at file offset `0x23F0F6` from `02`
to `00` (the bytes at `0x23F0F5` go from `6A 02` to `6A 00`).

**Make sure the hex editor is in overwrite mode, not insert mode.** Many hex editors insert by
default, like a text editor: typing `00` then adds a byte instead of replacing one, which shifts
the rest of the program and the game won't start.

- **HxD:** the status bar shows OVR or INS, and the Insert key switches between them.
- **VS Code's Hex Editor extension:** inserts by default. Switch with the Insert key, the edit
  mode in the status bar, or "Hex Editor: Switch Edit Mode" in the command palette. To make
  replace the default, set `"hexeditor.defaultEditMode": "replace"` in your settings.

After saving, the file must still be exactly 34,797,928 bytes. Keep a copy of the original first, so you can put it back if anything goes wrong.

| | SHA-256 of `ClientG.exe` |
|---|---|
| Original | `D405ED389548BE51C67740BB6309DE10A5F02BDFC86324A10C9AD3B663C08897` |
| Patched | `37A8130B1EA47E365F8D21C58299469390D920B5BD71687231EA7FEA95BC996C` |

## Details

`ClientG.exe` is 32-bit. The score screen sets up each casualties and buildings-lost row in a
function at `0x63FC80`. It puts the row's heading and number text into typewriter mode by
calling a set-mode function at `0xF1D100` with `2`. The patch changes the argument for the
number text (`push 2` at `0x63FCF5`) to `0`, which is the mode that shows text instantly. The
heading's call just above it is left alone, so headings still type out.

The per-frame row update is at `0x644FB0`. The text setter (`0xF1D120`) resets the
typewriter's progress, and the typewriter tick (`0xF1DE40`) is only called by that row update
while the bar is still filling.

## Things to know

- This changes EA's program. No EA files are distributed here: the script edits your own copy.
  Use it at your own risk.
- It's been tested in single-player Tiberian Dawn and Red Alert.
- Online multiplayer hasn't been tried with a patched exe. Stick to single-player, or undo the
  patch first.
- A Steam update or "verify integrity of game files" puts the original exe back. Run the script
  again afterwards.

## Full screenshots

Tiberian Dawn, before and after:

![Tiberian Dawn score screen before the fix](cnc_borked.png)

![Tiberian Dawn score screen after the fix](cnc_fixed.png)

Red Alert, before and after:

![Red Alert score screen before the fix](ra_borked.png)

![Red Alert score screen after the fix](ra_fixed.png)
