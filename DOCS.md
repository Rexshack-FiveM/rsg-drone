# rsg-drone documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
The server decides who may start a drone, keeps the battery and ends flights. The pilot's game makes the drone, moves it and shows the camera; the server checks that it is the right model, made by the pilot, next to the pilot. The way it handles, the sounds and the police drone's model follow the game's own drone scripts (`am_mp_drone.c`, `fm_content_drone.c`).

## Requirements
rsg-core (2.18.1 for the Discord channel) and rsg-inventory. Optional: rsg-police 1.2.0 (police drone), rsg-target.

## The item
- It stays in the pilot's inventory during the flight, but cannot be given away, dropped or stored until the flight ends. Disconnecting or a server restart does not lose it.
- Each drone gets a serial number on its first flight. Its battery is kept with the item (`battery`, `batteryAt`).
- Using other items does not work while flying.

## A flight
- It starts outside, on foot, with 1.5 m of free space in front and room above.
- It ends when the pilot brings it back, when the battery is empty, after `SignalSeconds` out of range, and when the pilot goes down, is cuffed or, for the police drone, goes off duty. The drone is then back in the pocket.
- It is destroyed by a shot (`CanBeShot`) or by water (`WaterBreaks`). The item is gone.
- Above `height` metres over the ground it does not climb any further.
- The chat and other pages can be opened: the drone hovers until they are closed. Push-to-talk works.
- If the pilot gets hurt, the screen shows a warning.

## The scanner
- `Scan.seconds` with a person in the middle of the screen, up to `Scan.range` metres. Walls and vehicles block it.
- The server checks duty, distance and the flight, then asks `exports['rsg-police']:CheckPerson(ped)`.
- Somebody who is wanted is reported to the other officers once per `Scan.alertSeconds`.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `Drones` | One entry per item: `item` (label, weight), `models`, `speed`, `boost`, `climb`, `range`, `height`, `battery`, `zoom`, `night`, `thermal`, `police`. Another entry is another drone |
| `ChargeSeconds`, `MinBattery` | Charging time and the least battery to take off |
| `LaunchCooldown`, `SignalSeconds` | Time between flights, time out of range |
| `CanBeShot`, `WaterBreaks` | What destroys a drone |
| `Fov`, `Look` | Camera angle and how fast it turns |
| `SoundDistance` | How far away others hear a drone |
| `Controls` | Control numbers. When you change one, also change the `key_` text on the screen |
| `Scan` | Range, time and alerts of the scanner |
| `Log...` | Discord log switches |

Keep `range` under 400: the server stops sharing things that are further away from their owner. Shops and prices are in rsg-inventory (`Config.Shops.tools`, `Config.Shops.armory`).

## Exports
Server: `IsFlying(src)`. Client: `IsFlying()`. The global state `rsg_drones` lists the network ids of all drones in the air.

## Security
- Duty, health, cuffs, vehicle, battery and cooldown are checked on the server before a flight, and most of them every second during it.
- The scanner never tells a client the name of somebody who is not wanted.
- That the pilot is outside, and hits that only the pilot's own game sees, are taken from the pilot's client.

## Discord log
Channel `drone` (`set rsg_webhook_drone`).
| Event | Switch | Default |
|---|---|---|
| `flight` | `LogFlights` | off |
| `lost` | `LogLost` | on |
| `wanted` | `LogWanted` | on |

## Check in game
None of this has been seen in the game yet.
- Both models: that they load, fly and point the right way.
- Speed, leaning, and how it behaves against walls.
- That a shot by another player is noticed.
- Sounds: the flight, the alarm and the scanner.
- The tablet in the pilot's hands.
- Night and heat vision, and the scanner at a distance.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
