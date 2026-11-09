# Steam Workshop upload process

The repo is the master copy. The Workshop version is generated from it and kept only in a
folder on the Desktop. Never edit the Workshop version by hand.

| What | Where |
|---|---|
| Master mod (edit here, fully commented) | `ZomboidJVP\JustynsVehiclePack` |
| Workshop listing text, credits, preview | `ZomboidJVP\workshop\` (`workshop.txt`, `CREDITS.txt`, `preview.png`) |
| Build script | `ZomboidJVP\tools\build_workshop.ps1` |
| Workshop version (generated, the only copy) | `Desktop\JustynsVehiclePack Workshop` |

## Every upload

1. Make and test changes in `ZomboidJVP\JustynsVehiclePack`. Bump `modversion` in both
   `mod.info` and `42\mod.info`.
2. Build the Workshop version on the Desktop:

   ```
   powershell -ExecutionPolicy Bypass -File "C:\Users\justyn\Desktop\Justyn Vehicle Pack AI\ZomboidJVP\tools\build_workshop.ps1"
   ```

   It copies the mod, strips all code comments, leaves out the developer notes, adds
   `CREDITS.txt`, and scans for AI / other-mod references. It must end with
   `reference check passed`. If it lists lines, fix them in the repo and run it again.
3. Stage it (the game can only upload from `Zomboid\Workshop`):

   ```
   powershell -ExecutionPolicy Bypass -File "C:\Users\justyn\Desktop\Justyn Vehicle Pack AI\ZomboidJVP\tools\build_workshop.ps1" -Stage
   ```

4. Start Project Zomboid. Main menu > **Workshop** > **Create and update items** >
   `JustynsVehiclePack` > check title/description/visibility (unlisted) > **Upload**.
5. Unstage it. This saves the Workshop item id back into the Desktop folder (so the next
   upload updates the same item) and deletes the temporary copy:

   ```
   powershell -ExecutionPolicy Bypass -File "C:\Users\justyn\Desktop\Justyn Vehicle Pack AI\ZomboidJVP\tools\build_workshop.ps1" -Unstage
   ```

6. Commit the repo so the uploaded version is recorded.

## Rules for the master copy

- New files and identifiers use `JVP` names. Do not reintroduce RE9/Emre names.
- Credits for third-party assets stay in `workshop\CREDITS.txt` (the Cessna model is
  CC BY 4.0 and legally requires attribution).
- Code comments may contain anything; they never ship. Visible strings (translations,
  item names, log messages, mod.info) must not mention AI tools or other mods.
- Only functional compatibility code may name another mod's Lua global; add any such
  line to the `$allow` list in the build script.
