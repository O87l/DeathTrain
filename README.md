# Death Train

A 2D side-view train-defense shooter for iPhone (landscape), built with a
SwiftUI shell hosting a SpriteKit scene. All artwork is **procedural** —
every texture is drawn in code at runtime, so the project has zero image assets.

## The game

Four fuzzy heroes ride the open wagon of a night train. Spiders crawl along
the ground and drop from webs to bite the train apart; the heroes shoot them
down, collect the gems they drop, and spend those gems on upgrades between
waves. Every 5th wave, the **Death Spider** — a giant spider fused with a
locomotive boiler — rolls in and spawns minions until it is destroyed.

- **Heroes:** a cute fuzzy hooded creature. On the start screen you pick your
  hero's fur color from **6 muted pastels** (Dusty Blue, Dusty Pink, Sage
  Green, Lavender, Peach, Butter Yellow — no white, no black, no vivid
  colors). Your three companions wear other colors from the same set.
- **Train:** dark-iron steam locomotive with brass bands, a glowing front
  lantern and a lit cab, pulling one long open wagon. Night setting: gradient
  sky, glowing moon, twinkling stars, layered parallax pines and drifting mist.

## Controls

- **Drag / hold on the screen** — your hero aims and fires his rifle toward
  your finger. The other three heroes auto-fire at the nearest spider.
- **Between waves** — an upgrade panel lets you spend gems on:
  - *Rifle Damage* (+4 per shot)
  - *Fire Rate* (+0.8 shots/second)
  - *Train Armor* (+40 max HP and repairs 40)
  - *Wagon Turret* (an auto-gun on the cab roof, 3 levels)
- **❚❚ button** (top right) pauses. If the train's HP reaches zero, it's over —
  restart from Wave 1 or return to the menu.

## Project layout

| File | What it does |
| --- | --- |
| `NightTrainApp.swift` | App entry point |
| `ContentView.swift` | SwiftUI shell: start screen, color picker, SpriteView host |
| `GameScene.swift` | Game orchestration: waves, spawning, combat, collisions, panels |
| `GameColors.swift` | The 6 pastel fur colors + shared palette |
| `Hero.swift` | One hero: procedural body, aiming rifle, bobbing + recoil |
| `Train.swift` | Locomotive + wagon + turret + lantern glow + steam |
| `Spider.swift` | Spider enemy: wiggling legs, health bar, bite states |
| `Boss.swift` | The Death Spider boss |
| `Background.swift` | Parallax night: sky, stars, moon, pines, mist, rail bed |
| `Effects.swift` | All generated textures + particle bursts (muzzle flash, sparks, explosions) |
| `HUD.swift` | Gems / wave / train HP / boss bar + shared UI builders |
| `Upgrades.swift` | Upgrade model, derived stats, between-wave panel |

- Bundle ID: `com.abddev.nighttrain` · Display name: **Death Train**
- Deployment target: iOS 17 · Swift 5 · SpriteKit + SwiftUI only, no dependencies
- Collisions are manual distance checks (no physics engine)

## Building

Open `NightTrain.xcodeproj` in Xcode 15+ and run, or build an unsigned IPA
with Codemagic using the included `codemagic.yaml` (workflow
`night-train-ipa`): it archives with signing disabled and packages
`DeathTrain.ipa`, ready to be signed with your own certificate
(e.g. with Lube) and installed.
