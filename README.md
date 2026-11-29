<div align="center">

<img src="assets/ui/art/bg_hero_paddock.png" alt="Cart Slop GP — Arcade Racing & Party Kart Brawler" width="100%" />

# Cart Slop GP

**High-energy comic-arcade kart racing & 8-player party mayhem built with Godot 4.**
Hop-drift a twin-thruster Hero Shopping Cart or custom-painted Pro Racer across **5 living vertical circuits**, brawl across **9 party arenas** in **Knockout**, **Blast Tag**, and **Deliver**, or tear up the **SlopMart Stunt Park** — solo vs AI, on Wi-Fi LAN, or online with a 5-letter room code.

[![Latest Release](https://img.shields.io/github/v/release/HOT18594/CartSlopGP?label=Download&color=ffb800&style=for-the-badge)](https://github.com/HOT18594/CartSlopGP/releases/latest)
[![Engine](https://img.shields.io/badge/Godot-4.7.2-478cbf?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Platforms](https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Linux%20%7C%20Web-2dcb70?style=for-the-badge)](https://github.com/HOT18594/CartSlopGP/releases/latest)
[![License](https://img.shields.io/badge/License-MIT-ff4f8b?style=for-the-badge)](LICENSE)

[**Download latest release**](https://github.com/HOT18594/CartSlopGP/releases/latest) · [**What's New in 0.8.8**](#whats-new-in-v088) · [**Circuits**](#5-high-verticality-racing-circuits) · [**Party Modes**](#3-party-modes--9-unique-3d-arenas) · [**Vehicles**](#vehicles) · [**Controls**](#controls) · [**Multiplayer**](#multiplayer-online--lan) · [**Build from Source**](#build-from-source)

</div>

---

## What's New in v0.8.8

**v0.8.8** rebuilds all five circuits on one parametric banked ribbon engine, drops a five-ability **Mystery Box** system onto every track with host-relayed 3–8 player sync, and reopens the Garage as a **Zenless Zone Zero–inspired horizontal-scroll showroom** for the full **8-vehicle roster** — every car redrawn with clean comic-ink outlines, glossy clearcoat and flush-embedded signature parts.

### Mystery Boxes & the 5-Ability Item System

![Mystery Boxes and Slanted Item HUD on Stadium Circuit](docs/assets/showcase/v088_mystery_boxes.jpg)

Animated 3D **Mystery Box** rows now line every circuit — including bonus risk-reward boxes tucked onto split routes — and the slanted dark-glass **Item HUD** reveals each roll on a physical scrolling reel with speed-blur lock-in, a charges badge, a 12-second HYPER OVERDRIVE bar and device-aware **`[E]` / `[LB]`** prompts that switch live with your last input device.

| Item | Uses | What it does |
| :--- | :---: | :--- |
| **Ultra Boost** | ×1 | Fires **12 s of HYPER OVERDRIVE** — max-speed nitro with its own HUD bar and speed lines. |
| **Mega Shockwave** | ×1 | Radial shockwave that blasts every rival in range off the racing line. |
| **Slop Trap** | ×2 | Drops a pair of toxic slicks behind you to punish anyone tailing your bumper. |
| **Slop Seeker** | ×2 | Homing rocket that locks onto the rival ahead — its target sees a top-center **`! INCOMING SEEKER !`** badge and can still out-drive it. |
| **Triple Turbo** | ×3 | Three staged nitro surges: pop one now, save the rest for the closing corners. |

- **Comeback-weighted rolls** — the loot table shifts with your live placement and the gap to the leader, so the back of the pack is far more likely to roll **Ultra Boost** and **Mega Shockwave** than the leader is. No rubber-banding on the karts themselves; the boost only ever arrives through an honest Mystery Box.
- **Same rules for humans, bots and peers** — every ability simulates on the fixed physics step for you, for AI bots and for remote players, with **zero invincibility and zero immunity**.
- **Full 3–8 player host-relayed sync** — boxes, rolls, traps, rockets, shockwaves and overdrive timers are all host-authoritative and mirrored to every peer, so a Seeker fired on one screen chases the same target on all of them.
- **Comfort-aware presentation** — the roulette stops strobing under Reduced Motion and the ability dock prompt follows whichever controller or keyboard you touched last.

### Zenless Zone Zero–Inspired Horizontal-Scroll Garage

| ![New Horizontal-Scroll Garage](docs/assets/showcase/v088_garage_cart.jpg) | ![Specs, Tuning & Live Paint Shop](docs/assets/showcase/v088_garage_specs.jpg) |
| :---: | :---: |
| **`RIDES`** — the Shopping Cart on its glowing pit-bay turntable, framed by the horizontally-even slanted parallelogram portrait wall. | **`SPECS & TUNE`** — top masthead, three metric cards, segmented stat bars, `-` / `+` tuning steppers and the 8-colour **PAINT SHOP**. |

- **Unobstructed 3D showroom turntable** — the car now sits on a lit pit-bay floor shader (`assets/materials/garage_floor.gdshader`) with nothing overlapping the model, so every body panel is readable while you browse.
- **Horizontally-even slanted parallelogram portrait wall** — two clean rows of skewed cards with identical spacing and a shared baseline, filled with **8 custom illustrated portraits** from `assets/ui/art/vehicles/` instead of 3D thumbnails.
- **Bold full-perimeter electric-lime highlight** — the selected portrait glows evenly around all four slanted edges instead of one lopsided accent edge.
- **8 fast per-vehicle select animations** — each ride gets its own bespoke slide/pop beat, so flicking through the roster stays snappy instead of queuing one long transition.
- **Revamped live `SPECS & TUNE` sheet** — masthead, metric cards, chassis profile, segmented stat bars and tuning steppers re-laid so the sheet reads top-to-bottom, and every grade badge stays synced to the tune you are actually editing.
- **Live 8-colour `PRO RACER` Paint Shop** — crimson, cobalt, emerald, solar, gold, hot pink, violet and pearl repaint the open-wheel body instantly with glossy automotive clearcoat (and sync to every peer in multiplayer).

<p align="center">
  <img src="docs/assets/showcase/v088_garage_racer.jpg" alt="Racing Mode Garage showing the PRO RACER, quick-paint swatch capsule and synced S+ grade badges" width="88%" />
</p>

### 8-Vehicle Clean Comic-Ink Overhaul

![All 8 Overhauled Vehicles](docs/assets/showcase/v088_vehicles_roster.jpg)

- **Uniform scale-compensated comic-ink outlines** (`#14122a`) — every vehicle wears the same hand-inked silhouette weight regardless of its real-world size, so the `45 kg` Shopping Cart and the `3.20 t` Box Truck read as one art family.
- **Glossy automotive clearcoat** — bodies carry a tuned roughness/clearcoat response that keeps paint saturated and highlights crisp under every circuit sky.
- **Deep-indigo cockpit glass** — cabins, canopies and windscreens share one dark-indigo tint, with the `PRO RACER`'s open-wheel canopy built specifically for custom paint.
- **Flush-embedded signature parts** — 1–3 iconic details per vehicle, mathematically seated into measured GLB surfaces: **zero floating boxes, zero bolted-on scrapyard clutter.**
- **Hero Turbo Shopping Cart intact** — the chrome frame, wire basket, gold-rimmed slicks, carbon GT wing and coaxial twin thrusters survive the overhaul and now match the rest of the roster's ink line weight.

### 5 Rebuilt Banked Ribbon-Track Circuits & Performance Upgrades

- **One parametric ribbon engine** — all five circuits now share the 3D Catmull-Rom ribbon builder in `scripts/minigames/tiles/ribbon_track.gd`: true **outside-up banking up to 22°**, variable 15.6–22.4 m multiplayer-safe widths, watertight solid decks, chamfered curbs, secondary **split routes** and carved **chasm jumps**.
- **Every circuit rebuilt** — **Stadium Circuit** (`2,107 m`), **Redwood Valley** (`2,332 m`), **Sunset Canyon** (`2,323 m`), **Shipyard Circuit** (`2,150 m`) and **Glacier Pass** (`2,381 m`). Full lap previews live in [5 High-Verticality Racing Circuits](#5-high-verticality-racing-circuits).
- **Banked chase-camera roll** — the camera rolls smoothly through banked turns alongside terrain tilt and drift banking (Reduced Motion aware), while Ultra Boost keeps clean FOV headroom.
- **~4× faster analytic-derivative water shader** with a WebGL2 fallback, so rivers, waterfalls and harbours stay cheap on browsers.
- **Batched `MultiMeshInstance3D` bird flocks** — roughly **100+ fewer draw calls per map**, with the startled birds still taking flight.
- **Rebuilt Mapmaker padlock** — a crisp vector lock on the Main Menu card and its teaser dialog.
- **Solo Pause `RESTART`** — jump straight back into a solo race or sandbox run without a trip through the menus.
- **Everything from 0.8.7 still holds** — direct-LAN play (6-7 ms measured ping), one authoritative leaderboard on every screen, cartoon vehicle feel and living worlds, the lean version-stamped browser build, the slanted UI across every screen, and lobby bots in real seats.

> **Quality-of-life roadmap:** the prioritised backlog from this audit lives in [`docs/QOL_RECOMMENDATIONS.md`](docs/QOL_RECOMMENDATIONS.md).

---

## 5 High-Verticality Racing Circuits

Every circuit is a watertight closed 3D loop built from modular geometry with bridges, elevation climbs, surface grip zones, and AI racing lines.

| **Stadium Circuit** (`2,107 m` · `9.0 m` climb) | **Redwood Valley** (`2,332 m` · `34 m` climb) |
| :---: | :---: |
| ![Stadium Circuit](assets/ui/art/preview_stadium.png) | ![Redwood Valley](assets/ui/art/preview_meadow.png) |
| Two-tier mega-stadium, Skywalk jump split, and a rolling stadium wave. | Ancient redwoods, broken-bridge gorge jump, and a waterfall pass-by. |

| **Sunset Canyon** (`2,323 m` · `12.0 m` climb) | **Shipyard Circuit** (`2,150 m` · `7.5 m` climb) | **Glacier Pass** (`2,381 m` · `13.5 m` climb) |
| :---: | :---: | :---: |
| ![Sunset Canyon](assets/ui/art/preview_canyon.png) | ![Shipyard Circuit](assets/ui/art/preview_dockyard.png) | ![Glacier Pass](assets/ui/art/preview_glacier.png) |
| Banked red-rock mesas, sandstone arches, and a canyon chasm jump. | Raised container wharf, stacked-box shortcut, and slick wet lanes. | Alpine switchbacks, low-grip ice sectors, and a crevasse jump. |

---

## 3 Party Modes · 9 Unique 3D Arenas

<p align="center">
  <img src="assets/ui/art/bg_arena.png" alt="Cart Slop GP Party Modes — Knockout, Blast Tag & Deliver" width="92%" />
</p>

### 1. Knockout — Bumper Royale
Hits build Smash-style **Knockback % (`0%–250%`)** — the higher your percentage, the further each impact launches you! Trigger **Power-Slam Surge** (`E` / `F` / Right Mouse / Gamepad `B`) for shockwave knockbacks while outer stage sectors flash red and drop into the abyss.

| **Skytop Helipad** | **Molten Foundry** | **Fractured Iceberg** |
| :---: | :---: | :---: |
| ![Skytop Helipad](assets/ui/art/preview_ko_rooftop.png) | ![Molten Foundry](assets/ui/art/preview_ko_foundry.png) | ![Fractured Iceberg](assets/ui/art/preview_ko_iceberg.png) |
| Octagonal skyscraper helipad with 8 collapsing outer deck plates. | Crucible platform over molten lava with catwalks and collapsing grates. | Low-grip arctic floe surrounded by calving outer ice shelves. |

### 2. Blast Tag — Hot-Potato Chase
One cart spawns carrying a ticking **Mega-Bomb** overhead (`+18%` **Carrier Panic Overdrive** speed). Ram any rival to pass the bomb and earn a `1.8 s` **Cyan Immunity Shield**; runners fire **Juke Surge** smoke dodges to break ankles before `0.0 s` triggers a massive detonation shockwave!

| **Terrace Plaza** | **Canyon Labyrinth** | **Twin Ferries** |
| :---: | :---: | :---: |
| ![Terrace Plaza](assets/ui/art/preview_bt_plaza.png) | ![Canyon Labyrinth](assets/ui/art/preview_bt_labyrinth.png) | ![Twin Ferries](assets/ui/art/preview_bt_ferries.png) |
| Multi-tier urban plaza with central jump crown and corner ramps. | Sandstone ruins with sightline blockers and raised bridge cutoffs. | Two cargo decks separated by open water and 3 narrow jump gangways. |

### 3. Deliver — 2-Team Cargo Rush
Blue vs Red crate heist! Snatch golden supply crates (`0.45 s` quick-load) from contested high ground and race them back to your team's drop zone before the `120 s` horn sounds.

| **Harbour Overpass** | **Windmill Hills** | **Glacier Bowl** |
| :---: | :---: | :---: |
| ![Harbour Overpass](assets/ui/art/preview_harbour.png) | ![Windmill Hills](assets/ui/art/preview_farmyard.png) | ![Glacier Bowl](assets/ui/art/preview_snowfield.png) |
| `+2.2 m` central steel bridge spanning twin harbour water channels. | `+2.0 m` windmill plateau flanked by mud trenches and plank bridges. | Sunken slick-ice crater ringed by snow-berm jump kickers. |

### Sandbox — SlopMart Stunt Park
| **`144 × 144 m` Open Stunt Park** | **What's Inside** |
| :---: | :--- |
| ![Sandbox Stunt Park](assets/ui/art/preview_sandbox.png) | Free-roam playground with a real grass-and-tarmac facility: painted **Handling Loop**, twin stunt kickers, a banked `16°` **Drift Bowl**, raised terrace and pit garages, **Speed-Up Aurora** boost strips, traffic cones, dirt slalom and smashable crate pyramids. Swap between any of the 8 vehicles on the fly. |

---

## Download and Play

Grab the latest self-contained release from the [**Releases page**](https://github.com/HOT18594/CartSlopGP/releases/latest) — no installer and no account required.

| Platform | Package | How to Run |
| :--- | :--- | :--- |
| **Windows** (x64) | `CartSlopGP_v0.8.8_windows.zip` | Extract and run `CartSlopGP.exe` (single self-contained executable with embedded data pack). If SmartScreen warns on unsigned builds: **More info → Run anyway**. |
| **macOS** (Universal) | `CartSlopGP_v0.8.8_macos.zip` | Extract and open `Cart Slop GP.app`. If Gatekeeper blocks the ad-hoc build, right-click **Open** or run `xattr -dr com.apple.quarantine "/path/to/Cart Slop GP.app"`. **LAN multiplayer:** on first launch macOS 14/15 asks to allow **Local Network** access — click **Allow** (if you missed it: **System Settings → Privacy & Security → Local Network**). Without that permission macOS silently blocks LAN discovery and LAN joins. |
| **Linux** (x86_64) | `CartSlopGP_v0.8.8_linux.zip` | Extract and run `./CartSlopGP.x86_64` (`0755` executable bit preserved in zip; data pack embedded). |
| **Web** (HTML5) | `CartSlopGP_v0.8.8_web.zip` | Serve over HTTP (e.g. `python3 -m http.server 8000`) and open in a modern browser. Solo modes only (browsers lack raw UDP sockets). |

### Automatic Updates & Save Data
Desktop builds check for new releases automatically (or via **SETTINGS → CHECK FOR UPDATES**), verify the download's **SHA-256** digest, swap the binary in place, and relaunch with one click. Local settings and lap records are stored in:
- **Windows:** `%APPDATA%/Godot/app_userdata/Cart Slop GP/`
- **macOS:** `~/Library/Application Support/Godot/app_userdata/Cart Slop GP/`
- **Linux:** `~/.local/share/godot/app_userdata/Cart Slop GP/`

---

## Controls

Keyboard (WASD, one-hand Arrow cluster, or Mouse) and Gamepad work seamlessly across every mode and menu.

| Action | Keyboard / Mouse | Gamepad |
| :--- | :--- | :--- |
| **Accelerate** | `W` / `Up` | Right Trigger (`R2` / `RT`) |
| **Brake / Reverse** | `S` / `Down` | Left Trigger (`L2` / `LT`) |
| **Steer** | `A` / `D` or `Left` / `Right` | Left Stick |
| **Hop + Drift** | `Space` or `,` (hold to charge `SPARK` → `BLAZE` → `ULTRA!`) | `A` / Cross |
| **Boost** | `Shift`, `Left Mouse`, or `.` | `X` / Square |
| **Action / Surge** *(Crate Load · Power-Slam · Juke)* | `E`, `F`, or `Right Mouse` | `B` / Circle |
| **Use Item** *(Mystery Box)* | `E` / `F` / `Q` / `Right Mouse` | `LB` / `B` |
| **Horn** | `H` | Right Bumper (`R1` / `RB`) |
| **Reset Cart** | `R` or `/` | `Y` / Triangle |
| **Scoreboard / Ping** *(hold)* | `Tab` | Select / View |
| **Lobby reaction** *(in room)* | `1`–`5` | D-pad + `A` on the reaction strip |
| **Pause / Menu** | `Esc` | Start / Menu |

---

## Vehicles

All **8 vehicles** — seven road vehicles plus the race-kit **`PRO RACER`** — keep their factory livery, and the Garage shows every one with a custom illustrated portrait. Racing Garage builds spend **12 upgrade points** across speed, acceleration, handling and weight before races:

| Vehicle | Mass | Base Top Speed | Driving Character |
| :--- | :---: | :---: | :--- |
| **Shopping Cart** | `45 kg` | `19 m/s` | Featherweight wire frame, instant launch, caster rattle, razor-sharp hop-drifts |
| **Sedan** | `1.35 t` | `23 m/s` | Predictable, balanced all-rounder |
| **Sports Car** | `1.15 t` | `27 m/s` | Highest top speed, planted grip, screaming 4-gear note |
| **Taxi** | `1.45 t` | `22 m/s` | Nimble city cab with lively rear rotation |
| **Van** | `2.05 t` | `20 m/s` | Heavy momentum carrier with wide skid tracks |
| **Box Truck** | `3.20 t` | `18 m/s` | Juggernaut mass — shrugs off bumps and sends lighter carts flying |
| **Police Cruiser** | `1.55 t` | `25 m/s` | Fast pursuit V8 with strong mid-range pull |
| **Pro Racer** | `750 kg` | `29 m/s` | Open-wheel F1 chassis with custom 8-color glossy Paint Shop and razor pit-lane grip |

---

## Multiplayer (Online & LAN)

Open **PLAY → MULTIPLAYER**, customize your driver name and tag colour, and connect **up to 8 players** (plus optional AI bots):

1. **Online Room (5-Letter Code)** — Press **CREATE ONLINE ROOM** to open an outbound relay tunnel (zero port forwarding required) and share your 5-letter room code (e.g. `SLOPZ`), or toggle the room public so friends can join from **BROWSE ROOMS**.
2. **Same Wi-Fi / LAN** — Press **CREATE LAN ROOM** for zero-internet local play; friends on the same network discover the room automatically under **BROWSE ROOMS**.
3. **Full Mode & Arena Picker** — Inside the 2-column room lobby, the host can switch freely between **Racing**, **Knockout**, **Blast Tag**, **Deliver**, and **Sandbox**, preview all **15 maps** with live screenshots, configure bot count or team assignments, and launch straight into the match.
4. **Lobby Reactions & Ready Gate** — While waiting, everyone can spam one of five synced reactions (`GG!`, `START!`, `LOVE`, `SLOP!`, `HONK!`) with mouse, keys **1–5** or gamepad; each one pops up as bold coloured text with the sender's name, floats up with a playful wiggle and fades out (no boxes, no bars), and is rate-limited. The host also gets a ready/presence gate (WAITING / AWAY / START ANYWAY) so a match can't launch while a player is still in the garage or loading.
5. **Bots Occupy Real Seats** — the 8 lobby seats are shared between humans and bots: with 3 bots, only 5 humans can join (enforced by the host and the room server, with a clear "room is full" reason). Bots appear in the roster as **`BOT 1…5`** with a robot icon, can be moved between ALPHA/BETA by the host exactly like humans, and Auto-Arrange balances everyone across teams live on every player's screen.

**Bots with a brain.** Set Easy, Normal, or Hard per room: hunters intercept, runners juke, rivals defend lines and boost jump ramps — all in the same karts with the same rules as you.

---

## Build from Source

Requires [**Godot Engine 4.7.2**](https://godotengine.org/download/) (standard GDScript build) with 4.7.2 export templates installed.

```bash
git clone https://github.com/HOT18594/CartSlopGP.git
cd CartSlopGP

# Headless boot check
godot --headless --path . --quit

# Open in the Godot editor (or press F5 to play)
godot --editor --path .
```

### Repository Structure

```text
scenes/
  ui/          Centered comic-arcade menus, Garage, 2-column lobby & HUD
  minigames/   Racing circuits, Knockout, Blast Tag & Deliver scenes
  player/      Kart controller, chase camera & boost feedback rigs
  track/       Holographic Speed-Up Aurora boost pad prefab
scripts/
  minigames/   Spline/grid circuit builder, 5 track themes & 3 party modes
  vehicles/    8-vehicle catalog, procedural 4-gear audio & toon visuals
  effects/     Layered GPU ambient systems, FX quality tiers & budget probes
  feedback/    Per-car batched drift marks, skid audio & impact feedback
  ui/          Slop-Slash custom-drawn HUD gauges, parallelogram bars & cards
  net/         ENet LAN + UDP relay tunnel client, authoritative clock sync & standings
  systems/     Settings (atomic save), scene loader & SHA-256 verified self-updater
assets/        CC0/open models, PBR surfaces, shaders, audio, fonts & 18 map renders
  ui/art/      Garage key art, menu art & 8 custom vehicle portraits (ui/art/vehicles/)
```

---

## Website & Web Hosting

- **Website:** the static marketing site is served from [`docs/`](docs/) and
  published to GitHub Pages (classic `docs/` folder deployment) →
  **https://hot18594.github.io/CartSlopGP/**. Brand assets (favicons, app icons,
  OpenGraph/Twitter images) are generated reproducibly from the official game art
  with `python docs/tools/build_brand_assets.py` (add `--check` to verify).
- **Browser client hosting:** the Godot Web export is delivered from Cloudflare
  **R2 + a CDN Worker** (Cloudflare Pages cannot host the ~121 MB data pack); the
  reference deployment package, version-parity model and manual Cloudflare/DNS
  steps are documented in [`deploy/web/`](deploy/web/). The Pi keeps the live
  relay/API/console and can serve `/play` over HTTPS as a fallback. Web exports
  are stamped with `version.json`, so a stale `/play` client is refused at build,
  stage, deploy and launcher level.

## Credits & License

- **Engine:** [Godot Engine 4.7.2](https://godotengine.org/) (MIT)
- **3D Kits & Surfaces:** Kenney *Car Kit*, *Racing Kit*, and *Nature Kit* (CC0), Poly Pizza go-kart & shopping-cart models, and Poly Haven PBR textures & foliage (CC0)
- **Audio:** Kenney *Impact*, *Digital Audio*, and *Interface* packs (CC0), OpenGameArt CC0 engine/horn samples, and procedural synth layers
- **Typography & UI:** *Luckiest Guy* (Apache 2.0), *Fredoka* (SIL OFL 1.1), and Kenney *Cursor Pack* (CC0)

Full asset attributions are listed in [CREDITS.md](CREDITS.md). Source code is licensed under the [MIT License](LICENSE); third-party assets retain their respective licenses as documented in [CREDITS.md](CREDITS.md).
