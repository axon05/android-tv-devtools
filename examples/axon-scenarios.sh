# Scenarios for measure/stress.sh with Axon Launcher (PKG=app.axon.launcher).
# stress.sh sources this file and calls scenarios once per load phase; measure, press, tv and start_app come
# from stress.sh and lib.sh. STEPS is the number of measure calls, for the progress window.
STEPS=6
home() { tv shell am start -W -n $PKG/.HomeActivity >/dev/null; sleep 1.5; }
open() { tv shell am broadcast -a $PKG.action.CONFIG --es open "$1" >/dev/null; sleep 1.5; }
scenarios() {
  home; measure row-dock DUDUDUDUDUDUDUDUDUDU 600
  home; measure row-right-left RRRRRRRRRRLLLLLLLLLL 350
  # Starts playback only if nothing plays, and stops it again afterwards.
  local started=0
  tv shell dumpsys media_session | grep -q "state=PlaybackState {state=PLAYING" || { press P 300; started=1; sleep 2; }
  home; measure player UDUDURLRDUDU 600
  open allApps; measure all-apps RRRRDDDLLLLUUU 350; press B 300
  home; open search; measure search DDRRLLUU 450; press B 300
  start_app com.google.android.youtube.tv; sleep 6; press M 300; sleep 0.5
  measure back-from-app DUDURRLL 450
  [ $started = 1 ] && press P 300
}
