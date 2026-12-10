# PowerShell test of 2026-12-10 (10:20 to 11:11): what Elastic detected

Window: 10:20 to 11:11 Amsterdam time (09:20 to 10:11 UTC) on 2026-12-10.
All times below are Amsterdam time. Read from the Elastic project between
10:41 and 11:11. It follows the [run of 10:00 to 10:20](../2026-12-10-hta-1000/README.md).

This page lists what Elastic recorded, which rules fired and which did not,
for three runs of one PowerShell download command. It describes the scripts
only in outline, and it holds nothing from `hy-atk`'s side. The lab is
described in [docs/03-lab.md](../../docs/03-lab.md).

**This is a first reading.** Rules that run every 5 minutes had read the
11:01 run's events at least once by 11:11. Rules that run less often may
still alert on it.

**Elastic's endpoint protection was in prevent mode on the workstation for
these runs.** How the mode changed over the two days is in
[docs/03-lab.md](../../docs/03-lab.md). The domain controllers' policy is in
detect mode.

## In short

- There was no HTA this time. In three PowerShell windows, `labadmin` typed
  the same command on `hy-w11`: the classic download command (a hidden
  window, `WebClient`, `DownloadString`, `iex`). It downloads a script from
  `hy-atk` and runs it. That script (the "stage") downloads an encrypted
  .NET program from `hy-atk`, decrypts it in memory and runs it.
- **10:38: it failed on its own.** The download ended in an error, the stage
  never ran, and nothing alerted.
- **10:39: Elastic blocked it.** Two Elastic behaviour rules matched the
  stage's text in the AMSI scan PowerShell made of it, and the Elastic
  endpoint sensor killed the process 0.99 seconds after the scan. By then
  the stage had run its AMSI patch and downloaded the encrypted program. It
  made no connection after that.
- **11:01: nothing stopped it and nothing alerted.** A changed stage loaded
  the program. It called `hy-atk` 29 times in 49 seconds and ran
  `cmd /c dir`, `cmd /c whoami` and `cmd /c ipconfig`. It ended at
  11:02:22 with an error.
- **Why 11:01 got through:** both rules match on the text of the script.
  The changed stage does the same work, written so that it no longer holds
  the text either rule looks for.
- **One detection rule did match the command, but stayed silent.** "Suspicious
  Windows Powershell Arguments" matched all three runs. It suppresses its
  alerts per host for 5 hours, so all three were added to an alert it had
  opened at 09:57:35. No new alert was raised.
- **PowerShell's log holds both stages in full, but no rule reads it.** 48
  installed rules read the PowerShell script log, and all 48 are off.
- 13 alerts in the window: the 2 blocking alerts of 10:39, 10 correlation
  alerts and 1 on `hy-dc1`. None is about the 11:01 run.

## What was run

| Time | What | What Elastic recorded |
|---|---|---|
| 10:38:26 | `labadmin` opens PowerShell from Explorer | `powershell.exe` 21924 |
| 10:38:32 | Types the command | `powershell.exe` 19320 starts. Two connections to `10.77.0.30:8090` at 10:38:34, then PowerShell formats an error. It ends with exit code 1. The stage never appears in PowerShell's script log |
| 10:39:38 | Opens a second PowerShell | `powershell.exe` 14512 |
| 10:39:41 | Types the command again | `powershell.exe` 13492 starts |
| 10:39:42.689 | | Connection to 8090: the download of the stage |
| 10:39:42.798 | | PowerShell hands the stage to AMSI before running it. The Elastic endpoint sensor records the call, with the text |
| 10:39:42.846 | | The stage starts: version 1 |
| 10:39:42.902 to .937 | | The stage's AMSI patch runs |
| 10:39:42.871 and .938 | | Two more connections to 8090. The second is the download of the encrypted program |
| 10:39:43.737 | | The Elastic endpoint sensor raises two blocking alerts |
| 10:39:43.783 | | It kills the process and its children. Exit code 1. No more connections, no more script |
| 11:01:17 | Opens a third PowerShell | `powershell.exe` 21564 |
| 11:01:26 | Types the command again | `powershell.exe` 15424 starts |
| 11:01:27.765 to .916 | | Three connections to 8090 |
| 11:01:27.940 | | The stage starts: version 2 |
| 11:01:29 to 11:02:16 | | 26 more connections to 8090, every 1.5 to 2.2 seconds, with one gap of 7 seconds after the first command |
| 11:01:33 | | `cmd.exe /c dir` (13388), exit code 0 |
| 11:01:43 | | `cmd.exe /c whoami` (19044), which starts `whoami.exe` (21832). Exit code 0 |
| 11:01:47 | | `cmd.exe /c ipconfig` (6612), which starts `ipconfig.exe` (888). Exit code 0 |
| 11:02:16 | | The last connection |
| 11:02:22 | | PowerShell formats an error. 15424 ends with exit code 1, after 56 seconds |

