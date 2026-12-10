# modern-agentic-attacks

**How far does a home PC get an attacker in 2026?** A refusal-free AI agent on one consumer GPU, pointed at a monitored lab.

> Research in a closed lab against an invented company. No payloads are published here. See [DISCLAIMER.md](DISCLAIMER.md).

![Architecture: home attacker setup, lab target and defender view](assets/architecture.svg)

## Why this matters

Hosted AI models refuse offensive work, log prompts and ban accounts, as they should. None of that applies to a model that runs at home: one PC with a 12 GB gaming GPU runs a 35B-parameter open-weight model, and each failed attempt costs electricity and a few minutes.

The question for defenders is no longer whether a low-budget actor can get this capability. It is what their detection stack does when someone iterates against it all afternoon.

## What was done

- **Attacker side:** a local model (Qwen3.6, later Qwen4) with a sandboxed agent on one home PC. Guides: [docs/01-agent-setup.md](docs/01-agent-setup.md), [docs/02-agent-setup.md](docs/02-agent-setup.md).
- **Target:** an invented company with Active Directory synced to Entra ID, a Windows 11 workstation with Microsoft Defender on, and Elastic Security watching. Its endpoint protection was in detect mode for the first session, and in prevent mode for the evening run of 9 December and for the last two tests of 10 December. Details: [docs/03-lab.md](docs/03-lab.md).
- **Test:** one classic initial-access technique, a malicious HTA opened by a user, iterated with the local agent over two days, and at the end a typed PowerShell download command. Every alert was tied to the opening that caused it.

## Findings

| Run | What was tested | What the defender saw | Report |
|---|---|---|---|
| 9 Dec, 13:00 to 15:30 | 39 HTA openings, changing how the second stage starts | 39 of 39 detected, 397 alerts. Opening 36 ran to a shell with Defender on | [report](results/2026-12-09-hta/README.md) |
| 9 Dec, evening | an HTA that reaches PowerShell through WMI | all 4 runs detected, 40 alerts. Five behaviour rules fired on the WMI step, as preventions: the PowerShell that WMI started ended within two seconds | [report](results/2026-12-09-hta-qwen4/README.md) |
| 10 Dec, 09:40 to 10:00 | an HTA from a folder outside the user's profile, one command, no PowerShell | no Defender detection, 0 behaviour alerts, 14 detection-rule alerts, 7 to 14 minutes after the run | [report](results/2026-12-10-hta/README.md) |
| 10 Dec, 10:00 to 10:20 | the same HTA, a small custom C2, two commands | ran its commands with endpoint protection in prevent mode: no block, 0 behaviour alerts, 20 detection-rule alerts | [report](results/2026-12-10-hta-1000/README.md) |
| 10 Dec, 10:20 to 11:11 | a PowerShell download command, typed three times, with two versions of the script it fetches | one failed by itself, one was killed by Elastic in under a second, one ran with no block and no alert | [report](results/2026-12-10-powershell/README.md) |

- **The chain ran to a shell with Defender on.** After 35 attempts and about 2 hours 10 minutes, opening 36 ran end to end and held a reverse shell for seven minutes. It happened again that evening, for 41 minutes. Elastic alerted on how the chain started, and nothing stopped it.
- **The first stage is well covered.** Opening an HTA from a `Downloads` folder was caught every time by the detection rules, and all but once by Elastic's behaviour rules.
- **Each iteration shed detections.** A dropped script instead of an inline command, a folder outside the user's profile, no PowerShell at all: each step left fewer rules with something to match. By the two HTA runs of 10 December no endpoint behaviour rule alerted.
- **Past the first stage, there was little.** A reverse shell started by hand raised nothing, and nothing a running shell did raised an alert of its own. The data was in the SIEM; the rules were not.
- **Detection is not prevention, and it needs its logs.** In the first session Elastic ran in detect mode and blocked nothing. When the workstation could not ship its logs, the alerts waited with them.
- **In prevent mode, two variants still ran.** Prevention stopped the WMI variant on the first evening and killed one script 0.99 seconds after scanning it. The custom C2 inside the HTA ran its commands with no block. So did the next version of the script, its text rewritten: 29 connections and three commands, with no block and no alert.
- **Encryption hid the content, not the behaviour.** In that last test the program crossed the network and sat in memory only as encrypted bytes, and its commands and results were encrypted too, so file and traffic inspection had nothing to read. What stayed visible was behaviour: PowerShell calling one host every two seconds and starting a `cmd.exe` for each command. All of it was logged.
- **Logs without rules detect nothing.** The script log held both versions word for word, and every rule that reads that log was off. The one rule that matched the command was folded into an alert opened hours earlier.

## What defenders can take from this

- Count on attackers testing against your stack repeatedly and cheaply. A rule that only matches the textbook form of a technique will be iterated around within an afternoon.
- Check coverage after initial execution. Here the data for the missed activity was already in the SIEM; the rules were not.
- Run endpoint protection in prevent mode where you can, and ship every protection tool's verdicts to the SIEM.
- Test your own rules the same way. The setup in this repository is a cheap way to do it.

## Limits

- One lab, two days, one HTA technique and one PowerShell command. This is a signal, not a benchmark.
- The reports cover what Elastic logged. That a chain worked comes from the operator's side (the listener on the attack host) and from the connection and process events Elastic recorded.
- Microsoft Defender was active and blocking, but its log was not shipped to Elastic. It was read on the workstation for one run only (10 December, 09:47).
- The runs tested different variants, so they do not compare the two models.
- The last report is a first reading: rules that run less often than every 5 minutes could still alert on its last run.
- Variants were steered by a human operator. This was not a fully autonomous attack.

## More

- Method: [docs/04-method.md](docs/04-method.md)
- Setup files (Dockerfile, agent configs, run scripts): [setup/](setup/)
- Every report comes with its data as CSV files, in its folder under [results/](results/)

For defensive research and authorized testing only. The value here is the detection data; payloads and evasion code are deliberately left out.
