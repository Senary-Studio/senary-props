fx_version 'cerulean'
lua54 'yes'

name 'senary_propshots'
author 'Senary'
description 'Studio photo automatique des props (outil de développement)'
version '0.6.0'

shared_script 'config.lua'
client_scripts { 'studio.lua', 'client.lua' }
server_script 'server.lua'

ui_page 'html/index.html'
files { 'html/index.html', 'html/mesure.js' }