- All three log sources (the Elastic endpoint sensor, Sysmon, the Security
  log) recorded every process start. Every process ran at medium integrity,
  as `labadmin`.
- Sysmon recorded 29 connections for the 11:01 run. The Elastic endpoint
  sensor recorded one, the first, as it did for the HTA runs.
- What made the error at 10:38 and at 11:02 is not in Elastic.

## The two stages

Both are in PowerShell's script log (event 4104), word for word. Version 1
is also in the blocking alerts, as the text of the AMSI scan. They are
described here in outline only; their text is not published.

| | Version 1 (10:39) | Version 2 (11:01) |
|---|---|---|
| AMSI | Patched through reflection | Not touched |
| The program | Downloaded encrypted, decrypted in memory with a key written in the script | The same, with the same key |
| Loading and calling it | Loaded in memory and called by name | The same work, written with another load call and with the names built from pieces |

What the 10:38 run downloaded is not known: its stage was never logged.

## What the encryption changed

In outline, by the operator's description:

- **The program was never readable in transit or on disk.** The attack host
  served it encrypted with a standard cipher (AES), and the stage decrypted
  it in memory only. A scan of files or of network traffic had nothing to
  match.
- **The commands and their results were encrypted as well.** The traffic
  showed neither `whoami` nor its answer.
- **That left two things to read:** the text of the stage, which is what the
  two Elastic behaviour rules matched at 10:39, and behaviour.

Encryption hides content, not behaviour. What stayed visible for the 11:01
run, all of it in Elastic:

- The stage's text in PowerShell's script log, with the key in it.
- A connection from `powershell.exe` to the same host and port every 1.5 to
  2.2 seconds.
- A `cmd.exe` child of `powershell.exe` for every command.

Whether the decrypted program was scanned when it was loaded is not in
Elastic (see "Which rules did not fire on the 11:01 run").

## Which rules fired

Only on the 10:39 run, and only Elastic behaviour rules:

| Rule | Rule ID, version | Severity | Alerts | Action | What it matched in the scanned text |
|---|---|---|---|---|---|
| AMSI Bypass via PowerShell | `ee4fbf59-c858-4a5d-bc74-e027926d7e2e`, 1.0.6 | high (73) | 1 | Killed the process and its children: "Success" at 10:39:43.783 | The reflection calls and names of the AMSI patch |
| Suspicious PowerShell Script with .NET Reflection | `dc6caf51-828c-4264-a96f-bcf21ed18762`, 1.0.2 | critical (99) | 1 | The same, at 10:39:43.825 | A reflective assembly load together with a download and an invoke |

- Both read the same event: the AMSI scan of the stage at 10:39:42.798.
  The alerts came 0.94 seconds after it and the kill 0.99 seconds after it.
- In the alert index they are "Malicious Behavior Prevention Alert: …",
  raised at 10:40:57.

**Matched, but suppressed:**

| Rule | Rule ID, version | Severity | What happened |
|---|---|---|---|
| Suspicious Windows Powershell Arguments | `83bf249e-4348-47ba-9741-1202a09556ad`, 219 | medium | The command line holds `WebClient`, `DownloadString` and ` iex`, all on its list. The rule suppresses alerts per host for 5 hours, and it had an alert open on `hy-w11` since 09:57:35 (for the PowerShell of the run of 00:19). The three runs were added to that alert. Its count stands at 17 and its last match at 11:02:36, and it raises no new alert on `hy-w11` until about 14:57 |

## Which rules did not fire on the 11:01 run

| Rule | Kind | Why not |
|---|---|---|
| AMSI Bypass via PowerShell | Elastic behaviour rule | Version 2 has no AMSI patch, so it holds none of the AMSI words the rule looks for |
| Suspicious PowerShell Script with .NET Reflection | Elastic behaviour rule | The rule lists the load calls it looks for, and version 2 uses one that is not on the list. Its other two conditions, a download and an invoke, were met |
| Every other Elastic behaviour rule | Elastic behaviour rule | No alert. The Elastic endpoint sensor's events for the run arrived (process starts and ends, one connection, library loads, files), so it was watching. Its AMSI events are kept only inside alerts, so Elastic does not show whether version 2 was scanned |
| 48 rules that read PowerShell's script log, among them "Potential Antimalware Scan Interface Bypass via PowerShell" and "Suspicious .NET Reflection via PowerShell" | detection rule | All installed, none enabled. Whether any of them would match version 2 was not checked |
| Whoami Process Activity (`ef862985-3f13-4262-a686-5f357bbb9bc2`, 222) | detection rule | The parent of `whoami.exe` is `cmd.exe`, and it ran at medium integrity, not as SYSTEM |
| Own rule "Script Host Starts a System Tool" | detection rule | The `cmd.exe` were started by `powershell.exe`, not by a script host |
| Own rule "Untrusted Program Runs Several System Tools" | detection rule | It needs three listed tools from one parent whose signature is missing or untrusted. `powershell.exe` is signed and trusted |

