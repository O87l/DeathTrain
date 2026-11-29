# Death Train

A 2D side-view train-defense shooter for iPhone (landscape), built with a
SwiftUI shell hosting a SpriteKit scene. Artwork was procedural through v3;
v4 adds painted sprites (see below). (Audio: seven small generated sound
files, see below.)

## v4 — the video re-art

The whole look is rebuilt from **DESIGN-FROM-VIDEO.md** — frame-by-frame
notes on the source video, and the *only* design source for this version.
Painted sprites live in `NightTrain/Sprites/` (a folder reference, loaded
via `SpriteTex` in Effects.swift); every use falls back to the old
procedural texture if an asset is missing.

- **The train:** a small **yellow loco** + yellow carriage + brown open
  **flatbed** (no roof — the video's battle wagon is open) and a trailing
  dark-red **mine cart**. Heroes stand on the flatbed deck.
- **The station & the portal:** clear Wave 2 and the train stops at a
  **station**; its cyan **portal** transforms the loco into the dark
  **armoured form** — spiked roof plate, yellow cab slats — and mounts the
  big blue-grey **turret** on the flatbed (barrel pointing back at the
  monster). The turret is no longer sold in the panel; its damage scales
  with the Damage upgrade. The between-wave panel is now the station's
  "⛽ STATION — PORTAL ENHANCEMENTS" (Damage / Fire Rate / Armor).
- **The boss:** the red spider-train monster with the huge white grinning
  face, as a sprite that faces right (no flip). Its HP bar floats **above
  the monster** (white bar, red fill) — the HUD boss bar is gone. Below
  55% HP it **leaps on top of the wagon** every 9–12s, dealing 8 dmg/s
  until 120 damage knocks it off (or it leaps back after 3.5s).
- **Spiders:** all five kinds are the video's small **red spiders** —
  scaled/tinted per kind, legs baked in, movement sold by a scuttle
  animation; HP mini-bars restyled to white bar + red fill.
- **Heroes:** the video crew's colors — blue, green, purple, mauve —
  as painted hooded sprites with the rifle baked in (mirrored when aiming
  left, leaning into the aim). The 12-color palette is retired.
- **World:** one navy night forest for all stages (the stage index now
  only drives difficulty): no moon, no mountains, near-black teal pines,
  grey ballast, and a dark teal **swamp strip** below the track. Trackside
  **rock mounds** scroll by; about every other one carries a **green gem
  cluster** (HP 20) — shoot it off for 3 gems. The game's one resource is
  now the bright-green gem everywhere (drops, HUD, pickups).

## v3 — the chase update

- **The boss chases you now:** the Death Spider no longer blocks the track
  ahead — it comes from **behind**. On a boss wave the whole train (train +
  heroes, in a new `trainGroup` layer) surges +190pt ahead, and the flipped
  boss enters from the left, hovers behind the wagon, and **lunges in to
  bite** every few seconds. Sustained fire shoves it back; below 35% HP it
  enrages (faster lunges, red-burning eyes). When it dies, the train eases
  back to its normal position. Minions still pour in from the front.
- **Brutality:** bullet hits now burst **dark crimson blood** (bigger bursts
  on death), and the boss texture is meaner — glowing red mouth interior,
  bigger fangs over a row of lower teeth, extra shell spikes, pale scars,
  angrier brows.
- **Horror atmosphere:** every stage's sky is ~25% darker, mist and ground
  fog are thicker (+1 fog bank), the vignette bites harder at the edges and
  the top moonlight wash is dimmer. The corner webs are gone.
- **Wagon roof:** the open wagon gets an arched canopy on slim posts, with a
  warm lantern hanging at its centre over the heroes.
- **Train design pass:** side pipe runs on the boiler, a flanged brass dome,
  a slatted dark-iron cowcatcher, a round brass **"13"** plate on the cab,
  darker thicker chimney smoke, and a larger headlamp glow.
- **Hero redesign:** hooded costume with two round ears, **open eyes** with
  determined brows and a shout mouth, an ammo belt across the torso, dark
  boots, and a rifle with a magazine and longer barrel. Heroes now **face
  their aim direction** (they flip when shooting left at the boss). All 12
  fur colors were deepened into dusk versions (same hues, moodier).
- **Weapon drops:** dead spiders have a 10% chance (tanks: always) to drop
  a **golden weapon crate** that magnets to your hero: **SCATTERGUN**
  (5-pellet fan), **RAPID FIRE** (bullet hose) or **HAND CANNON** (huge
  knockback shells). Player only, replaces the current weapon, no expiry.
  The HUD shows the equipped weapon under the gem counter, and How to Play
  has a weapons legend.

## v2.1 — menus & audio

- **Main menu:** a spooky-cute night scene — dark gradient, a big glowing
  moon, spider-web corners, a spider swaying on its thread, drifting mist —
  with the title in an eerie purple/green glow and buttons for **START,
  ONLINE, OPTIONS, HOW TO PLAY, QUIT**. It also shows your hero, your best
  wave reached and how many stages you've unlocked, plus a
  "v2.1 • by AbdDev" footer. QUIT asks first, then fades out and exits.
  START opens the lobby (name, stage, team, colors) restyled as dark
  translucent cards with purple accents.
- **Online (front-end only):** your personal invite code (`DT-XXXXXX`,
  generated once and persisted), an **Invite Friends** share button, and a
  friends list — paste a friend's code (plus an optional name) to store it
  locally; entries can be deleted. Real online matches are **not** faked:
  they activate with Game Center once the Apple Developer account exists,
  and the screen says exactly that.
- **Options (all persisted):**
  - *Music* on/off + volume, *Sound Effects* on/off + volume — applied live.
  - *Graphics* High/Low — Low halves particle bursts (hit sparks, gem
    sparkles, …) and mist layers.
  - *Haptics* on/off (train-damage buzz, menu taps), *Screen Shake* on/off.
  - *Reset Progress* (with confirmation) clears stage unlocks and the best
    wave; name, colors, friends and settings are kept.
- **Audio:** `AudioEngine` (AVFoundation) loops `music.m4a` from the menu
  and plays pooled one-shot effects — `shot.wav` (throttled to ~12/sec),
  `hit.wav`, `gem.wav`, `death.wav`, `roar.wav` (boss spawn) and
  `click.wav` (menu taps). Files live in `NightTrain/Audio/` and are wired
  into the app bundle as resources.
- **In-game pause** now offers Resume / Restart / Quit to Menu, and the best
  wave you reach is recorded on the main menu.

## The game

Fuzzy heroes ride the open wagon of a night train. Spiders crawl, zigzag,
drop from webs, tank through bullets and spit venom to wreck the train; the
heroes shoot them down, collect the gems they drop, and spend those gems on
upgrades between waves. The run crosses **3 stages of 5 waves each**, and the
**Death Spider** — a giant spider fused with a locomotive boiler — closes
every stage by chasing the train from behind, lunging at the wagon and
spawning minions until it is destroyed.

- **Team size 1–4:** in the lobby you pick SOLO, DUO, TRIO or SQUAD. Your
  hero always rides at the front of the wagon; the other slots are AI
  teammates who auto-fire. Smaller teams face slightly weaker, slower
  spiders, so Solo stays fair.
- **Per-hero colors:** tap any hero in the lobby and assign its fur color
  from **12 muted dusk colors** (Dusty Blue, Dusty Pink, Sage Green, Lavender,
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
  lantern and a lit cab, pulling one long wagon with a canopy roof.

## Controls

- **Drag / hold on the screen** — your hero aims and fires his rifle toward
  your finger. Teammates auto-fire at the nearest spider.
- **Between waves** — an upgrade panel lets you spend gems on:
  - *Rifle Damage* (+4 per shot)
  - *Fire Rate* (+0.8 shots/second)
  - *Train Armor* (+40 max HP and repairs 40)
  - *Wagon Turret* (an auto-gun on the cab roof, 3 levels)
- **❚❚ button** (top right) pauses — Resume, Restart or Quit to Menu.
  If the train's HP reaches zero, it's over — restart the stage from
  Wave 1 or return to the menu.

## Project layout

| File | What it does |
| --- | --- |
| `NightTrainApp.swift` | App entry point |
| `ContentView.swift` | SwiftUI shell: main menu, lobby (name, team size, per-hero colors, stage select), Online front-end (invite code + friends), Options, How to Play, SpriteView host |
| `AudioEngine.swift` | AVFoundation audio: looping music + pooled SFX, persisted settings, haptics helper |
| `Audio/` | Generated audio resources: `music.m4a`, `shot.wav`, `hit.wav`, `gem.wav`, `death.wav`, `roar.wav`, `click.wav` |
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
- Lobby choices (team, colors, name), stage unlocks, best wave, options and
  the friends list persist in UserDefaults

## Building

Open `NightTrain.xcodeproj` in Xcode 15+ and run, or build an unsigned IPA
with Codemagic using the included `codemagic.yaml` (workflow
`night-train-ipa`): it archives with signing disabled and packages
`DeathTrain.ipa`, ready to be signed with your own certificate
(e.g. with Lube) and installed.
