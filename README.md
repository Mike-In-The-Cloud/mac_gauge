# Gauge

Native macOS **menu bar** system monitor for Apple Silicon. CPU, GPU, memory, temperature, power, and fans next to the clock, with a popover for detail. Read-only, no root, no helper, no telemetry.

![Menu bar](gauge_screens/bar.png)

<p>
  <img src="gauge_screens/popover.png" alt="Popover" width="320">
  &nbsp;
  <img src="gauge_screens/settings.png" alt="Settings" width="320">
</p>

## What it does

**Menu bar**

- Segments for CPU, GPU, memory, temperature, power, and fans. Show, hide, and reorder each one in Settings.
- Icons or text style; update interval of 1, 2, or 5 seconds; Celsius or Fahrenheit.

**Popover**

- Thermal state badge (Nominal, Fair, Serious, Critical).
- Cards for CPU (per cluster: Super and Performance), memory (used, compressed, swap), GPU, power, and fans.
- Each card has a sparkline of the last 60 samples (1, 2, or 5 minutes, depending on the interval) with a hover readout and the peak value.
- Power card shows the flow, for example `Battery −6 W → Mac 6 W` or `Adapter 96 W → Mac 30 W → Battery +20 W`, plus CPU, GPU, Neural Engine, and memory rails. Battery watts are live, not the 60-second battery gauge value.
- Tap a card header to collapse it to its headline; the collapsed state is remembered.

**Other**

- Fanless Macs (for example MacBook Air): the Fans card and segment hide, and the Settings row reads "No fans on this Mac".
- Open at login (`SMAppService`), off until you turn it on.
- Pauses sampling across sleep and resumes on wake.

**Not in scope:** fan control, Mac App Store (the sandbox blocks the IOKit access Gauge needs), Intel Macs, widgets, alerts, or disk logging.

## How it works

One process, layered so a broken sensor never blanks the whole item:

```text
Menu bar / popover (SwiftUI)
        ↑ reads
  MetricsStore (@MainActor)
        ↑ Snapshot every interval
     Sampler (actor)
        ↑
  CPU / Memory / GPU / Power / Temperature / Fan / Thermal readers
        ↑
  Mach · IOKit · IOReport · AppleSMC
```

| Layer | Role |
| --- | --- |
| **UI** | `MenuBarExtra` label and popover; only renders the latest snapshot |
| **State** | `MetricsStore` holds current values and a 60-sample ring buffer for sparklines |
| **Sampler** | Background loop; pauses across sleep; stops polling fans after three empty reads |
| **Readers** | One per metric; a failure becomes `nil`, shown as a dash |
| **SMCBridge**, **IOReportBridge** | Small C targets so Swift stays clear of private struct layouts |

Metric sources (all user-level reads):

| Metric | Source |
| --- | --- |
| CPU % | `host_processor_info` tick deltas |
| Memory | `host_statistics64`: app + wired + compressed |
| GPU % | IOKit `IOAccelerator` → `Device Utilization %` |
| CPU, GPU, Neural Engine, memory, package watts | IOReport `AppleCLPC` energy counters, falling back to "Energy Model" |
| System, adapter, battery watts | SMC `PSTR`, `PDTR`, `B0AP` (battery falls back to `AppleSmartBattery`) |
| Temperatures | Hottest SMC `Tp*` (CPU), `Tg*` (GPU), `Tm*` (memory) sensor |
| Fans | SMC `FNum`, `F0Ac`, `F0Mn`, `F0Mx`, `F0Tg` |
| Thermal state | `ProcessInfo.thermalState` |

SMC and IOReport are undocumented. Gauge only reads them, never writes, but a macOS update can change keys or channels; re-run `gauge-probe` after updating.

## Build and run

**Requirements**

| | Requirement |
| --- | --- |
| Mac | Apple Silicon (M1 or later). Intel is not supported |
| macOS | 14 or later declared; only macOS 27.2.1 has been tested |
| Command Line Tools | Required at `/Library/Developer/CommandLineTools` (`xcode-select --install`); the build script and test command load macro plugins from there |
| Swift | 5.9 or later |
| Xcode | Optional; the build script uses its SwiftUI macro plugin when present |

Power rails (CPU, GPU, Neural Engine, memory, package) use AppleCLPC counters only on macOS 27 with the M1–M5 drivers listed in `GaugeCore/Sources/GaugeCore/Power/CLPCKeys.swift`. Elsewhere Gauge falls back to the IOReport "Energy Model" counters, which work before macOS 27 but stall on it. SMC power, temperature, and fan keys have only been probed on an M5 Pro; other models may show dashes until a `gauge-probe` dump confirms their keys.

