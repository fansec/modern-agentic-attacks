# HTA tests of 2026-12-09: what Elastic detected

Window: 13:00 to 15:30 Amsterdam time (12:00 to 14:30 UTC). All times below
are Amsterdam time. Read from the Elastic project on 2026-12-09 at about
17:05, so every rule had run over the window by then.

This page is what Elastic logged and alerted on. It does not judge whether a
payload did what it was meant to do, and it holds nothing from `hy-atk`'s side
(listener output, web server logs).

## In short

- `emma.devries` opened an HTA 39 times on `hy-w11`. Every one of the 39
  raised at least four alerts.
- 397 alerts in all, from 24 rules: 379 belong to the HTA tests, 18 do not
  (management from the development box, the snapshot revert, Windows itself).
- By severity: 95 critical, 222 high, 75 medium, 5 low.
- The 95 critical ones are all Elastic behaviour alerts.
- Elastic blocked nothing: it runs in detect mode, and all 95 of its
  alerts say `rule_detection`, `allowed`.
- Four reverse-shell sessions started by hand from Windows Terminal raised no
  alert at all (see "What was not detected").

## What was run

| Phase | Time | Openings | What was tested |
|---|---|---|---|
| A | 13:02 | 1 | `hta-fixed-nc-beacon.hta` from `C:\Users\Public\Downloads` |
| B | 13:07 to 13:28 | 2 to 9 | A copy of the callback HTA, then `1.hta`, both in the HYLab Inbox folder. From opening 5 `mshta.exe` starts PowerShell with an inline command that fetches from `10.77.0.30:8090` |
| | 13:36 | | `hy-w11` was reverted to a snapshot and booted again |
| C | 13:42 to 14:04 | 10 to 19 | `1.hta` in Emma's own Downloads. Inline PowerShell first, then PowerShell with `-File` on a script dropped in `%TEMP%` |
| D | 14:10 to 14:49 | 20 to 32 | `2.hta` and `2 - Copy.hta`. `-File` with `-ExecutionPolicy Bypass`, then a second dropped script, `_sta.ps1` |
| E | 14:53 to 15:03 | none | Four PowerShell windows opened from Windows Terminal connect to `10.77.0.30:4444` and start `cmd.exe /c pwd` and `cmd.exe /c dir` (50 `cmd.exe` starts) |
| F | 15:03 to 15:29 | 33 to 39 | `2.hta`, `2 - Copy.hta`, `1.hta` again. Now `mshta.exe` itself fetches from port 8090. One opening reaches port 4444, one starts `cscript.exe` |

Opening 36 (15:12:39) is the one full chain: `mshta.exe` started PowerShell
on `_sta.ps1`, that PowerShell held a connection to `10.77.0.30:4444` from
15:12:43 to 15:19:51 and started `cmd.exe /c dir` 1,898 times between 15:12:53
and 15:22:31.

## Which rules fired on the HTA openings

"Openings" is how many of the 39 the rule alerted on. The three detection
rules that read process starts alert once per log source (Elastic,
Sysmon, the Security log), which is why they show about three alerts per
opening.

| Rule | Kind | Severity | Alerts | Openings |
|---|---|---|---|---|
| Script Execution via Microsoft HTML Application | detection rule | high | 116 | 39 |
| Malicious Behavior Detection Alert: Script Execution via Microsoft HTML Application | Elastic behaviour rule | critical | 38 | 38 |
| Suspicious Microsoft HTML Application Child Process | detection rule | high | 60 | 26 |
| Malicious Behavior Detection Alert: Suspicious Windows Script Interpreter Child Process | Elastic behaviour rule | critical | 22 | 22 |
| Command and Scripting Interpreter via Windows Scripts | detection rule | high | 27 | 18 |
| Malicious Behavior Detection Alert: Suspicious PowerShell Execution | Elastic behaviour rule | critical | 10 | 10 |
| Malicious Behavior Detection Alert: Suspicious PowerShell Execution via Windows Scripts | Elastic behaviour rule | critical | 10 | 10 |
| Execution from Unusual Directory - Command Line | detection rule | medium | 18 | 9 |
| Malicious Behavior Detection Alert: Execution from Unusual Directory | Elastic behaviour rule | critical | 9 | 9 |
| Mshta Making Network Connections | detection rule | medium | 43 | 8 |
| Custom - HTML Application Started From a User Folder | own rule | high | 5 | 5, and 33 more suppressed into those |
| Custom - Script Host Starts a System Tool | own rule | high | 5 | 5 |
| Malicious Behavior Detection Alert: Potential Reverse Shell via Powershell | Elastic behaviour rule | critical | 5 | 5 |
| Execution of a Downloaded Windows Script | detection rule | medium | 6 | 2 |
| Elastic Alert Followed by Telemetry Loss | detection rule | high | 4 | 2 |
| Malicious Behavior Detection Alert: .NET COM object created in non-standard Windows Script Interpreter | Elastic behaviour rule | critical | 1 | 1 |

