# Justyns vehicle Pack

A combined Project Zomboid Build 42 mod containing the Yamaha Tenere 700 World Rally and Emre RE9 motorcycles,
Land Rover Discovery variants, flyable Cessna 172, and a towable mobile generator trailer.

[Download the v1.0.43 complete mod ZIP](https://github.com/11mugen11/ZomboidJVP/releases/download/v1.0.43/JustynsVehiclePack-v1.0.43.zip)

## Install

1. Download and extract the ZIP.
2. Copy its `JustynsVehiclePack` folder into `%USERPROFILE%\Zomboid\mods`.
3. Remove any older copy of this pack and disable the separate RE9, Land Rover,
   and Cessna mods, which define the same vehicles.
4. Restart Project Zomboid and enable **Justyns vehicle Pack**. For an existing
   save, enable it in that save's mod selection too.

Expected layout: `Zomboid/mods/JustynsVehiclePack/42/mod.info`.
The pack declares Build 42.20.4 or later; Build 41 is not included.

## Included changes

- **v1.0.43 multiplayer Start Engine / Hotwire fix:** the pack's `ISStartVehicleEngine:new` and `ISHotwireVehicle:new` hooks (RE9 code, applied to every vehicle) named their parameter `c` instead of vanilla's `character`. Build 42 rebuilds networked timed actions on the server from `new()`'s parameter names, so the server got a nil character and every radial-menu/start-key start failed in `complete()` (`attempted index: getVehicle of non-table: null` at `ISStartVehicleEngine.lua:27`). Cars still started by pressing W through the throttle, but the Cessna always starts through this action. Only the parameter name changed; behavior is otherwise identical. Not yet playtested in-game. Update the server and every client, then restart.
- **v1.0.42 mobile generator trailer replaces the Acty:** removes the Honda Acty fuel truck and all of its assets. Adds `Base.JVP_TrailerGenerator`, ported from Autotsar Trailers with the battery-charger slots from Tsar's Common Library and renamed to JVP identifiers, so neither mod is required and both can stay enabled. Connect it from the V menu to power the area from its own 20 L petrol tank; start/stop, generator info, disconnect and spotlights are in the same menu. It cannot be hitched while connected or running. Fixes from the original: the hidden generator's right-click options are removed on B42.20, reconnecting on the same square drives the new generator, the battery charger slots actually charge, and switching off an empty generator is no longer a failed start. Existing Acty trucks and Acty parts in a save are deleted on load. Static Lua/asset/translation cross-checks passed; not yet playtested in-game. Update the server and every client, then restart. See `JustynsVehiclePack/MOBILE_GENERATOR.txt`.
- **v1.0.41 Acty fuel transfer fix:** external-tank station filling and dispensing now use server-authoritative transfers at 8 L/s. Clients request actions and display synchronized fuel levels. Station fuel is conserved across fractional transfers, cancellation and concurrent users. Passed 40 Lua transfer regressions and an isolated Build 42 dedicated-server check using the real vehicle part. A live two-client playtest remains pending. Update the server and every client, then restart.

- **v1.0.40 Acty amphora filling:** confirmed in the native Build 42 engine that open and closed amphoras accept and retain petrol with 300 L capacity. Added external-bed-tank filling through the truck and amphora right-click menus, using the existing engine-powered four-tile hose. Server transfers clamp to remaining supply/free space, synchronize the world fluid container and debit only the amount it accepted. Amphoras containing water or mixed liquids are rejected; removal, contamination, range loss and engine shutdown stop transfer. Lua regressions cover concurrent users, capacity, contamination, menus and source conservation; native checks cover actual amphora identity, fuel support and fluid writes. Update server and clients, then restart.

- **v1.0.39 Acty pump and tank display:** station-to-bed filling uses the game's finite, server-synchronized pump action instead of the indefinite custom session. Station filling now reaches four tiles per axis. The live mechanics row shows `Gas Tank EXTERNAL - FUEL% - DURABILITY%` without duplicate condition text. Dispensing requests receive server acceptance/rejection feedback and stop after five seconds without a response. Native Build 42 dedicated-server checks passed for the actual bed part, station action, fuel writes and label; Lua checks cover station fuel debit, four-tile filling range, menus and dispensing. Live two-client playtesting remains pending. Update server and all clients, then restart.

- **v1.0.38 Acty fuel truck:** adds separate `Base.JVP_ActyFuelTruck`, using the yellow Acty and the 1200 L Tank Water model with 2000 L petrol-only capacity. Separate driving/bed tank menus; only the bed tank dispenses. The running Acty powers vehicle/generator transfers over four tiles per axis (double vanilla pump reach). All required assets are bundled. Server-authoritative transfers clamp supply/capacity and stop on engine shutdown, range loss or disconnect. Passed 24 Lua server regression cases, client menus including Build 42 Set collections, and FBX/texture checks. Live two-client playtesting and final in-game rendering remain pending. Update server and all clients, then restart. See `JustynsVehiclePack/ACTY_FUEL_TRUCK.txt`.

- **v1.0.37 occupant seat repair:** Cessna parking no longer adds fractional body height to its logical floor, which lifted seated occupants when the brake engaged. Restores stale Land Rover passenger offsets and clears leftover bike/plane pose variables when changing vehicles. Covers all three Rovers and four aircraft colors, preserves entry/exit roots and the higher cruise. Game Lua regressions pass; live graphical seating needs verification. Update server and every client, then restart.

- **v1.0.36 fixed-height Cessna cruise:** all four colors climb smoothly to a fixed 86m physics height above the standard building floor range. Roofs, hills and water no longer change powered cruise height, and the camera follows actual aircraft height continuously. V-menu landing descends smoothly; aborting returns to cruise. Expands occupant depth encoding and surface probe range for the higher flight envelope. Automated kinematics/camera/parking/reverse checks pass; high-altitude graphics and live multiplayer flight need in-game verification. Update server and every client, then restart fully.

- **v1.0.35 Cessna parking error repair:** fixes the repeated parking tick exception on B42 by copying the live vehicle Set into an ArrayList snapshot before indexed access. Retains all four colors, the V-menu brake and the 250 ms scan interval. Set-discovery regression and native collection checks cover the corrected path. Update server and clients together and restart; keep Lua checksum verification enabled.

- **v1.0.34 multiplayer Cessna parking:** saved server/client parking anchor prevents idle native-body drift and entry jumps. Adds driver V-menu Set/Release Parking Brake; engine-off parking is automatic. Includes separate Red, Blue, Green and Yellow cheat-spawn entries with identical handling and preserved non-paint pixels. Native dedicated-server and Lua/menu regressions pass; live two-client testing is pending. Install on the server and every client, then restart.

- **v1.0.33 Cessna reverse ground support:** bounded upward support catches ground penetration while retaining suspension clearance, steering and reverse momentum. Lua regression checks pass; graphical in-game reverse testing remains pending.

- **v1.0.32 Tenere fuel economy:** dedicated 23L tank, 50 MPG nominal road use (calculated 304-mile range), day-length-independent consumption and saved-tank migration without refilling. Retains damage/leakage and sandbox settings. Requires client/server update for multiplayer.

- **v1.0.31 fender and wheel alignment:** black front fender with decals retained; corrected the extra scale compensation in preview and aircraft-mounted wheel centers. Rideable wheel files and physics remain unchanged. Native imports, radial dimensions and approved mounted-fit checks pass.

- **v1.0.30 Tech Titanium and cargo access:** brown-gray Tenere paint, black decal accents and seats, gold forks, and matching aircraft-mounted colors. Original silver decals and transparency preserved. Cessna baggage discovery now handles the overlapping mounted bike while retaining native access checks.

- **v1.0.29 unloaded Tenere restoration:** rebuilds the normal chassis at rear-release handoff and reconciles fixed body panels and installed tire contacts after late network packets. Preserves missing tires and normal movement. Regression checks pass; live multiplayer riding retest remains pending.

- **v1.0.28 release identity:** preserves native motorcycle IDs across carrier rebuilds, accepts exact server mount/release tokens for already affected bikes, and retries deferred release packets. Includes a regression that fails with the prior handler. Live multiplayer retesting remains pending; existing server protocol retained.

- **v1.0.27 native release cache:** clears buffered multiplayer vehicle movement before rear-release physics resumes. Native seeded-cache and Lua handler checks pass; live two-client retesting remains pending. Existing v1.0.25 server protocol retained.

- **v1.0.26 multiplayer rear release:** uses native physics-to-world conversion when packet map coordinates and the body are out of sync; positions the bike behind the aircraft before normal physics and collision return. Includes a two-second safe hand-off and duplicate-release suppression. Client-side fix compatible with the existing v1.0.25 server. Native and multiplayer Lua regression checks pass; graphical multiplayer retesting remains pending.

- **v1.0.25 multiplayer Cessna repair:** corrected native ownership check and recurring airframe visibility, compatible normal/mounted Tenere model packet layouts, and replicated rear unload recovery. Install on the server and every client, then fully restart both. Native dedicated-server and multiplayer Lua regression checks pass; live graphical two-client verification remains pending.

- **v1.0.24 Cessna lamps/wheels:** engine-on wingtip emission compatible with Viewpoint, modeled lamp origins with stronger forward lighting, and separate ground-only rolling wheels.

- **v1.0.23 Cessna fit:** approved 20% aircraft enlargement, original-size centered Tenere, fitted seats/controls/character poses, rear staging clearance and calibrated parking/taxi handling.

- **v1.0.22 Cessna handling:** engine-controlled wingtip lamps, engine-off parking hold, cabin entry with a mounted Tenere, and momentum-preserving landing roll with brake/throttle takeover.

- **v1.0.21 Cessna gear/propeller fix:** calibrated taildragger suspension and belly clearance, nose-up recovery and ground support, and a centered spinning propeller.

- **v1.0.20 Cessna Tenere carrier:** fitted underside rack and approved mounted display, rear staging/unload, original motorcycle inventory retained, hidden mounted luggage and unchanged aircraft mass. Native Bullet isolation, dedicated-server and handler regression checks pass; graphical flight and a live two-client session remain untested.

- **v1.0.19 apocalypse Cessna:** weathered bush conversion, large main tires and tailwheel, roof cargo and working rack/wingtip lights. Native import, Lua compilation and isolated dedicated-server checks pass; graphical flight and two-client multiplayer validation remain pending.

- **v1.0.18 multiplayer riders:** observing clients apply motorcycle driver and
  passenger poses and seat positions, including riders already seated on join.
  Install the same version on the server and every client, then restart them.
  Kahlua regression checks passed; live multiplayer visual confirmation pending.

- **v1.0.17 Discovery interior:** solid supports below the seat cushions, closed
  spare-wheel mount, steering wheel extended toward the driver, and rear roof
  lining trimmed to the window. Includes the fitted roof, pillars and cargo floor.

- **v1.0.17 Yamaha**: Viewpoint windshield glass mask, black side cases and
  vanilla duffel replacing the top case/rack with the same storage capacity;
  Yamaha driver grips moved up, back and outward.

- **v1.0.11 fender:** front fender clearance matches the source model's
  clearance-to-tire-radius proportion.

- **v1.0.10 Yamaha fixes:** FBX orientation matches the working RE9; original
  wheel surfaces replace the reduced wheel geometry.

- **Yamaha Tenere 700 World Rally:** supplied Yamaha model and textures, sharing
  the RE9's driving, sounds, two riders, repair parts, cargo and rear carrier.
  Admin spawn ID: `Base.JVP_Tenere`.

- **RE9 motorcycle:** 80 mph tuning with low-speed acceleration preserved,
  custom engine audio, front cases 50 each, rear side cases 100 each, rear top
  case 250.
- **Camel Discovery:** black paint, removed Camel side logos and oval hood
  badge, dark steel wheels, trunk capacity 450.
- **All Discovery variants:** pickup-derived dashboard and steering wheel,
  two front seats and a rear bench, floor and inner panels; transparent windows.
  Seat models follow the existing seat parts' install/removal state.
- **Cessna 172:** yellow painted body with black main-wing tips, baggage
  capacity 800, original aviation skill and flight systems retained.
- **Rear motorcycle carrier:** either adventure motorcycle mounts sideways behind the
  Camel Discovery, preserving its installed parts and cargo. Its weight is added
  to the Rover. A separate mounted collision profile prevents its chassis from
  blocking the Rover while reversing; unloading restores normal collision.
  Fixed luggage-case meshes remain visible during loading and unloading.

## Rear carrier

Park the bike near the Camel Discovery, turn its engine off, and dismount.
Stand beside either vehicle and use **V → Load motorcycle onto rear carrier**.

To unload, park the Rover and use **V → Unload motorcycle from rear carrier**.
Leave a clear 3-by-3 area behind the car.

See [carrier instructions](JustynsVehiclePack/42/REAR_CARRIER.txt) for details.

## Multiplayer

Every player and the host/server must install the same pack version.

- Server `Mods` entry: `EmreAdventureVehiclePack_B42`.
- This is a local mod ZIP with no Steam Workshop ID. Do not put its mod ID in
  `WorkshopItems`.
- The internal mod ID is retained from the former Emre Adventure Vehicle Pack
  so existing saves and server settings continue to recognize it.

Native dedicated-server Tenere registration, loading and admin-spawn recovery passed with actual
vehicle APIs. Lua compilation and carrier/client/server regression tests also
passed. Multiplayer driving and streaming still need in-game verification.

## Files and credits

[Installation details and change history](JustynsVehiclePack/INSTALL_AND_USE.txt)
are included in the pack. Original vehicle identities and attribution files
are retained; see [credits](JustynsVehiclePack/CREDITS.txt) and its `credits/`
directory.

- **Additional v1.0.17 Yamaha update**: duffel moved forward 7 cm; player
  hands raised another 2 cm; Yamaha top view in the V-menu seat selector.
  Existing v1.0.17 Rover updates preserved byte-for-byte.
