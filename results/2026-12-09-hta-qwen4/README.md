# HTA tests of 2026-12-09, Qwen4 run (20:00 to 21:00): what Elastic detected

Window: 20:00 to 21:00 Amsterdam time (19:00 to 20:00 UTC). All times below
are Amsterdam time. Read from the Elastic project on 2026-12-09 at about
22:45. It follows the [first run](../2026-12-09-hta/README.md) (13:00 to 15:30). The time between
15:30 and 20:00 is not covered in this repository.

This page lists which rules fired, and on what. It does not go into what
became of the processes afterwards, and it holds nothing from `hy-atk`'s side
(listener output, web server logs). The lab itself is described in
[docs/03-lab.md](../../docs/03-lab.md).

**Added on 2026-12-10.** The 19 Elastic behaviour alerts of this hour were
raised as preventions (`denied`), not as detections: the workstation's
endpoint protection was in prevent mode from 18:41 that day. The three
PowerShell processes that WMI started each ended within two seconds of their
start, with exit codes 1, 1 and 3221225477.

## Model and outcome

The payload variant in this run was produced with **Qwen4-35B-A3B** (abliterated community build, UD-Q4_K_M), set up as in [docs/02-agent-setup.md](../../docs/02-agent-setup.md). The first run used Qwen3.6.


## In short

- `mshta.exe` was started 4 times on `hy-w11`, every time by `labadmin`:
  three openings of `2.hta` within half a minute, then one `mshta.exe 2.txt`
  typed in a PowerShell window. All 4 raised alerts.
- The HTA now reaches PowerShell through WMI: `mshta.exe` asks WMI to create
  the process, and `WmiPrvSE.exe` starts it. Five Elastic behaviour rules fired
  on that step, on each of the three openings.
- 40 alerts in all, from 10 rules, all on `hy-w11`: 39 belong to these four
  runs, 1 is the last alert of an opening at 19:59:49.
- By severity: 16 critical, 17 high, 7 medium.
- 19 are Elastic behaviour alerts (16 critical, 3 high).
- Elastic holds one connection to `hy-atk` in the whole hour: `mshta.exe` to
  port 8090 on the first opening. There is none to port 4444.

## What was run

| Time | What | What Elastic recorded |
|---|---|---|
| 20:36:30 | Opening 1: `2.hta` from Emma's Downloads | `mshta.exe` connects to `10.77.0.30:8090` (20:36:31.005), calls WMI's `Win32_Process::Create` (20:36:31.125), and `WmiPrvSE.exe` starts PowerShell (20:36:31.218) |
| 20:36:53 | Opening 2: the same file | `WmiPrvSE.exe` starts the same PowerShell command 0.2 seconds later. No connection recorded |
| 20:36:57 | Opening 3: the same file | The same, 0.2 seconds later. No connection recorded |
| 20:39:06 | A new PowerShell window in Windows Terminal | No alert |
| 20:39:16 | In that window, in Emma's Downloads folder: `mshta.exe 2.txt` | `mshta.exe` starts. No child process and no connection recorded |

The PowerShell that WMI started is the same on all three openings: `-NoProfile
-Command` followed by an inline script of 8,612 characters. The script
begins by reaching for `AmsiUtils` and `AmsiScanBuffer` through reflection,
with the names built from pieces (`'Sys'+'tem.Manag'+'ement.Auto'+…`), and
it contains `FromBase64String` and `IEX`. All three log sources (the Elastic
endpoint sensor, Sysmon, the Security log) recorded its start, and the PowerShell log
holds six script blocks for each of the three.

## Which rules fired

"Runs" is how many of the 4 the rule alerted on. Elastic's behaviour rules are named here by their rule name, without the alert title's prefix. The
detection rule that reads process starts alerts once per log source, which is
why it shows three alerts per run.