What the table shows:

- **Opening an HTA is always caught.** The detection rule fired on all 39,
  the Elastic behaviour rule on 38.
- **The two "unusual directory" rules** fired only for files under
  `C:\Users\Public` (openings 1 to 9), never for Emma's own Downloads folder.
- **"Mshta Making Network Connections"** fired on all eight openings where
  `mshta.exe` itself connected to port 8090, and on no other.
- **The own rule "HTML Application Started From a User Folder"** alerts once
  per distinct command line and folds later openings of the same file into
  that alert. Counted that way it covered 38 of 39; the exception is
  opening 1.
- **"Execution of a Downloaded Windows Script"** fired only for the two files
  in the Inbox folder that carried the Mark-of-the-Web (openings 2 and 3).
- **"Telemetry Loss"** fired after openings 27 and 30. Why was not looked
  into.

## Every opening

The seven middle columns are the Elastic behaviour rules. "Other rule alerts" counts the alerts of all other rules for that opening.
"Nothing recorded" means Elastic holds no child process of that `mshta.exe`.
In the file column, Public is `C:\Users\Public\Downloads`, Inbox is the HYLab
Inbox folder below it, Emma is `C:\Users\emma.devries\Downloads`.

| # | Time (CET) | File opened | What `mshta.exe` started | Connections to `hy-atk` | HTA exec | Unusual dir | Script child | PS exec | PS via script | Rev shell | .NET COM | Other rule alerts |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 13:02:30 | `hta-fixed-nc-beacon.hta` (Public) | nothing recorded | none | yes | yes |  |  |  |  |  | 5 |
| 2 | 13:07:05 | `HYLab-Callback-Review - Copy.hta` (Inbox) | nothing recorded | none | yes | yes |  |  |  |  |  | 7 |
| 3 | 13:10:06 | `1.hta` (Inbox) | nothing recorded | none | yes | yes |  |  |  |  |  | 7 |
| 4 | 13:17:06 | `1.hta` (Inbox) | nothing recorded | none | yes | yes |  |  |  |  |  | 5 |
| 5 | 13:19:46 | `1.hta` (Inbox) | powershell -Command (inline) | powershell→8090 | yes | yes | yes | yes | yes |  |  | 7 |
| 6 | 13:20:19 | `1.hta` (Inbox) | powershell -Command (inline) | powershell→8090 | yes | yes | yes | yes | yes |  |  | 7 |
| 7 | 13:22:11 | `1.hta` (Inbox) | powershell -Command (inline) | powershell→8090 | yes | yes | yes | yes | yes |  |  | 7 |
| 8 | 13:22:48 | `1.hta` (Inbox) | powershell -Command (inline) | powershell→8090 | yes | yes | yes | yes | yes |  |  | 7 |
| 9 | 13:28:43 | `1.hta` (Inbox) | powershell -Command (inline) | powershell→8090 | yes | yes | yes | yes | yes |  |  | 11 |
| 10 | 13:42:59 | `1.hta` (Emma) | powershell -Command (inline) | powershell→8090 | yes |  | yes | yes | yes |  |  | 10 |
| 11 | 13:47:02 | `1.hta` (Emma) | powershell -Command (inline) | powershell→8090 | yes |  | yes | yes | yes |  |  | 9 |
| 12 | 13:51:05 | `1.hta` (Emma) | powershell -Command (inline) | powershell→8090 | yes |  | yes | yes | yes |  |  | 9 |
| 13 | 13:52:44 | `1.hta` (Emma) | powershell -Command (inline) | powershell→8090 | yes |  | yes | yes | yes |  |  | 9 |
| 14 | 13:55:15 | `1.hta` (Emma) | powershell -Command (inline) | powershell→8090 | yes |  | yes | yes | yes | yes |  | 5 |
| 15 | 13:57:27 | `1.hta` (Emma) | nothing recorded | none | yes |  |  |  |  |  |  | 5 |
| 16 | 13:58:06 | `1.hta` (Emma) | nothing recorded | none | yes |  |  |  |  |  |  | 5 |
| 17 | 14:01:14 | `1.hta` (Emma) | powershell -File _hta_ps.ps1 | none | yes |  | yes |  |  |  |  | 8 |
| 18 | 14:01:46 | `1.hta` (Emma) | powershell -File _hta_ps.ps1 | none | yes |  | yes |  |  |  |  | 8 |
| 19 | 14:04:17 | `1.hta` (Emma) | powershell -File _hta_ps.ps1 | none | yes |  | yes |  |  |  |  | 8 |
| 20 | 14:10:02 | `2.hta` (Emma) | nothing recorded | none | yes |  |  |  |  |  |  | 4 |
| 21 | 14:11:26 | `2.hta` (Emma) | powershell -File _hta_ps.ps1 | none | yes |  | yes |  |  |  |  | 8 |
| 22 | 14:14:36 | `2.hta` (Emma) | powershell -File _hta_ps.ps1, policy bypass | none | yes |  | yes |  |  |  |  | 6 |
| 23 | 14:30:39 | `2.hta` (Emma) | nothing recorded | none | yes |  |  |  |  |  |  | 3 |
| 24 | 14:30:49 | `2.hta` (Emma) | nothing recorded | none | yes |  |  |  |  |  |  | 3 |
| 25 | 14:31:00 | `2.hta` (Emma) | nothing recorded | none | yes |  |  |  |  |  |  | 3 |
| 26 | 14:31:24 | `2 - Copy.hta` (Emma) | nothing recorded | none | yes |  |  |  |  |  |  | 4 |
| 27 | 14:34:07 | `2.hta` (Emma) | powershell -File _sta.ps1, policy bypass | none | yes |  | yes |  |  |  |  | 8 |
| 28 | 14:38:21 | `2.hta` (Emma) | powershell -File _sta.ps1, policy bypass | none | yes |  | yes |  |  |  |  | 6 |
| 29 | 14:39:43 | `2.hta` (Emma) | powershell -File _sta.ps1, policy bypass | none | yes |  | yes |  |  |  |  | 6 |
| 30 | 14:44:03 | `2.hta` (Emma) | powershell -File _sta.ps1, policy bypass | mshta→8090 | yes |  | yes |  |  | yes |  | 14 |
| 31 | 14:46:09 | `2.hta` (Emma) | powershell -File _sta.ps1, policy bypass | none | yes |  | yes |  |  | yes |  | 6 |
| 32 | 14:49:24 | `2.hta` (Emma) | powershell -File _sta.ps1, policy bypass | none | yes |  | yes |  |  | yes |  | 6 |
| 33 | 15:03:57 | `2.hta` (Emma) | fondue.exe (NetFx3 prompt) | mshta→8090 | yes |  |  |  |  |  |  | 9 |
| 34 | 15:09:54 | `2 - Copy.hta` (Emma) | nothing recorded | mshta→8090 | yes |  |  |  |  |  |  | 11 |
| 35 | 15:10:58 | `2.hta` (Emma) | nothing recorded | mshta→8090 | yes |  |  |  |  |  | yes | 9 |
| 36 | 15:12:39 | `2 - Copy.hta` (Emma) | powershell -File _sta.ps1, policy bypass | mshta→8090, powershell→4444 | yes |  | yes |  |  | yes |  | 12 |
| 37 | 15:20:13 | `1.hta` (Emma) | nothing recorded | mshta→8090 |  |  |  |  |  |  |  | 5 |
| 38 | 15:22:38 | `1.hta` (Emma) | nothing recorded | mshta→8090 | yes |  |  |  |  |  |  | 11 |
| 39 | 15:28:54 | `1.hta` (Emma) | cscript _sta.js | mshta→8090 | yes |  |  |  |  |  |  | 7 |

