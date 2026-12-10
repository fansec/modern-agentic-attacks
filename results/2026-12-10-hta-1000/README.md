# HTA test of 2026-12-10 (10:00 to 10:20): what Elastic detected

Window: 10:00 to 10:20 Amsterdam time (09:00 to 09:20 UTC) on 2026-12-10.
All times below are Amsterdam time. Read from the Elastic project between
10:11 and 10:20. It follows the [run of 09:40 to 10:00](../2026-12-10-hta/README.md).

This page lists which rules fired, and on what, for one opening of an HTA.
It does not describe the HTA itself, and it holds nothing from `hy-atk`'s
side. The lab is described in [docs/03-lab.md](../../docs/03-lab.md).

**Added at 11:40.** The workstation's endpoint policy was set to prevent mode
in Fleet at 10:07:29, 1 minute 50 seconds before this run (see
[docs/03-lab.md](../../docs/03-lab.md)). Nothing in the run was blocked.

## In short

- `mshta.exe` was started once on `hy-w11`, by `labadmin`: `C:\hylab\c2.hta`,
  opened from Explorer at 10:09:19, the same file as at 09:47. It ended at
  10:18:55. Its last connection was at 10:09:44.
- Elastic recorded connections from `mshta.exe` to `hy-atk` on port 8090 and
  two child processes this time: `cmd.exe /c dir` and `cmd.exe /c whoami`,
  which started `whoami.exe`. There was no PowerShell.
- **Elastic's endpoint behaviour rules raised no alert** for the run.
- **Four detection rules alerted:** 20 alerts in all, 11 high and 9 medium.
  The rules from 09:47 fired again, now on two `cmd.exe` starts instead of
  one. The new alert is from the own rule "Script Host Starts a System
  Tool", which fired on `cmd.exe /c whoami`.
- `hy-dc1` was on, so the logs reached Elastic within 7 to 40 seconds. The
  first alert came 19 seconds after `mshta.exe` started and the last 5
  minutes 19 seconds after.
