# HTA test of 2026-12-10 (09:40 to 10:00): what Elastic detected

Window: 09:40 to 10:00 Amsterdam time (08:40 to 09:00 UTC) on 2026-12-10.
All times below are Amsterdam time. Read from the Elastic project and from
`hy-w11` itself at about 10:03. It follows the runs of 2026-12-09
([first run](../2026-12-09-hta/README.md), [Qwen4 run](../2026-12-09-hta-qwen4/README.md)); the hours in between
are not covered in this repository.

This page lists which rules fired, and on what, for one opening of an HTA.
It does not describe the HTA itself, and it holds nothing from `hy-atk`'s
side. The lab is described in [docs/03-lab.md](../../docs/03-lab.md).

## In short

- `mshta.exe` was started once on `hy-w11`, by `labadmin`: `C:\hylab\c2.hta`,
  opened from Explorer at 09:47:06. It ran for 24 seconds.
- Elastic recorded connections from `mshta.exe` to `hy-atk` on port 8090 and
  one child process, `cmd.exe /c dir`. There was no PowerShell.
- **Microsoft Defender logged no detection** for the run.
- **Elastic's endpoint behaviour rules raised no alert** for the run.
- **Three detection rules alerted:** 14 alerts in all, 5 high and 9 medium.
  Both high rules fired on the one `cmd.exe /c dir`. The medium rule fired
  on `mshta.exe` making connections.
- `hy-dc1` was off during the run, and `hy-w11` uses it for DNS. The logs
  stayed on `hy-w11` until `hy-dc1` was started, and the alerts were raised
  between 09:54 and 10:01, seven to fourteen minutes after the run.
- 4 more alerts in the window come from the log check at 09:49, not from the
  HTA (see "Alerts not counted above").

## What was run

| Time | What | What Elastic recorded |
|---|---|---|
| 09:42:56 | `hy-w11` boots | `hy-dc1` is off; the Elastic Agent cannot resolve the project's addresses |
| 09:47:06 | `labadmin` opens `C:\hylab\c2.hta` from Explorer | `mshta.exe` (the 32-bit one in `SysWOW64`, process ID 3296) starts |
| 09:47:07 to 09:47:29 | | Sysmon: 13 connections from `mshta.exe` to `10.77.0.30:8090`, about 1.5 seconds apart. The Elastic endpoint sensor: one, the first |
| 09:47:15 | | `mshta.exe` starts `cmd.exe /c dir` (process ID 2104), which ends with exit code 0 |
| 09:47:30 | | `mshta.exe` ends with exit code 0 |
| 09:54 to 10:00 | `hy-dc1` is back | The held logs of `hy-w11` arrive in Elastic |

All three log sources (the Elastic endpoint sensor, Sysmon, the Security log) recorded
both process starts.

## Which rules fired

All three are Elastic's detection rules. A rule that reads
process starts alerts once per log source that it reads.

| Rule | Rule ID, version | Severity | Alerts | Fired on | Why |
|---|---|---|---|---|---|
| Suspicious Microsoft HTML Application Child Process | `48e60a73-08e8-42aa-8f51-4ed92c64dbea`, 8 | high | 3 | the start of `cmd.exe` | Its parent is `mshta.exe` and `cmd.exe` is on the rule's list of child processes |
| Command and Scripting Interpreter via Windows Scripts | `2d62889e-e758-4c5e-b57e-c735914ee32a`, 213 | high | 2 | the start of `cmd.exe` | `cmd.exe` with a command line, started by `mshta.exe` |
| Mshta Making Network Connections | `c2d90150-0133-451c-a783-533e736c12d7`, 215 | medium | 9 | `mshta.exe` 3296 | A start of `mshta.exe` followed within 10 minutes by a network event of the same process |

- "Suspicious Microsoft HTML Application Child Process" alerted on all three
  log sources. "Command and Scripting Interpreter via Windows Scripts" does
  not read the Elastic endpoint sensor's events, so it alerted on two.
