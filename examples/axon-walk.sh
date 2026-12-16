# Steps for measure/walk.sh with Axon Launcher (PKG=app.axon.launcher): every screen once, a screenshot each.
# walk.sh sources this file and calls steps; shot, back, press and tv come from walk.sh and lib.sh.
keys() { press "$1" "${2:-450}"; }
open() { tv shell am broadcast -a $PKG.action.CONFIG --es open "$1" >/dev/null; sleep 1.5; }
steps() {
  press M 300; sleep 2; shot home
  keys RRRR; shot row
  keys H; sleep 1; shot options; back
  keys LLLL; keys DR; shot dock-settings; keys C; sleep 1.5; shot settings; keys DDDDDD 300; shot settings-scrolled; back
  open allApps; keys RRDD; shot all-apps; back
  keys LLLL; sleep 0.3; shot dock-search; keys C; sleep 1.5; shot search
  tv shell input text Nosferatu; sleep 0.4; shot search-loading; sleep 4; shot search-results; back; back
  keys UU; shot top-avatar; keys C; sleep 1.5; shot profiles; back
  keys D; keys LLLL; keys C; sleep 6; shot app-started; press M 300; sleep 0.3; shot home-after-app; sleep 1.5; shot home-settled
  tv shell am broadcast -a $PKG.action.CONFIG --es dev loading >/dev/null; sleep 1.2; shot loading; sleep 10
}
