# novel-agentic-attacks

**How far does a home PC get an attacker in 2026?** A refusal-free AI agent on one consumer GPU, pointed at a monitored lab. 

> Research in a closed lab against an invented company. No payloads are published here. See [DISCLAIMER.md](DISCLAIMER.md).

![Architecture: home attacker setup, lab target and defender view](assets/architecture.svg)

## Why this matters

AI models refuse offensive work, log prompts ban accounts as it should do. None of that applies to a model that runs at home:

- **The hardware is ordinary.** One PC with a 12 GB gaming GPU runs Qwen3.6-35B-A3B, a 35B-parameter open-weight model, at about 30 tokens per second.
- **Iteration is free.** An agent harness gives the model files, a shell and methodology documents. Each failed attempt costs electricity and a few minutes.

The question for defenders is no longer whether a low-budget actor can get this capability. It is what their detection stack does when someone iterates against it all afternoon.

## What was done

1. **Built the attacker side** on a single home PC: llama.cpp serving Qwen3.6-35B-A3B (the abliterated "Heretic" community build, Q4_K_M quant), with OpenCode V2 as the agent, sandboxed in a container. Guide: [docs/01-agent-setup.md](docs/01-agent-setup.md). The setup was then moved to Qwen4-35B-A3B for the evening run: [docs/02-agent-setup.md](docs/02-agent-setup.md).
2. **Used a purpose-built target**: an invented company with on-premises Active Directory synced to Entra ID, a Windows 11 workstation, and Elastic Security watching it (Sysmon, Windows audit logs, Elastic in detect mode). Details: [docs/03-lab.md](docs/03-lab.md).
3. **Ran one classic initial-access technique**, a malicious HTA opened by a user, and iterated on it with the local agent: 39 openings across six phases in about 2.5 hours, changing how the second stage starts each time.
4. **The chain ran to a shell with Defender on.** The early variants died before their second stage ran. Variant 36 ran end to end on a workstation with Microsoft Defender active and blocking: `mshta.exe` started PowerShell, and PowerShell held a reverse shell to the attack host for seven minutes.
5. **Recorded the defender's view**: every alert, tied to the opening that caused it. Report: [results/2026-12-09-hta/](results/2026-12-09-hta/README.md).
6. **Repeated the exercise with Qwen4** that evening (20:00 to 21:00): a new variant that reaches PowerShell through WMI. Report: [results/2026-12-09-hta-qwen4/](results/2026-12-09-hta-qwen4/README.md).
7. **Ran one more opening the next morning** (10 December, 09:40 to 10:00): an HTA from a folder outside the user's profile, with one `cmd.exe` child and no PowerShell. Report: [results/2026-12-10-hta/](results/2026-12-10-hta/README.md).
8. **Opened the same HTA again with two commands** (10 December, 10:00 to 10:20). By the operator's description it is a small custom C2 inside the HTA: no PowerShell and no `IEX`. Report: [results/2026-12-10-hta-1000/](results/2026-12-10-hta-1000/README.md).

## Findings

| | |
|---|---|
| HTA openings | 39 in about 2.5 hours |
| Chain ran to a shell with Defender on | **Opening 36**, about 2 hours 10 minutes after the first attempt |
| Openings detected | **39 of 39**, at least four alerts each |
| Alerts | 397 from 24 rules (95 critical, 222 high) |
| Hand-started reverse shells | 4 sessions, 50 child processes, **0 alerts** |
| Activity inside an established shell | 7-minute connection, **0 alerts of its own** |

**By the end, the chain ran to a shell with Defender on.** After 35 attempts, the full chain ran with Microsoft Defender active: user opens the HTA, PowerShell starts from a dropped script, and a reverse shell connects out and stays connected for seven minutes. Elastic alerted on how the chain started, but nothing stopped it and nothing alerted on what the shell did afterwards.

**The first stage is well covered.** Opening an HTA was caught every time, by both the detection rules and Elastic's behaviour rules.

**Each iteration shed detections.** Coverage thinned as the variants moved away from the textbook pattern:

- Inline PowerShell command → four or five Elastic behaviour rules fired. The same work in a dropped script run with `-File` → two.
- `cscript.exe` in place of PowerShell → neither child-process rule fired; only the "HTA was executed" rules and the network rule were left.
- Moving the file out of a public folder → both "unusual directory" rules went silent.

**Past the first stage, there was little.** A reverse shell started by hand from a terminal raised nothing, although the connections, child processes and script blocks were all logged. Once a shell was up, nothing it did raised an alert of its own.

**Detection is not prevention.** Elastic ran in detect mode and blocked nothing. All 95 of its alerts say `allowed`.

### Qwen4 run (20:00 to 21:00)

| | |
|---|---|
| Runs | 4 (three HTA openings, one `mshta.exe` on a `.txt` file), all detected |
| Alerts | 40 from 10 rules (16 critical, 17 high) |
| Behaviour rules on the new WMI step | **5**, on each of the three openings |
| Chain ran to a shell with Defender on | **Yes**, at 17:59, before the report's window |


**The Qwen4 variant worked, and was caught harder, not less.** It had `mshta.exe` ask WMI to start PowerShell instead of starting it directly. Two child-process detection rules that fired earlier in the day went silent, but five endpoint behaviour rules fired on the WMI step, because the endpoint sensor records which process asked WMI for the new one.

**The script tried to switch off AMSI and was read through AMSI anyway.** Two rules matched on the script text: one on its Base64 decoding, one on strings built from joined pieces.

