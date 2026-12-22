<div align="center">
  <h1>Yoko-YzTato</h1>
  <p><strong>A content-heavy Brotato expansion built from structured resources and focused runtime systems.</strong></p>
  <p>Characters · Weapons · Items · Enemies · Worlds · Gameplay systems</p>
  <p>
    <a href="https://github.com/CYoJkoY/Yoko-YzTato/releases"><img src="https://img.shields.io/github/v/release/CYoJkoY/Yoko-YzTato?display_name=tag&sort=semver&style=flat-square&label=release" alt="Latest release"></a>
    <a href="https://github.com/CYoJkoY/Yoko-YzTato/actions/workflows/release.yml"><img src="https://img.shields.io/github/actions/workflow/status/CYoJkoY/Yoko-YzTato/release.yml?style=flat-square&label=build" alt="Build status"></a>
    <img src="https://img.shields.io/badge/Brotato-1.2.0.3-478CBF?style=flat-square" alt="Brotato 1.2.0.3">
    <img src="https://img.shields.io/badge/Mod%20Loader-6.3.0-5965FF?style=flat-square" alt="Mod Loader 6.3.0">
    <a href="LICENSE"><img src="https://img.shields.io/github/license/CYoJkoY/Yoko-YzTato?style=flat-square" alt="MIT License"></a>
  </p>
  <p><a href="#what-it-is">Overview</a> · <a href="#content">Content</a> · <a href="#runtime-model">Runtime</a> · <a href="#installation">Install</a> · <a href="#development--support">Development</a></p>
</div>

> **Core boundary:** resources describe content, `Yoko-NewContentLoader` owns shared registration, and `extensions/` handles behavior that requires deeper Brotato integration.

## <img src="assets/readme/icons/overview.svg" width="20" height="20" alt=""> What it is

Yoko-YzTato is the content-heavy expansion layer of the Yoko Brotato mod stack. It combines a large resource catalog with narrow runtime extensions rather than turning every new mechanic into bespoke registration code.

```text
content data → NewContentDataDLC1.tres → Yoko-NewContentLoader → Brotato services
                                      ↘ extensions/ ↗
```

## <img src="assets/readme/icons/features.svg" width="20" height="20" alt=""> Content

| Category | Location |
| :--- | :--- |
| Characters | `content/characters/` |
| Weapons | `content/weapons/` |
| Items | `content/items/` |
| Enemies / entities | `content/entities/` |
| Challenges | `content/challenges/` |
| Maps / backgrounds | `content/maps/` |
| Projectiles | `content/projectiles/` |
| Particles | `content/particles/` |
| Sets | `content/sets/` |
| Structures | `content/structures/` |
| Zones | `content/zones/` |
| Scenes | `content/scenes/` |
| Localization | `translations/` |

`NewContentDataDLC1.tres` is the aggregate DLC resource consumed by the loader.

When MoreGhostExpansionPack is enabled, YzTato owns the `extra_starting_weapons` entries for its 13 characters. The entries reference ghost weapon IDs by string, so YzTato remains loadable without MoreGhostExpansionPack; Yoko-NewContentLoader skips unavailable weapon IDs until that pack is enabled.

## <img src="assets/readme/icons/architecture.svg" width="20" height="20" alt=""> Runtime model

Runtime extensions remain organized around the system that owns the behavior.

| Area | Examples |
| :--- | :--- |
| Combat | Weapon behavior, projectiles, hit effects, custom effects |
| Entities | Enemy behavior, targeting, spawning, special entities |
| Run / player | Player and run-state integration |
| Waves | Wave logic and spawning |
| Shop / upgrades | Shop hooks and item/weapon services |
| Content services | Lookups and shared support |

`mod_main.gd` is the runtime entry point.

Nextgen Aegis is a unique Tier IV item granting +8 Armor. Its independent `nextgen_aegis_effect_1.tres` resource configures the charge cap with `value`, the seconds per charge, and the maximum-hit threshold as a fraction of max HP. Keep each effect in its own `<item_name>_effect_<index>.tres` file and list those resources explicitly in the item's `effects` array; do not embed effect resources in item data. Each wave starts with one charge. After dodge and ordinary shields resolve, a charge negates an eligible attack at or below the configured threshold after armor, or a lethal attack. Self-damage and damage-over-time do not consume charges. Material-health characters use their current materials for the lethal check. Curses reduce the charge cap, slow recharge, and lower the damage threshold. Taking a hit preserves recharge progress; reaching the cap discards excess time. Charges reset each wave and stop recharging on death or wave cleanup. A charge-cell meter beneath each owner's left HUD shows their charges and next recharge countdown, including separate labeled rows in co-op.