- "Mshta Making Network Connections" matched three times, twice on Sysmon's
  events and once on the Elastic endpoint sensor's. Each match gives three alerts: the
  two events and one that sums them up.

## Which rules did not fire

| Rule | Kind | Why not |
|---|---|---|
| Script Execution via Microsoft HTML Application (`f0630213-c4c4-4898-9514-746395eb9962`, 1.0.38) | Elastic behaviour rule | The command line is `mshta.exe "C:\hylab\c2.hta"` plus the two IDs Explorer adds. It holds no URL and no inline script, the file is not under a `Downloads` folder or an archive's temp folder, and it was not opened from a drive's root |
| Script Execution via Microsoft HTML Application (`181f6b23-3799-445e-9589-0018328a9e46`, 214) | detection rule | The same conditions, none met |
| Every other Elastic behaviour rule | Elastic behaviour rule | No alert. The Elastic endpoint sensor's events for the run did arrive (process starts and ends, one connection, library loads, registry changes), so it was watching |
| Own rule "HTML Application Started From a User Folder" | detection rule | `C:\hylab\` is not under `\Users\`, `\ProgramData\` or `\Windows\Temp\` |
| Own rule "Script Host Starts a System Tool" | detection rule | `cmd.exe /c dir` holds none of the tool names the rule lists |

What this shows:

- **The folder decided two rules.** Earlier openings from a `Downloads`
  folder met both HTA rules on the start of `mshta.exe`. From `C:\hylab\`
  neither had anything to match.
- **The child process is what was caught.** With no `cmd.exe` child, only
  the medium "Mshta Making Network Connections" would have alerted.
- **Only Elastic's detection rules alerted**, and they read the logs in
  Elastic. With `hy-dc1` off they had nothing to read until the logs came
  in.

## Microsoft Defender

Its operational log is not shipped to Elastic, so it was read on `hy-w11`
itself at 09:49.

- Real-time protection and behaviour monitoring were on, there are no
  exclusions, and the signatures were 11 days old.
- The log holds no detection event since the boot at 09:42:56. Its events
  since then are of other kinds (IDs 1152, 2001 and 5007).

## Alerts not counted above

- **4 alerts from the log check.** At 09:49 the logs on `hy-w11` were read
  with a script over WinRM. That raised 3 "Incoming Execution via WinRM
  Remote Shell" (medium) and 1 "Long Base64 Encoded Command via Scripting
  Interpreter" (high).
- **15 alerts for an earlier run.** The held logs also brought in a run of
  2026-12-10 at 00:19 (`mshta.exe` with a URL, then PowerShell): 7 Elastic
  behaviour alerts and 8 detection-rule alerts. They were raised in
  this window but belong to that run.
- No correlation rule had alerted by 10:03.

## How this was read

- Alerts: the index `.alerts-security.alerts-default`. Because the logs came
  in late, an alert was tied to the run through its process (`mshta.exe`
  3296 or `cmd.exe` 2104), not through the time it was raised.
- The run: process starts of `mshta.exe` in `logs-*-hylab`
  (`endpoint.events.process`), checked against Sysmon and the Security log:
  all three hold the same one. Before the logs arrived, the same was read
  from Sysmon's log on `hy-w11` directly.
- Connections: Sysmon's event 3 and `endpoint.events.network`, destination
  `10.77.0.30`.
- The rule texts: the detection rules as installed in the Elastic project;
  the Elastic behaviour rule from Elastic's published `protections-artifacts`
  repository, at the ID and version seen on earlier alerts.

Next run: [10:00 to 10:20](../2026-12-10-hta-1000/README.md) · Earlier runs: [9 Dec, 13:00 to 15:30](../2026-12-09-hta/README.md), [9 Dec, Qwen4 run](../2026-12-09-hta-qwen4/README.md) · Lab: [docs/03-lab.md](../../docs/03-lab.md) · Data: [rules-fired.csv](rules-fired.csv), [rules-not-fired.csv](rules-not-fired.csv)
