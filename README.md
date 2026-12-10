# My Hungary Car

My Summer Car jellegű autós játék Magyarországon, a Balatonnál.

- Motor: Godot 4.7 (GDScript, Forward+, Jolt fizika)
- Fő jelenet: `main.tscn` (a pálya a `scripts/main.gd`-ből épül fel)
- Autó: `models/auto/auto.glb` (fehér, háromajtós, az "Old Chevrolet Geo Metro" modellre építve), tartalék: `models/swift/swift.glb`
- Háttérhang: `sounds/ambient/nyari_termeszethang_minta.ogg`

## Mappák

| Mappa | Mi van benne |
|---|---|
| (gyökér) | `project.godot`, `main.tscn`, `icon.svg`, `default_bus_layout.tres` |
| `scripts/` | GDScript kód: `main.gd` (pálya, ház, udvar, hang), `player.gd` (játékos), `vehicle.gd` (vezethető autó, `Jarmu`), `door.gd`, `car_part.gd`, `car_slot.gd` |
| `models/auto/` | `auto.glb` és a belőle kibontott `auto_v5_*.png` textúrák (ezek a glb mellett kell maradjanak) |
| `models/swift/` | a saját Swift modell (`swift.glb`) és a `swift_*.png` textúrái |
| `sounds/ambient/` | természet háttérhang |
| `tools/` | Python modellező szkriptek és ellenőrző képek (Godot nem importálja) |
| `docs/` | `KREDITEK.txt`, `HANG_TELEPITES.txt`, referencia fotók (Godot nem importálja) |
| `archive/` | régi, már nem használt fájlok: régi modellek és kódok, a régi `auto_0..19.png` képek (Godot nem importálja) |

Új glb-t a régi helyére (`models/auto/auto.glb`) kell tenni: a Godot a beágyazott képeket a glb mellé bontja ki.

## Indítás

Godot 4.7-ben **Import** → válaszd a `project.godot` fájlt → F5.

## Kreditek

Lásd: [docs/KREDITEK.txt](docs/KREDITEK.txt) (a Geo Metro modell CC-BY-4.0 licencű, a kreditet meg kell tartani).