```zsh
scripts/build-gauge-app.sh
```

This builds `GaugeCore` with SwiftPM, compiles the app into `build/Gauge.app`, signs it ad hoc, and opens it. `GAUGE_PROFILE=1 scripts/build-gauge-app.sh` adds the `get-task-allow` entitlement so Instruments and `leaks` can attach.

On macOS 26 and later, allow Gauge under **System Settings → Menu Bar** if it does not appear.

`Gauge.xcodeproj` (generated from `project.yml` with `xcodegen generate`) is in the repo but has not been verified yet; use the script.

## Testing

Tested on an M5 Pro MacBook Pro, macOS 27.2.1.

| Area | How | Result |
| --- | --- | --- |
| Unit tests | Swift Testing, `GaugeCore` (command below) | 121 tests pass |
| Accuracy | Gauge's `Sampler`, `macmon`, and `top` sampled together every 2 s for 30 s each at idle, CPU load (18× `yes`), and CPU + GPU load (Metal); Activity Monitor screenshots during GPU load | CPU % within ~1 point of `top`, `macmon`, and Activity Monitor; every power rail and system power within 0.05 W of `macmon`; GPU % tracks Activity Monitor's GPU History |
| Memory figure | Gauge against Activity Monitor's Memory tab | Equals App Memory + Wired + Compressed. Activity Monitor's "Memory Used" headline reads ~1.6 GB higher on macOS 27 |
| Temperatures | Against `macmon` | 1–4 °C higher by design: Gauge shows the hottest sensor, `macmon` the average |
| Energy | Activity Monitor Energy tab; `top -stats power` for 60 s | 12 hr Power 0.34; Energy Impact 0.48 with the popover closed, 1.8 open; not preventing sleep |
| Soak (26 h) | Build left running 26 h through normal use; `scripts/measure-gauge.sh` and `leaks` | 0 leaks; 43.2 MB footprint (44.3 MB peak); 0.05% CPU; 122 sleep/wake cycles |
| Soak (week) | Final build (`6a65b70`) left running 8 days through normal use, including one restart; crash reports, `ps`, and `footprint` | No crashes; relaunched at login after the restart; 29 MB footprint (31 MB peak); 0.15% CPU |
| Popover memory | `vmmap` and Instruments with `GAUGE_PROFILE=1` | Swift Charts allocated ~85 MB of GPU memory; replaced with `Path` sparklines |
| Power flow | Unplugged, low-wattage, and high-wattage adapters | Battery watts update every sample from SMC `B0AP` |
| Fans | 2-minute CPU + GPU stress test | Fans spin up and the card reports RPM |
| Fanless Macs | Simulated in `FanReaderTests` and `SamplerTests`; Settings screenshot | Card and segment hide; Settings row disabled |

Run the unit tests (the plugin flag is needed with the Command Line Tools):

```zsh
cd GaugeCore
swift test -Xswiftc -load-plugin-library \
  -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib
```

Measure the running app:

```zsh
scripts/measure-gauge.sh [minutes] [seconds between samples]
```

## Targets and status

- Stay light: under **0.5% CPU** and about **43 MB** for the app itself.
- **Done when** it has run a week of normal use with no crash, no visible energy impact, and figures within a few percent of Activity Monitor and `macmon`.
  - Accuracy: done.
  - Energy: done.
  - Week-long soak: done.

## Repo layout

| Path | Role |
| --- | --- |
| `Gauge/` | SwiftUI menu bar app (`LSUIElement`, App Sandbox **off**) |
| `GaugeCore/` | Swift package: readers, sampler, settings, `SMCBridge`, `IOReportBridge`, `gauge-probe` CLI |
| `scripts/` | App build, profiling entitlements, resource measurement |
| `Fixtures/` | Saved probe dumps per Mac model and macOS version |
| `.github/` | CI workflow, Dependabot, code owners |
| `gauge_screens/` | README screenshots |
| `Gauge.xcodeproj`, `project.yml` | Xcode project and its XcodeGen source (unverified) |

## Probe hardware first

Confirm SMC, IOReport, and GPU keys on a Mac before depending on the UI:

```zsh
cd GaugeCore
swift run gauge-probe
```

`swift run gauge-probe --fixture ../Fixtures` also saves the output as `Fixtures/<model>-<macOS version>.txt`, for example `Mac17,8-Version-27.2.1-(Build-26B131).txt`. Files are named by model identifier, never by the Mac's name.

## Security

See [SECURITY.md](SECURITY.md) for how to report a vulnerability and what Gauge does and does not access.

## License

MIT; see [LICENSE](LICENSE). The AppleCLPC report keys come from [macmon](https://github.com/vladkens/macmon) (MIT); see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