Blade Dancer uses the weapon's existing `Hitbox`. Its legacy horizontal adjustment applies only to a copy of the primary `RectangleShape2D`; circular and other shapes retain their original local geometry, and an absent shape skips the adjustment. The orbit and projectile-erasure setup do not depend on rectangle geometry. When the orbit enables the collision, it also restores the `Hitbox.active` damage gate. Weapons still need to follow the base `Hitbox` lifecycle; custom attack animations are not replayed by the orbit.

Sword Immortal uses the self-contained `content/projectiles/player/immortal_sword/` style (monochrome sword and animated mist). Flying-sword mode `1` remains serialized as `1`; mode `0` still belongs to Qi Sword Wielder.

`content/projectiles/player/weapon_projectile.gd` is an opt-in weapon-hit proxy for replacement projectiles. Spawn it with the originating `Weapon`, a snapshot of its current stats, and `args.effects = weapon.effects`; assign an attack ID before spawning a volley. It forwards hit / critical / kill / one-shot / critical-gold events through the source hitbox's registered callbacks, replacing hitbox-bound arguments and temporarily providing the actual impact hitbox to synchronous weapon callbacks. Native weapon callbacks own lifesteal and damage tracking, so the proxy does not run those a second time. Pool return clears the source references; reuse restores the kill-event subscription removed by the base pool. Do not additionally bind the weapon's hit/kill callbacks to the projectile signals.

This preserves standard weapon effects and mod callbacks using the same combat contracts without per-effect or per-mod branches. It cannot reproduce custom attack animations, unrelated collision listeners, or asynchronous code that later reads the weapon's scene-local hitbox. Those systems need to consume the supplied impact hitbox explicitly; arbitrary third-party behavior cannot be guaranteed by a generic proxy.

Kill-based stat gains and weapon upgrades, pickup-count stat gains, and flying-sword thresholds are positive effects. Their `value` is temporarily treated as negative only while cursing, so the threshold decreases; the resulting effect remains positive and cannot be removed as a mutation penalty. `extensions/dlc_1_data.gd` owns the sign rules in independent `id`, `key_hash`, and `custom_key_hash` dictionaries. The first matching entry wins in that order. Kill-based stat gains also retain their separate cursed `scaling_percent` adjustment.

All YzTato characters declare `required_item_set = "Yoko-YzTato"`, so the game applies its standard disabled-set checks to character selection. Items and weapons use the same registered set for starting-equipment availability and shop pools. Re-enabling the set preserves unlock progress.

## <img src="assets/readme/icons/installation.svg" width="20" height="20" alt=""> Installation

Requirements: **Brotato 1.2.0.3**, **Brotato Mod Loader 6.3.0**, and [Yoko-NewContentLoader](https://github.com/CYoJkoY/Yoko-NewContentLoader).

1. Install the required game and loader versions.
2. Install the matching NewContentLoader release.
3. Download the latest `YzTato-*.zip` from [Releases](https://github.com/CYoJkoY/Yoko-YzTato/releases).
4. Place the ZIP in the Mod Loader `mods` directory.
5. Launch Brotato and verify the dependency chain loads.

For development, the intended unpacked layout is:

```text
mods-unpacked/
├── Yoko-NewContentLoader/
└── Yoko-YzTato/
```

## <img src="assets/readme/icons/development.svg" width="20" height="20" alt=""> Development & support

For new content, separate resource data, runtime hooks, registration, and localization. Changes to shared runtime behavior should be tested with the complete dependency stack.

`manifest.json` is authoritative for version `1.3.4`, dependencies, and the declared Brotato / Mod Loader compatibility.

Stat threshold subeffects are checked when equipped, after item bonuses change, and every half second throughout the run (including the shop). Falling below a threshold or removing its parent removes the active subeffect. Inactive threshold lines are shown entirely in gray; active lines retain their normal colors. Version 1.3.3 fixed this lifecycle and unified the comparison rules used by execution and display. Version 1.3.4 caches repeated threshold work and repairs runtime compatibility paths; see the [audit and benchmark](docs/compatibility-1.2.0.3.md) for evidence and limits.

Run `godot --no-window --path <Brotato> --script res://mods-unpacked/Yoko-YzTato/tests/check_stat_threshold.gd` for threshold, cleanup, multiplayer and text regression coverage with the full mod stack.

Validate registered content ownership with `python tests/check_item_set.py`. From a working Brotato project with Mod Loader, NewContentLoader and the required DLC available, run `godot --no-window --path <Brotato> --script res://mods-unpacked/Yoko-YzTato/tests/check_item_set.gd` to check enabled, disabled and re-enabled availability. The runtime check changes selection and unlock state only in memory and restores it before exiting.

<a href="https://cyojkoy.github.io/Payment/"><img src="assets/readme/support-cta.svg" alt="Support Yoko-YzTato" width="900" style="max-width:100%;height:auto;"></a>

Development support: **https://cyojkoy.github.io/Payment/**

## License

Yoko-YzTato is licensed under the [Custom License](LICENSE).

<div align="center"><sub>Yoko-YzTato · Brotato content expansion by Yoko.</sub></div>
