# rsg-drone

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

Drones you fly yourself, seen through a live camera. Anyone can buy the camera drone. Officers on duty get a police drone that scans people and recognises wanted suspects.

## Flying
1. Buy a **Camera drone** at YouTool ($1500), or a **Police drone** in the police armory ($750, police only).
2. Stand outside with some room in front of you and use the item. You see through the camera; your character holds a tablet and cannot move.
3. Keys: **W A S D** fly, **Space** up, **Ctrl** down, **Shift** faster, **mouse** look, **mouse wheel** zoom, **G** night vision (the police drone also has heat vision), **Backspace** brings it back.
4. The battery lasts 5 minutes (police 8). It charges by itself in your pocket, from empty to full in 10 minutes.
5. Out of range the picture breaks up. Turn back within 5 seconds, or the drone returns by itself.

An empty battery or a lost signal never costs you the drone. A shot or a fall into water does. Your character stays where they are while you fly, so choose a safe place.

## Police drone
Keep somebody in the middle of the screen and hold the **left mouse button** for 2 seconds. The drone tells you if the person is wanted, who it is and why, and marks them until the flight ends. Other officers on duty get the place on their map. For everybody else it only says "Not wanted", without a name.

Wanted are:
- players on the wanted list in the police tablet (F6, page **Wanted**, new in rsg-police 1.2.0),
- the suspects of AI callouts who are still free.

## Install
1. Requires rsg-core (2.18.1 for the Discord channel) and rsg-inventory (2.13.0 sells the drones). Add `ensure rsg-drone` to server.cfg after rsg-police.
2. No tables. The items `drone` (900 g) and `police_drone` (1,400 g) are added by themselves when they are missing.
3. The police drone needs rsg-police 1.2.0. rsg-target is switched off during a flight.

To try it: `/giveitem <your id> drone 1`, or `police_drone` while on duty.

Settings: `shared/config.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

See DOCS.md for details.

## Discord log
Uses the shared webhook system of rsg-core, channel `drone`. Set `set rsg_webhook_drone "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: drones destroyed (`Config.LogLost`), wanted people found (`Config.LogWanted`) and, off by default, every take-off (`Config.LogFlights`).

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