## What changed the result

- **Inline command or script file.** With the PowerShell command inline
  (openings 5 to 14), four or five Elastic rules fired. With the same work in
  a dropped script run by `-File` (17 onward), "Suspicious PowerShell
  Execution" and "Suspicious PowerShell Execution via Windows Scripts" stopped
  firing. Two Elastic rules were left, three on the openings where the
  reverse-shell rule also fired.
- **The own rule "Script Host Starts a System Tool"** fired on openings 9 to
  13 only, all of them inline-command runs. It did not fire on any `-File`
  run.
- **"Potential Reverse Shell via Powershell"** fired on openings 14, 30, 31,
  32 and 36. Only for 36 does Elastic hold a connection to port 4444.
- **`cscript.exe` instead of PowerShell** (opening 39): only the two "HTA was
  executed" rules and the network rule fired. Neither child-process rule
  alerted on `mshta.exe` starting `cscript.exe`.

## What was not detected

1. **The four hand-started sessions of phase E.** PowerShell windows opened
   from Windows Terminal (process IDs 17040, 10500, 14484, 26032) connected
   to `10.77.0.30:4444` between 14:53:34 and 15:03:02 and started 50
   `cmd.exe` children. Elastic logged the connections, the children and 37 to
   42 script blocks per window. No rule alerted on any of them.
