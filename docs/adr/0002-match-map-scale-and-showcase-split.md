# Keep Style Showcase Maps in Practice Room and Target 300-Stud Match Maps

The 6 existing showcase maps are separated strictly as **Style Showcase Maps** for the **Practice Room** rather than competitive arenas, while real **Match Maps** are built one at a time with distinct worm-scale geometry targeting **~300 studs** wide (revised down from 400 studs after playtesting). We kept weapon firing ranges unchanged and allow each map to opt out of rendered water (`hasWater = false`) while keeping the instant-KO death plane active. Each map uses mode-specific **Spawn Profiles** instead of duplicate map sizes.

## Considered Options

- **400 studs / 500+ studs wide:** Tried 400 studs on `match_kitchen_feast` and playtesting showed it felt too large for the current pace and weapon range; shrunk to **300 studs** as the sweet spot.
- **Separate compact and large map geometry per theme:** Rejected to avoid maintaining duplicate builds; one 300-stud layout with per-mode **Spawn Profiles** covers 2, 4, and 8 players.
- **Mandatory rendered water on every map:** Dropped because tabletop/kitchen maps read better with an open abyss/drop-off rather than forced liquid beneath every cutting board.
- **Using existing showcase maps directly in matches:** Rejected because they share a single 3-island template and are meant to serve as art-style references only.