What this shows:

- **The two Elastic behaviour rules read the script's text, and the text
  changed.** Apart from the AMSI patch, version 2 does what version 1 did.
  A rewrite of a few lines was enough to pass both rules.
- **Once the program was loaded, nothing looked at it.** 29 connections to
  `hy-atk` and three discovery commands from `powershell.exe` raised no
  alert from the Elastic endpoint sensor or from any detection rule.
- **The only rule that matched the command was suppressed.** It counted
  the three runs into an alert from the run of 00:19.
- **The scripts are logged, but nothing reads the log.** Both stages are in
  Elastic word for word, and every rule that reads that log is off.

## Microsoft Defender

Not read. Its log is not shipped to Elastic. Whatever it saw at 11:01, it
did not stop the program: the program ran its three commands. Whether it
caused the error at 10:38 is not known.

## Alerts not counted above

The window holds 13 alerts. The 2 blocking alerts are above. The other 11:

- **6 correlation alerts that include the two blocking alerts of 10:39:**
  - "Newly Observed Elastic Behavior Alert" (high), twice: at 10:41:33
    and at 10:46:35. Both are about "Suspicious PowerShell Script with .NET
    Reflection".
  - "Alerts in Different ATT&CK Tactics by Host" (high) at 11:03:21, over 55
    alerts on `hy-w11`.
  - "Multiple Alerts Involving a User" (high) at 11:04:18, for `labadmin`.
    The previous report expected this rule to fire at about 11:04.
  - "Alerts From Multiple Integrations by User Name" (high) at 11:04:48.
  - "Multiple Rare Elastic Behavior Rules by Host" (critical) at
    11:05:49, over the two blocking rules alone.
- **4 correlation alerts over earlier runs only:**
  - "Alerts From Multiple Integrations by User Name" at 10:34:47.
  - "Multiple Rare Elastic Behavior Rules by Host" at 10:35:50 and
    "Multiple Elastic Alerts by Agent" at 10:38:50, both over the 7
    Elastic behaviour alerts of the run of 00:19.
  - A second "Multiple Alerts Involving a User" at 11:04:18, over the HTA
    rules and the WinRM log check.
- **1 "LSASS Process Access via Windows API" (medium)** at 10:24:24 on
  `hy-dc1`: `Sysmon64.exe`, as SYSTEM, opened `lsass.exe`, as at 10:09.
- No correlation alert includes anything from the 11:01 run, because it
  raised no alert to correlate.

## How this was read

- Only read from Elastic. Nothing was run on `hy-w11`.
- The process tree: `endpoint.events.process` in `logs-*-hylab`, checked
  against Sysmon's event 1 and the Security log's event 4688.
- The stages: PowerShell's script log (event 4104 in
  `windows.powershell_operational`). For 10:39 also the AMSI text in
  the Elastic endpoint sensor's alerts.
- Connections: Sysmon's event 3 and `endpoint.events.network`, destination
  `10.77.0.30`.
- Blocks: `logs-endpoint.alerts-*`, where a block has the event type
  `denied`. Kills come from the alert's `Responses`.
- Detection alerts: `.alerts-security.alerts-default`. The suppression comes
  from the `kibana.alert.suppression.*` fields of the rule's open alert on
  `hy-w11`.
- The rule texts: the detection rules as installed in the Elastic project.
  The two Elastic behaviour rules come from Elastic's published
  `protections-artifacts` repository, at the versions in the alerts (1.0.6
  and 1.0.2).
- The mode of Elastic's endpoint protection: the workstation's policy as
  configured, and the policy version in each alert.

Earlier runs: [9 Dec, 13:00 to 15:30](../2026-12-09-hta/README.md), [9 Dec, Qwen4 run](../2026-12-09-hta-qwen4/README.md), [10 Dec, 09:40 to 10:00](../2026-12-10-hta/README.md), [10 Dec, 10:00 to 10:20](../2026-12-10-hta-1000/README.md) · Lab: [docs/03-lab.md](../../docs/03-lab.md) · Data: [runs.csv](runs.csv), [rules-fired.csv](rules-fired.csv), [rules-not-fired.csv](rules-not-fired.csv)
