# How the window of dist/Blood Draw.dmg looks, for dmgbuild: the app, an arrow and the Applications folder.
# scripts/release.sh passes the app as -D app=PATH and this folder as -D here=PATH. tools/gen_disk_window.swift
# draws the background for these places; dmgbuild takes window@2x.png along by itself.
files = [defines["app"]]
symlinks = {"Applications": "/Applications"}
icon = defines["app"] + "/Contents/Resources/BloodDraw.icns"
background = defines["here"] + "/window.png"
window_rect = ((300, 300), (660, 420))
icon_locations = {"Blood Draw.app": (180, 190), "Applications": (480, 190)}
icon_size = 128
text_size = 13
format = "ULFO"
