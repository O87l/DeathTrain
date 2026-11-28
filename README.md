# Death Train

A 2D side-view train-defense shooter for iPhone (landscape), built with a
SwiftUI shell hosting a SpriteKit scene. All artwork is **procedural** —
every texture is drawn in code at runtime, so the project has zero image assets.

## The game

Fuzzy heroes ride the open wagon of a night train. Spiders crawl, zigzag,
drop from webs, tank through bullets and spit venom to wreck the train; the
heroes shoot them down, collect the gems they drop, and spend those gems on
upgrades between waves. The run crosses **3 stages of 5 waves each**, and the
**Death Spider** — a giant spider fused with a locomotive boiler — closes
every stage, spawning minions until it is destroyed.

- **Team size 1–4:** in the lobby you pick SOLO, DUO, TRIO or SQUAD. Your
  hero always rides at the front of the wagon; the other slots are AI
  teammates who auto-fire. Smaller teams face slightly weaker, slower
  spiders, so Solo stays fair.
- **Per-hero colors:** tap any hero in the lobby and assign its fur color
  from **12 muted pastels** (Dusty Blue, Dusty Pink, Sage Green, Lavender,
  Peach, Butter Yellow, Dusty Teal, Muted Coral, Lilac Grey, Pale Olive,
  Powder Rose, Muted Sky — no white, no black, no vivid colors). Duplicates
  are allowed; choices persist between launches.
- **Player name:** type your name in the lobby — it floats above your hero
  in the wagon and shows on your lobby slot.
- **Enemies — 5 types:**
  - *Crawler* — the basic ground spider.
  - *Speeder* (wave 2+) — small, long-legged, very fast, weaves side to side.
  - *Webber* — descends on a web thread; round abdomen with a pale spiral.
  - *Spitter* (wave 3+) — stops at range and lobs venom blobs at the train;
    shoot the blobs down or they splash for damage.
  - *Tank* (wave 4+) — huge, iron-plated, slow, huge HP, bites three times
    as hard.
- **Stages:** 1) **Pine Forest** — the classic night forest. 2) **Misty
  Mountains** — purple-grey sky, rocky peaks, thicker mist. 3) **Haunted
  Hollow** — dark teal-green sky, dead twisted trees, a large pale moon and
  dense fog. Stages unlock in order (progress persists); clearing Stage 3
  shows the Victory panel, with an option to keep riding in endless waves.
- **Train:** dark-iron steam locomotive with brass bands, a glowing front
  lantern and a lit cab, pulling one long open wagon.

## Controls

- **Drag / hold on the screen** — your hero aims and fires his rifle toward
  your finger. Teammates auto-fire at the nearest spider.
- **Between waves** — an upgrade panel lets you spend gems on:
  - *Rifle Damage* (+4 per shot)
  - *Fire Rate* (+0.8 shots/second)
  - *Train Armor* (+40 max HP and repairs 40)
  - *Wagon Turret* (an auto-gun on the cab roof, 3 levels)
- **❚❚ button** (top right) pauses. If the train's HP reaches zero, it's over —
  restart the stage from Wave 1 or return to the menu.

## Project layout

| File | What it does |
| --- | --- |
| `NightTrainApp.swift` | App entry point |
| `ContentView.swift` | SwiftUI shell: lobby (name, team size, per-hero colors, stage select), SpriteView host |
| `GameScene.swift` | Game orchestration: stages/waves, spawning, combat, venom, collisions, panels |
| `GameColors.swift` | The 12 pastel fur colors, the 3 stages, shared palette |
| `Hero.swift` | One hero: procedural body, aiming rifle, name tag, bobbing + recoil |
| `Train.swift` | Locomotive + wagon + turret + lantern glow + steam |
| `Spider.swift` | The 5 spider types: wiggling legs, health bar, bite/spit states |
| `Boss.swift` | The Death Spider boss |
| `Background.swift` | Per-stage parallax: themed sky, stars, moon, scenery, mist, rail bed |
| `Effects.swift` | All generated textures + particle bursts (muzzle flash, sparks, venom, explosions) |
| `HUD.swift` | Gems / stage+wave / train HP / boss bar + shared UI builders |
| `Upgrades.swift` | Upgrade model, derived stats, between-wave panel |

- Bundle ID: `com.abddev.nighttrain` · Display name: **Death Train**
- Deployment target: iOS 17 · Swift 5 · SpriteKit + SwiftUI only, no dependencies
- Collisions are manual distance checks (no physics engine)
- Lobby choices (team, colors, name) and stage unlocks persist in UserDefaults

## Building

Open `NightTrain.xcodeproj` in Xcode 15+ and run, or build an unsigned IPA
with Codemagic using the included `codemagic.yaml` (workflow
`night-train-ipa`): it archives with signing disabled and packages
`DeathTrain.ipa`, ready to be signed with your own certificate
(e.g. with Lube) and installed.
