# Gauge

Native macOS **menu bar** system monitor for Apple Silicon. Shows CPU %, RAM used, GPU %, and fan RPM next to the battery icon — four numbers, nothing else. Working title for a personal replacement for iStat Menus on an M5 Pro MacBook Pro.

## Why

- Learn Swift concurrency, SwiftUI, Mach, IOKit, and Apple Silicon telemetry (also useful for Metal / ML work).
- Exact display format you choose; no third-party privileged helper, auto-updater, or telemetry on a work machine.

## Goals

- Menu bar label updated every **2 seconds**: CPU, RAM, GPU, fan RPM.
- Click → popover with per-cluster CPU, memory pressure, sparklines, fan detail.
- Stay light: under **0.5% CPU** and **40 MB** RAM for the app itself.
- **Read-only**, no root, no privileged helper, no kernel extension.
- Optional launch at login; survive sleep/wake.

**Not in scope:** fan control, Mac App Store (sandbox blocks needed IOKit access), Intel Macs, widgets, alerts, or disk logging.

**Done when** it has run a week of normal use with no crash, no visible Energy impact, and figures within a few percent of Activity Monitor / `macmon`.

## How it works

One process, layered so a broken sensor never blanks the whole item:

```text
Menu bar / popover (SwiftUI)
        ↑ reads
  MetricsStore (@MainActor)
        ↑ Snapshot every 2s
     Sampler (actor)
        ↑
  CPU / Memory / GPU / Fan readers
        ↑
  Mach · IOKit · AppleSMC
```

| Layer | Role |
| --- | --- |
| **UI** | `MenuBarExtra` label + popover; only renders the latest snapshot |
| **State** | `MetricsStore` holds current values and a short ring buffer for sparklines |
| **Sampler** | Background loop every 2 s; pauses across sleep |
| **Readers** | One protocol per metric; failures become `nil` → dash in the label |
| **SMCBridge** | Small C target for AppleSMC fan keys (Swift stays clear of struct layout) |

Metrics sources (all user-level reads):

| Metric | Source |
| --- | --- |
| CPU % | `host_processor_info` |
| RAM | `host_statistics64` + physical memory |
| GPU % | IOKit `IOAccelerator` → `PerformanceStatistics` |
| Fan RPM | IOKit `AppleSMC` via `SMCBridge` |

## Repo layout

| Path | Role |
| --- | --- |
| `Gauge/` | SwiftUI menu bar app (`LSUIElement`, App Sandbox **off**) |
| `GaugeCore/` | Local Swift package: readers, sampler, `SMCBridge`, `gauge-probe` CLI |
| `Fixtures/` | Saved probe dumps per machine (after macOS updates) |
| `Gauge.xcodeproj` | Xcode project; links local `GaugeCore` |
| `project.yml` | XcodeGen source — regenerate with `xcodegen generate` |

Detailed design notes live locally under `docs/` (not tracked in git).

## Build & run

**Requirements:** macOS 14+, Xcode, Apple Silicon Mac.

1. Open `Gauge.xcodeproj`, select the **Gauge** scheme, Run.
2. Signing: Sign to Run Locally (or your personal team). Hardened Runtime on; App Sandbox must stay off.
3. On macOS 26+: allow the item under **System Settings → Menu Bar**.

Launch at login is a toggle in the popover (`SMAppService.mainApp`) — never registered automatically.

## Probe hardware first

Confirm fan/GPU keys on this Mac before depending on the UI:

```zsh
cd GaugeCore
swift run gauge-probe
```

Save useful output under `Fixtures/`.