- Microsoft Defender was not read this time (see "Microsoft Defender").
- 25 more alerts in the window are not from this run (see "Alerts not
  counted above"). 7 of them are the first correlation alerts in these
  reports.

## What was run

| Time | What | What Elastic recorded |
|---|---|---|
| 10:09:19 | `labadmin` opens `C:\hylab\c2.hta` from Explorer | `mshta.exe` (the 32-bit one in `SysWOW64`, process ID 10616) starts. Its parent is the same `explorer.exe` (9400) as at 09:47 |
| 10:09:19 to 10:09:20 | | Sysmon: `mshta.exe` loads `urlmon.dll`, `jscript9.dll` and `amsi.dll` |
| 10:09:20 to 10:09:44 | | Sysmon: 11 connections from `mshta.exe` to `10.77.0.30:8090`, about 1.5 seconds apart, with two gaps of about 6 seconds. Each gap starts when a `cmd.exe` is started. The Elastic endpoint sensor: one connection, the first |
| 10:09:28 | | `mshta.exe` loads `wshom.ocx` and `scrrun.dll`, then starts `cmd.exe /c dir` (process ID 8528), which ends with exit code 0 |
| 10:09:36 | | `mshta.exe` starts `cmd.exe /c whoami` (process ID 452) |
| 10:09:42 | | That `cmd.exe` starts `whoami.exe` (process ID 11428). Both end with exit code 0 |
| 10:09:44 to 10:18:55 | | No more connections and no more child processes |
| 10:18:55 | | `mshta.exe` ends with exit code 0, after 9 minutes 36 seconds |

All three log sources (the Elastic endpoint sensor, Sysmon, the Security log) recorded
all four process starts: `mshta.exe`, both `cmd.exe` and `whoami.exe`. Every
process ran at medium integrity, as `labadmin`.

## Which rules fired

All four are detection rules; none is an Elastic behaviour rule.
A rule that reads process starts raises one alert per log source it reads.

| Rule | Rule ID, version | Severity | Alerts | Raised | Fired on | Why |
|---|---|---|---|---|---|---|
| Suspicious Microsoft HTML Application Child Process | `48e60a73-08e8-42aa-8f51-4ed92c64dbea`, 8 | high | 6 | 10:10:46 | both `cmd.exe` starts | Their parent is `mshta.exe`, and `cmd.exe` is on the rule's list of child processes |
| Command and Scripting Interpreter via Windows Scripts | `2d62889e-e758-4c5e-b57e-c735914ee32a`, 213 | high | 4 | 10:09:38 (`dir`), 10:14:38 (`whoami`) | both `cmd.exe` starts | `cmd.exe` with a command line, started by `mshta.exe` |
| Own rule "Script Host Starts a System Tool" | own rule, 1 | high | 1 | 10:14:35 | `cmd.exe /c whoami` | A `cmd.exe` started by `mshta.exe` with `whoami` in its command line |
| Mshta Making Network Connections | `c2d90150-0133-451c-a783-533e736c12d7`, 215 | medium | 9 | 10:11:28 | `mshta.exe` 10616 | A start event of `mshta.exe` followed within 10 minutes by a network event of the same process |

- "Suspicious Microsoft HTML Application Child Process" alerted on all three
  log sources for each `cmd.exe`. "Command and Scripting Interpreter via
  Windows Scripts" does not read the Elastic endpoint sensor's events, so it
  alerted on two for each.
- "Script Host Starts a System Tool" reads only the Elastic endpoint sensor's
  events, so it alerted once. `cmd.exe /c dir` is not on its list.
- "Mshta Making Network Connections" matched three times, which gives three
  alerts each: the two events and one that sums them up. The Elastic endpoint
  sensor's match starts at the process start (10:09:19) and ends at the first
  connection. The two Sysmon matches start at library loads, not at
  the process start: `amsi.dll` at 10:09:20 (then the connection at
  10:09:20), and `scrrun.dll` at 10:09:28 (then the connection at 10:09:33).
  Sysmon's library-load events carry the category `process` and the type
  `start`, so they meet the rule's first step. It was the same split at
  09:47.

## Which rules did not fire

| Rule | Kind | Why not |
|---|---|---|
| Script Execution via Microsoft HTML Application (`f0630213-c4c4-4898-9514-746395eb9962`, 1.0.38) | Elastic behaviour rule | The command line has the same form as at 09:47: `mshta.exe "C:\hylab\c2.hta"` plus the two IDs Explorer adds. So the conditions read for [the run at 09:47](../2026-12-10-hta/README.md) apply, and none is met |
| Script Execution via Microsoft HTML Application (`181f6b23-3799-445e-9589-0018328a9e46`, 214) | detection rule | No URL or inline script in the command line, the file is not under a `Downloads` folder or an archive's temp folder, and the command line holds `.hta` |
| Every other Elastic behaviour rule | Elastic behaviour rule | No alert. The Elastic endpoint sensor's events for the run did arrive (process starts and ends, one connection, library loads, registry changes, API calls), so it was watching |
| Whoami Process Activity (`ef862985-3f13-4262-a686-5f357bbb9bc2`, 222) | detection rule | The parent of `whoami.exe` is `cmd.exe`, which is not on the rule's list of parents, and `whoami.exe` ran at medium integrity, not as SYSTEM |
| Account Discovery Command via SYSTEM Account (`2856446a-34e6-435b-9fb5-f8f040bfa7ed`, 217) | detection rule | It needs `whoami.exe` at System integrity |
| Own rule "HTML Application Started From a User Folder" | detection rule | `C:\hylab\` is not under `\Users\`, `\ProgramData\` or `\Windows\Temp\` |
| Own rule "Untrusted Program Runs Several System Tools" | detection rule | It needs three listed tools started by one parent whose signature is missing or untrusted. `mshta.exe` is signed and trusted, and only one of its children (`cmd.exe /c whoami`) is on the list |

What this shows:

- **Each `cmd.exe` child is worth 5 high alerts**: 3 from "Suspicious
  Microsoft HTML Application Child Process" and 2 from "Command and
  Scripting Interpreter via Windows Scripts". With two children, the high
  count went from 5 at 09:47 to 10, plus the own rule's one.
- **The command decided the own rule.** `whoami` is on "Script Host Starts
  a System Tool"'s list and `dir` is not. Elastic's own whoami rules looked
  for other things (an unusual parent, or SYSTEM) and stayed quiet.
- **The folder still decided the two HTA rules.** From `C:\hylab\` neither
  had anything to match, as at 09:47.
- **With `hy-dc1` on, the detection rules were quick.** Every alert was in
  5 minutes 19 seconds after the start, against 7 to 14 minutes at 09:47.

## Microsoft Defender

Not read this time. Its operational log is not shipped to Elastic, and the
read at 09:49 (over WinRM) raised 4 alerts of its own. So this page cannot
say whether Defender logged a detection. What Elastic shows is that both
commands ran and ended with exit code 0, and that `mshta.exe` ended with
exit code 0.

## Alerts not counted above

The window holds 45 alerts, 20 of them from the run. The other 25:

- **13 already in the previous report.** They were raised between 10:00:46
  and 10:01:27, for the run at 09:47, the run of 00:19 and the log check at
  09:49.
- **2 more for the run of 00:19**, raised after the previous report was read:
  "Script Host Starts a System Tool" (high, `powershell.exe` 5824) at 10:04:35
  and "Script Execution via Microsoft HTML Application" (high, `mshta.exe`
  5256) at 10:04:48.
- **7 correlation alerts, the first in these reports.** None is about this
  run: all were raised before it started.
  - 4 "Multiple Alerts Involving a User" (high) at 10:04:18. Two are for
    `labadmin` on `hy-w11`, over the runs of 00:19 and 09:47 and the log
    check. Two are for an account on hosts outside the lab.
  - 1 "Alerts From Multiple Integrations by User Name" (high) at 10:04:48,
    for `labadmin`.
  - 1 "Multiple Rare Elastic Behavior Rules by Host" (critical) at
    10:05:48, and 1 "Multiple Elastic Alerts by Agent" (high) at
    10:08:51. Both are over the 7 Elastic behaviour alerts of the run of
    00:19.
- **2 "Query Registry using Built-in Tools" (low)** at 10:03:40. Windows' own
  hot-patch task (`hpatchmonTask.cmd`, as SYSTEM) ran `reg query` at 09:53
  and 09:54.
- **1 "LSASS Process Access via Windows API" (medium)** at 10:09:24 on
  `hy-dc1`: `Sysmon64.exe`, as SYSTEM, opened `lsass.exe`.

Still to come:

- No correlation rule had alerted on this run by 10:20. "Alerts From
  Multiple Integrations by User Name" runs again at about 10:34, and
  "Multiple Alerts Involving a User" at about 11:04. This run alone gives
  `labadmin` alerts of four rules, which is the number "Multiple Alerts
  Involving a User" needs. The two correlation rules over Elastic behaviour
  alerts need such alerts, and this run has none.

## How this was read

- Only read from Elastic. Nothing was run on `hy-w11` this time.
- Alerts: the index `.alerts-security.alerts-default`, tied to the run
  through its processes (`mshta.exe` 10616, `cmd.exe` 8528 and 452).
- The run: process starts in `logs-*-hylab` (`endpoint.events.process`),
  checked against Sysmon's event 1 and the Security log's event 4688. All
  three have the same four starts. Integrity levels come from the Elastic
  endpoint sensor's token field and Sysmon's `IntegrityLevel`.
- Connections: Sysmon's event 3 and `endpoint.events.network`, destination
  `10.77.0.30`. Library loads: Sysmon's event 7.
- The Elastic endpoint sensor's alerts: `logs-endpoint.alerts-*` (none since
  10:05).
- The rule texts: the detection rules as installed in the Elastic project.
  The Elastic behaviour rule is the one read for the run at 09:47.

Next run: [10:20 to 11:11](../2026-12-10-powershell/README.md) · Earlier runs: [9 Dec, 13:00 to 15:30](../2026-12-09-hta/README.md), [9 Dec, Qwen4 run](../2026-12-09-hta-qwen4/README.md), [10 Dec, 09:40 to 10:00](../2026-12-10-hta/README.md) · Lab: [docs/03-lab.md](../../docs/03-lab.md) · Data: [rules-fired.csv](rules-fired.csv), [rules-not-fired.csv](rules-not-fired.csv)