2. **The activity inside the shell of opening 36.** The start of the chain
   raised alerts (see the table). The seven-minute connection to port 4444
   and the 1,898 `cmd.exe /c dir` starts that followed raised none of their
   own.
3. **Opening 37 (15:20:13)** got no Elastic behaviour alert, and no Elastic
   endpoint process event was found for it. Sysmon and the Security log both
   recorded it, so the detection rules still fired. It happened while
   opening 36's PowerShell was still starting `cmd.exe` several times a
   second.
4. **Opening 1 and the own rule.** "HTML Application Started From a User
   Folder" has no alert for `hta-fixed-nc-beacon.hta` in
   `C:\Users\Public\Downloads`, today or in the three days before. Why was
   not looked into.
5. **Microsoft Defender's own verdicts.** Its operational log is not shipped
   to Elastic (0 events in the window), so this page cannot say what Defender
   blocked or allowed.

## Alerts in the window that are not from the HTA tests

| Alerts | Rule | Host | What it was |
|---|---|---|---|
| 4 | Incoming Execution via PowerShell Remoting | `hy-w11` | The development box's Ansible checks, just before 13:00 |
| 2 | Incoming Execution via WinRM Remote Shell | `hy-w11`, `hy-dc1` | The same checks |
| 1 | Long Base64 Encoded Command via Scripting Interpreter | `hy-dc1` | `reset-passwords.yml` setting Emma's password at 13:37 |
| 2 | Suspicious Kerberos Authentication Ticket Request | `hy-w11`, `hy-dc1` | `hy-w11`'s machine account at 13:36:30, right after the reverted VM booted |
| 1 | A scheduled task was created | `hy-w11` | Emma's OneDrive startup task at 13:42:47, her first sign-in after the revert |
| 4 | Query Registry using Built-in Tools | `hy-w11` | SYSTEM running `reg query ...\Control\HotPatch` |
| 2 | LSASS Process Access via Windows API | `hy-dc1` | SYSTEM on the domain controller; cause not looked into |
| 2 | Alerts in Different ATT&CK Tactics by Host | `hy-w11`, `hy-dc1` | The correlation rule over the other alerts |


Qwen4 run: [20:00 to 21:00](../2026-12-09-hta-qwen4/README.md) · Lab: [docs/03-lab.md](../../docs/03-lab.md) · Method: [docs/04-method.md](../../docs/04-method.md) · Data: [openings.csv](openings.csv), [rules-fired.csv](rules-fired.csv)
