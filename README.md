# Android TV devtools

Tools for testing an Android TV app the way people use it: with a real Bluetooth remote, on a busy device with
little free memory, and measured frame by frame. Built while developing
[Axon Launcher](https://github.com/axon05/axon-launcher) on a Google TV Streamer, usable for any Android TV app.

| Folder | What's in it |
|---|---|
| [`bt-remote/`](bt-remote/README.md) | A phone app that turns the phone into a Bluetooth remote for the TV, controlled over adb |
| [`remote/`](#remote) | Pair, connect, press keys and forget the phone remote |
| [`tv/`](#tv) | Load the TV (CPU, RAM, apps), navigate its settings |
| [`measure/`](#measure) | Frame statistics, Perfetto traces and their analysis, stress test, walkthrough, heap leaks |
| [`examples/`](examples) | Scenarios and a walkthrough for Axon Launcher |
| [`docs/`](docs/compose-tracing.md) | Seeing which composables recompose in a slow frame |

## Why

`adb shell input keyevent` puts a key straight into the TV's input queue. A remote's press travels over Bluetooth
and the TV's HID host, arrives with its own timing and comes from an input device of its own class. Jank and focus
bugs that show with the remote can hide with `input keyevent`. The phone remote sends real Bluetooth HID reports,
and the TV classes it like the Google TV remote (`KEYBOARD | DPAD | BATTERY | EXTERNAL`).

A development TV is also rarely as busy as a viewer's: the stress test and the walkthrough run the app with four
busy cores, about 1.2 GB of memory held and the big streaming apps in memory.

## Requirements

- `adb` with the TV connected (Developer options > USB debugging or network debugging) and, for key presses, a
  phone with Android 12 or newer (tested: Pixel 6 on Android 17, Google TV Streamer on Android 14)
- `bash` and `python3`; for the trace analysis `pip install perfetto pandas`; for the progress window `zenity`
- To build the phone app and the TV helper: JDK 17 and the Android SDK (platform 36, build-tools)

## Setup

All scripts read three environment variables:

| Variable | Meaning | Example |
|---|---|---|
| `TV` | adb serial of the TV | `192.168.1.50:5555` |
| `REMOTE` | adb serial of the phone running bt-remote | `R5CT1234ABC` or `192.168.1.60:41234` |
| `PKG` | package of the app under test | `app.axon.launcher` |

```bash
export TV=192.168.1.50:5555 REMOTE=<phone serial> PKG=<package>
```

Once: install the phone app, push the TV helper, pair (details in [`bt-remote/README.md`](bt-remote/README.md)).
Both files are ready to download from the [latest release](https://github.com/axon05/android-tv-devtools/releases/latest):
`bt-remote.apk` for the phone and `bttool.dex` for the TV.

```bash
adb -s $REMOTE install -r bt-remote.apk
adb -s $REMOTE shell pm grant app.axon.btremote android.permission.BLUETOOTH_CONNECT
adb -s $TV push bttool.dex /data/local/tmp/
remote/pair.sh
```

To build them yourself instead, see [Build](bt-remote/README.md#build) in the bt-remote README.

## remote

| Script | Does |
|---|---|
| `remote/pair.sh` | Pairs the phone with the TV, confirms the pairing dialogs on both over adb (the TV's only once it has focus, so OK never lands in an app), waits for the bond, then runs `connect.sh`. Takes about 25 s. |
| `remote/connect.sh` | Lets the TV open the HID connection to the paired phone. The TV refuses a connection the phone starts the first time, and after a restart of the TV or its Bluetooth the link may need this again. Uses `BtTool connect` on the TV. |
| `remote/keys.sh <keys> [gap]` | Presses keys and returns once all are sent. Reconnects first if needed. |
| `remote/forget.sh` | Unpairs on both sides. Needed after changing the remote's HID descriptor: the TV keeps a device's descriptor until it's unpaired. |

Keys: `U` `D` `L` `R` arrows, `C` OK, `H` OK held 800 ms, `B` back, `M` home, `P` play/pause, `+` `-` volume, `X`
mute, `N` menu. `gap` is the pause between presses in ms (default 450); each press is held 100 ms.

```bash
remote/keys.sh DDRRC 400      # down, down, right, right, OK
```

In your own scripts, `source lib.sh` gives `press <keys> [gap]`, `ensure_remote`, `tv <adb args>`,
`phone <adb args>`, `start_app [package]`, `remote_name`, `remote_addr` and `remote_connected`.

## tv

| Script | Does |
|---|---|
| `tv/load.sh cpu` | Four busy loops (`yes > /dev/null`), one per core. They keep running after adb exits. |
| `tv/load.sh ram` | Holds `RAM_MB` (default 1200) MB in a pipe until stopped. Runs in the foreground: the memory is held only while its adb shell stays open, so start it in the background (`tv/load.sh ram &`). |
| `tv/load.sh apps` | Opens the apps in `APPS` once (default Netflix, Disney+, Prime Video, YouTube), so they sit in memory, then goes home. |
| `tv/load.sh stop` | Ends the CPU and RAM load. |
| `tv/load.sh state` | Available memory, and the app's process ID and `oom_score_adj` if `PKG` is set. |
| `tv/nav.sh "<text>" [key]` | Presses a key (default `DPAD_DOWN`) until the focused item shows the text, then OK. Finds an entry in the TV's settings without counting positions, which differ between devices and versions: `tv/nav.sh "Accessibility"`. The text is matched as the TV shows it, in the TV's language. Gives up with exit code 1 after 25 presses. Uses the TV's own key injection, not the phone remote. |

With all load on, the Google TV Streamer (2 GB) had 140 to 220 MB available.

## measure

### frames.sh

```bash
measure/frames.sh DUDUDUDUDU 600 row-dock
row-dock                 190 4 (2.11%) 13ms 14ms 21ms
```

Presses the keys and prints the app's frames over them from `dumpsys gfxinfo`: frames rendered, janky frames,
50th, 90th and 99th percentile frame time. A 60 Hz frame has 16.7 ms.

### framestats.py

```bash
adb -s $TV shell dumpsys gfxinfo $PKG framestats | python3 measure/framestats.py
120 frames | composition max 2.1 ms | frame median 13.9 ms, max 21.3 ms | over 16.7 ms: 5
```

The frames of the last 2 seconds or so, from the per-frame timestamps: how long the slowest composition (from
`AnimationStart` to `PerformTraversalsStart`) took, the median and slowest frame, and how many took longer than 16.7 ms.

### trace.sh, late_frames.py, slow_frames.py

```bash
measure/trace.sh run.pftrace DUDUDU 1100
python3 measure/late_frames.py run.pftrace $PKG
python3 measure/slow_frames.py run.pftrace $PKG 6
```

`trace.sh` records a Perfetto trace of the app while the remote presses the keys: scheduling, CPU frequency, the
app's trace sections and SurfaceFlinger's frame timeline (config in `measure/trace.cfg`). The trace lasts as long
as the presses plus 3 s. Open it at [ui.perfetto.dev](https://ui.perfetto.dev) or read it with the scripts:

- `late_frames.py`: every frame SurfaceFlinger marks "App Deadline Missed", with how long after the input it
  started, how late it was shown, the main thread's phases (input, animation and recomposition, layout, draw
  recording) and the RenderThread's start and biggest parts.

  ```
  frame 29946682: deadline 19.3 ms after doFrame started, presented +14.1 ms late
    input to doFrame 8.7 ms
    main thread 21.2 ms {'animation': 15.5, 'Recomposer:recompose': 14.4, 'traversal': 5.7, ...}
    RenderThread from +20.8 ms for 7.2 ms: Drawing 6.2, flush commands 2.4, ...
  ```

- `slow_frames.py`: the slowest frames on the main thread and every section inside them, own time including
  children, averaged per frame. With [composition tracing](docs/compose-tracing.md) the sections name the
  composables that recomposed.

Trace the app compiled as users get it, not freshly installed:
`adb -s $TV shell cmd package compile -m speed-profile -f $PKG`.

### stress.sh

```bash
PROGRESS=1 measure/stress.sh examples/axon-scenarios.sh normal,cpu,ram,cpu+ram
```

Runs a scenarios file once per load phase: `normal`, `cpu` (four busy cores), `ram` (streaming apps opened, about
1.2 GB held) and `cpu+ram`. Before and after each phase it prints the available memory and the app's process; at
the end it searches the log for ANRs, crashes, and the app being killed. `PROGRESS=1` shows a progress window
(`progress.sh`) on the desktop.

A scenarios file defines a `scenarios` function that calls `measure <label> <keys> [gap]` for each situation,
and `STEPS`, the number of `measure` calls, for the progress window:

```bash
STEPS=2
scenarios() {
  measure row RRRRRRLLLLLL 350
  measure open-and-back CB 1500
}
```

Output, one line per situation: frames, janky frames, 50th, 90th and 99th percentile.

### walk.sh

```bash
measure/walk.sh examples/axon-walk.sh walk/
```

Starts full load (streaming apps, about 1.2 GB held, four busy cores; `WALK_LOAD=none` skips it), runs the steps
file's `steps` function, which presses keys and calls `shot <name>` for a screenshot into the folder, then stops
the load and reports whether the app's process survived and any crash or ANR. For checking every screen by eye
under memory pressure: missing images, empty lists, screens that didn't load.

### progress.sh

```bash
measure/progress.sh <log file> <total steps> [step pattern]
```

A zenity progress window for any long run that writes a log: counts lines matching the pattern (default
`frames/janky`), shows the latest `== <phase>` line, and closes on `== done` (until then it stays open, at most
at 99 %). When run as root for adb, start it as
the desktop user with `DISPLAY`, `WAYLAND_DISPLAY`, `XDG_RUNTIME_DIR` and `DBUS_SESSION_BUS_ADDRESS` set.

### leak_path.py

```bash
adb -s $TV shell am dumpheap $PKG /data/local/tmp/heap.hprof
adb -s $TV pull /data/local/tmp/heap.hprof
python3 measure/leak_path.py heap.hprof app.example.MainActivity
```

The shortest strong reference path from a GC root to every instance of a class in an Android heap dump (as
written, not converted with `hprof-conv`), without following weak or soft references. For an Activity it also
prints `mDestroyed` and `mFinished`: a destroyed Activity that's still strongly reachable is a leak, and the path
shows who holds it. Pure Python, no dependencies; a 50 MB dump takes about 5 s.

`am dumpheap` only works for a debuggable app (a debug build) on a normal TV; for a release build it fails with
"Process not debuggable" and leaves an empty file, which `leak_path.py` reports.

## Releases

Each release has its notes and test protocol in [`docs/releases`](docs/releases):
[1.0.0](docs/releases/v1.0.0.md) ([tests](docs/releases/v1.0.0-tests.md)).

## License

Copyright (c) 2026 Felix Beckmann. Released under the [MIT license](LICENSE).