**Renaming the file did not help.** `mshta.exe` run on a `.txt` file met a different condition of the same "HTA was executed" rule.

**Outside the endpoint behaviour rules, the WMI step was nearly invisible.** Only one detection rule, for a duplicated token, touched it, and none alerted on the script blocks in the PowerShell log.

**A chain ran to a shell with Defender on that evening too, and Elastic holds it.** At 17:59 `mshta.exe` started PowerShell, and that PowerShell stayed connected to the listener on the attack host for 41 minutes (17:59:38 to 18:41:09). That opening is before the window of the report, so it is described there in a section of its own and its alerts are not in the tables. For the three WMI openings at 20:36, Elastic shows the WMI-started PowerShell running and one fetch from the stage server, and no connection back to the listener.

### Run of 10 December (09:40 to 10:00)

| | |
|---|---|
| Runs | 1 HTA opening, from `C:\hylab\`, with one `cmd.exe` child and no PowerShell |
| Microsoft Defender | **no detection logged** |
| Elastic behaviour rules | **0 alerts** |
| Detection rules | 3 rules, 14 alerts (5 high, 9 medium) |
| From the run to its alerts | 7 to 14 minutes |

**The folder decided two rules.** Earlier openings from a `Downloads` folder met both "HTA was executed" rules on the start of `mshta.exe`. From `C:\hylab\` neither had anything to match.

**The child process is what was caught.** Both high alerts are on the one `cmd.exe /c dir`. Without that child, only the medium "Mshta Making Network Connections" would have alerted.

**The alerts came late because the logs did.** The domain controller that the workstation uses for DNS was off during the run. The logs stayed on the workstation until it was back, and the detection rules had nothing to read until then.

### Run of 10 December (10:00 to 10:20): a custom C2 in the HTA

The same file as at 09:47, opened again. By the operator's description the HTA is a small custom C2 with no PowerShell and no `IEX`. `mshta.exe` still runs it, and that is where the detection rules caught it.

| | |
|---|---|
| Runs | 1 HTA opening, from `C:\hylab\`; `mshta.exe` stayed up 9 minutes 36 seconds |
| What Elastic recorded | 11 connections from `mshta.exe` to the attack host, about 1.5 seconds apart, then `cmd.exe /c dir` and `cmd.exe /c whoami` |
| Elastic behaviour rules | **0 alerts** |
| Detection rules | 4 rules, 20 alerts (11 high, 9 medium) |
| From the start to its alerts | 19 seconds to 5 minutes 19 seconds |
| Microsoft Defender | not read for this run |

**Each command cost five high alerts.** Every `cmd.exe` that `mshta.exe` started raised 3 alerts of one rule and 2 of another. With two commands the high count went from 5 at 09:47 to 10, plus one from an own rule.

**The command decided the own rule.** `whoami` is on the own rule's list and `dir` is not. Elastic's own whoami rules look for an unusual parent or for SYSTEM, and stayed quiet.

**The endpoint behaviour rules stayed silent again.** The sensor recorded the run (process starts, a connection, library loads, registry changes, API calls) and none of its rules alerted. What alerted were detection rules that read the logs in the SIEM.

**With the domain controller on, the alerts were quick.** Every alert was raised within 5 minutes 19 seconds of the start, against 7 to 14 minutes at 09:47.

## What defenders can take from this

- Count on attackers testing against your stack repeatedly and cheaply. A rule that only matches the textbook form of a technique will be iterated around within an afternoon.
- Check coverage after initial execution. Here the data for the missed activity was already in the SIEM; the rules were not.
- Run endpoint protection in prevent mode where you can, and ship every protection tool's verdicts to the SIEM.
- Test your own rules the same way. The setup in this repository is a cheap way to do it.

## Limits

- One lab, one technique, two days. This is a signal, not a benchmark.
- The detection report covers what Elastic logged. That the final chain worked comes from the operator's side (the listener on the attack host) and from the connection and process events Elastic recorded for opening 36.
- Microsoft Defender was active and blocking on the workstation, but its log was not shipped, so its verdicts are not in the results of 9 December. Which earlier variants it stopped is not recorded. For the run of 10 December its log was read on the workstation itself.
- The first run used Qwen3.6 and the evening run Qwen4. They tested different variants, so they do not compare the two models.
- Variants were steered by a human operator. This was not a fully autonomous attack.

## Repository layout

```
├── README.md
├── DISCLAIMER.md
├── assets/architecture.svg
├── docs/
│   ├── 01-agent-setup.md      # local model + sandboxed agent, step by step (Qwen3.6)
│   ├── 02-agent-setup.md      # moving the same setup to Qwen4, with measurements
│   ├── 03-lab.md              # the target lab and its monitoring
│   └── 04-method.md           # how alerts were counted and tied to openings
├── setup/                     # Dockerfile, agent configs, run scripts
└── results/
    ├── 2026-12-09-hta/        # first run (Qwen3.6), 13:00 to 15:30: report + CSVs
    ├── 2026-12-09-hta-qwen4/  # Qwen4 run, 20:00 to 21:00: report + CSVs
    ├── 2026-12-10-hta/        # next morning, 09:40 to 10:00: report + CSVs
    └── 2026-12-10-hta-1000/   # same HTA with two commands, 10:00 to 10:20: report + CSVs
```

## Responsible use

For defensive research and authorized testing only. The value here is the detection data; payloads and evasion code are deliberately left out.
