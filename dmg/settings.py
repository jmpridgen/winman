# dmgbuild settings for winman.dmg. make-dmg.sh passes in `app` and `background`.
import os.path

app = defines["app"]
files = [app]
symlinks = {"Applications": "/Applications"}
format = "UDZO"

background = defines["background"]
window_rect = ((200, 120), (600, 380))
default_view = "icon-view"
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
icon_size = 128
text_size = 13
hide_extension = [os.path.basename(app)]
icon_locations = {
    os.path.basename(app): (150, 180),
    "Applications": (450, 180),
}
