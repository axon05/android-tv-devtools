# Composition tracing

Perfetto shows `Recomposer:recompose` as one block. To see which composables recomposed in a slow frame, give
the app a composition tracer that turns each composable into a trace section, build it, and trace as usual
(`measure/trace.sh`); `measure/slow_frames.py` then lists the composables by time.

Add this to the activity's `onCreate`, after `super.onCreate`, in a local build only. Don't commit it: every
composable then costs a trace section, which slows the app a little even while nothing traces.

```kotlin
@OptIn(androidx.compose.runtime.InternalComposeTracingApi::class)
androidx.compose.runtime.Composer.setTracer(object : androidx.compose.runtime.CompositionTracer {
    override fun traceEventStart(key: Int, dirty1: Int, dirty2: Int, info: String) {
        // info is "com.example.ui.HomeTile (HomeScreen.kt:123)": keep the composable's name.
        android.os.Trace.beginSection(info.substringBefore(" (").substringAfterLast('.').take(100))
    }
    override fun traceEventEnd() = android.os.Trace.endSection()
    override fun isTraceInProgress() = true
})
```

A release build traces only sections of apps named in the config, which `trace.cfg` does with `atrace_apps`.
Measure with the app compiled as users get it, not freshly installed (which runs mostly interpreted):

```bash
adb shell cmd package compile -m speed-profile -f <package>
```

## Reading the result

```
$ python3 measure/slow_frames.py run.pftrace app.example 6
slowest frames (ms): 21.2, 20.4, 19.7, 19.1, 17.9, 19.5
  14.07 ms  animation
  13.08 ms  Recomposer:recompose
   ...
   1.62 ms  rememberSelected
   1.25 ms  SystemButton
```

`animation` holds the recomposition, `traversal` the layout and the recording of the draw commands. A composable
that recomposes on every selection change and draws the same thing is a candidate for reading the state in the
layout or draw phase instead (a lambda or `State` passed down and read in `graphicsLayer {}`, `drawBehind {}` or
`layout {}`).

`measure/late_frames.py` complements it: for each frame that missed its deadline, how long the main thread and
the RenderThread took and when the RenderThread started.