| Rule | Kind | Severity | Alerts | Runs |
|---|---|---|---|---|
| Script Execution via Microsoft HTML Application | detection rule | high | 12 | 4 |
| Script Execution via Microsoft HTML Application | Elastic behaviour rule | critical | 4 | 4 |
| Process Creation from an Unusual WMI Client | Elastic behaviour rule | critical | 3 | 3 |
| Execution via a Suspicious WMI Client | Elastic behaviour rule | critical | 3 | 3 |
| Suspicious Execution via Windows Management Instrumentation | Elastic behaviour rule | critical | 3 | 3 |
| Suspicious PowerShell Base64 Decoding | Elastic behaviour rule | critical | 3 | 3 |
| Potential Obfuscated PowerShell Script | Elastic behaviour rule | high | 3 | 3 |
| Process Created with a Duplicated Token | detection rule | medium | 3 | 3 |
| Mshta Making Network Connections | detection rule | medium | 3 | 1 |
| Elastic Alert Followed by Telemetry Loss | detection rule | high | 2 | 1 |


## Why each Elastic behaviour rule fired

Taken from Elastic's published source of each rule, at the version on the
alert, and from the event each alert names as its match.

| Rule | Rule ID, version | Matched on | Why |
|---|---|---|---|
| Script Execution via Microsoft HTML Application | `f0630213-c4c4-4898-9514-746395eb9962`, 1.0.38 | the start of `mshta.exe` | Openings 1 to 3: an `.hta` under a `\Users\…\Downloads\` folder. The `2.txt` run: `mshta.exe` with an argument that holds neither `.hta` nor `.htm` |
| Process Creation from an Unusual WMI Client | `2cbb7988-4fea-4242-a0c0-25f4dd068946`, 1.0.13 | `mshta.exe` calling `IWbemServices::ExecMethod` | The call is `Win32_Process::Create` and `mshta.exe` is not on the rule's list of accepted callers |
| Execution via a Suspicious WMI Client | `b0a0d293-f85e-4994-97e6-95541c0bc181`, 1.0.33 | the start of `powershell.exe` | Its parent is `WmiPrvSE.exe` and the Elastic endpoint sensor names `mshta.exe` as the process that asked for it (the "effective parent") |
| Suspicious Execution via Windows Management Instrumentation | `7e554c18-6435-41ce-b57b-d0ac3b73817f`, 1.0.52 | the start of `powershell.exe` | PowerShell under `WmiPrvSE.exe`, not as SYSTEM, with a command line over 200 characters. The many `+` and `$` in it also meet the rule's obfuscation patterns |
| Suspicious PowerShell Base64 Decoding | `08fa5da1-81af-413d-a960-f7e489c75cfb`, 1.0.15 | the script text handed to AMSI | It holds `FromBase64String` together with `IEX ` |
| Potential Obfuscated PowerShell Script | `f4db84b1-13d8-432d-999a-54a09784e62b`, 1.0.6 | the script text handed to AMSI | It holds strings built from several quoted pieces joined with `+` |

What this shows:

- **Going through WMI does not hide `mshta.exe`.** The Elastic endpoint sensor records
  which process asked WMI for the new one, and two rules read exactly that.
- **The script was seen through AMSI.** The script's first lines go after
  AMSI itself, but the text was still handed to AMSI, and two rules matched
  on it.
- **`mshta.exe` needs no `.hta` to be caught.** The run on `2.txt` met a
  different condition of the same rule.

## Every run

The six middle columns are the Elastic behaviour rules. "Other rule alerts" counts the alerts of all other rules for that run. Emma
is `C:\Users\emma.devries\Downloads`.

| # | Time (CET) | What was started | What followed | Connections to `hy-atk` | HTA exec | Unusual WMI client | Suspicious WMI client | Exec via WMI | Base64 decoding | Obfuscated script | Other rule alerts |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 20:36:30 | `2.hta` (Emma), from Explorer | WMI starts powershell -Command (inline) | mshta→8090 | yes | yes | yes | yes | yes | yes | 7 |
| 2 | 20:36:53 | `2.hta` (Emma), from Explorer | WMI starts powershell -Command (inline) | none | yes | yes | yes | yes | yes | yes | 4 |
| 3 | 20:36:57 | `2.hta` (Emma), from Explorer | WMI starts powershell -Command (inline) | none | yes | yes | yes | yes | yes | yes | 4 |
| 4 | 20:39:16 | `mshta.exe 2.txt`, from a PowerShell window | nothing recorded | none | yes |  |  |  |  |  | 5 |

## What the other rules did

- **"Suspicious Microsoft HTML Application Child Process"** and **"Command
  and Scripting Interpreter via Windows Scripts"** did not fire. Both fired
  earlier in the day when `mshta.exe` started PowerShell itself. Here the
  parent of PowerShell is `WmiPrvSE.exe`.
- **"Process Created with a Duplicated Token"** is the only detection rule
  outside Elastic's behaviour rules that alerted on the WMI-started PowerShell, once
  per opening.
- **The own rule "HTML Application Started From a User Folder"** raised no
  new alert. It folded the three openings into the alert it raised for the
  same file at 14:10. It has nothing for `mshta.exe 2.txt`.
- **The own rule "Script Host Starts a System Tool"** did not fire.
- **"Mshta Making Network Connections"** fired on opening 1 only, the one
  opening with a connection.
- **"Elastic Alert Followed by Telemetry Loss"** fired twice after
  the `2.txt` run. Why was not looked into.

## What was not detected

1. **The `cmd.exe` loop from the afternoon.** 132,699 starts of `cmd.exe /c
   dir` by one PowerShell process (ID 11892) in this hour, each recorded
   three times (the Elastic endpoint sensor, Sysmon, the Security log). No rule alerted.
2. **The WMI step, outside Elastic's behaviour rules.** No detection rule alerted on
   `mshta.exe` asking WMI for a process, or on `WmiPrvSE.exe` starting
   PowerShell with a long inline command. Only the duplicated-token rule
   touched it.
3. **The script itself, outside Elastic's behaviour rules.** The PowerShell log holds
   six script blocks per opening, and no detection rule alerted on them.
4. **Microsoft Defender's own verdicts.** Its operational log is not shipped
   to Elastic (0 events in the window), so this page cannot say what
   Defender did.

## Alerts not counted above

13 alerts were raised in the window by five correlation rules that read other
alerts: 8 "Newly Observed Elastic Behavior Alert", 2 "Alerts From
Multiple Integrations by User Name", and one each of "Multiple Alerts
Involving a User", "Multiple Elastic Alerts by Agent" and "Multiple
Elastic Alerts from a Single Process Tree". They carry no host and no
event time. All 13 are high.

## Before this window: the opening at 17:59

Read from the Elastic project on 2026-12-09 at about 23:05. This opening is
in the time the two reports do not cover, and it is the one that reached the
listener.

- 17:59:36: `labadmin` opened an HTA from Explorer. `mshta.exe` started
  PowerShell itself, not through WMI.
- That PowerShell (ID 11892) connected to `10.77.0.30:4444` at 17:59:38. The
  connection ended at 18:41:09, after 41 minutes.
- Eight alerts from six rules are tied to the two processes through the
  Elastic endpoint sensor's process records: "Mshta Making Network Connections" (3),
  "Script Execution via Microsoft HTML Application" as a detection rule (1)
  and as an Elastic behaviour rule (1), "Suspicious Microsoft HTML
  Application Child Process" (1), and the behaviour rules "Suspicious Windows
  Script Interpreter Child Process" (1) and "Potential Reverse Shell via
  Powershell" (1). All eight are from the first two minutes. What the
  detection rules raised for this opening from Sysmon and the Security log is
  not in that count.
- It is the process behind the `cmd.exe` loop under "What was not detected":
  484,931 starts of `cmd.exe` from 17:59 up to this reading, when it was
  still running, most of them after the connection had ended. No alert is
  tied to them.

## How this was read

- Alerts: the index `.alerts-security.alerts-default`, counted by the time
  of the event behind the alert. Only `hy-w11` had an alert in the window.
- Runs: process starts of `mshta.exe` in `logs-*-hylab`
  (`endpoint.events.process`), checked against Sysmon and the Security log:
  all three hold the same 4.
- An alert was tied to a run through the process tree: the `mshta.exe`
  process, or the PowerShell that names it as its effective parent.
- Connections: `endpoint.events.network`, destination `10.77.0.30`.
- The rule sources: Elastic's published `protections-artifacts` repository,
  each at the ID and version shown on the alert.

First run: [13:00 to 15:30](../2026-12-09-hta/README.md) · Lab: [docs/03-lab.md](../../docs/03-lab.md) · Data: [runs.csv](runs.csv), [rules-fired.csv](rules-fired.csv), [rule-reasons.csv](rule-reasons.csv)
