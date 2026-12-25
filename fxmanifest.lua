fx_version 'cerulean'
game 'gta5'
name 'rsg-drone'
author 'RexShack'
version '1.0.0'
repository 'https://github.com/Rexshack-FiveM/rsg-drone'
description 'RSG drones for FiveM for GTA V Enhanced: a camera drone anyone can fly, and a police drone that scans people for wanted suspects'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua' }
client_scripts { 'client/main.lua', 'client/flight.lua', 'client/scan.lua' }
server_scripts { 'server/main.lua', 'server/scan.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory' }
