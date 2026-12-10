# The lab

Hylab BV is an invented company, built with mistakes on purpose so it can be
attacked and the detection watched. It is an on-premises Active Directory
(`hylab.internal`) synced to a throwaway Microsoft Entra tenant. Five VMs run
on one Proxmox node, on a closed network (`10.77.0.0/24`). The router VM is
the only way in or out, and it lets out ports 80, 443 and time only.

| Machine | Address | What it is | Its part in these tests |
|---|---|---|---|
| `hy-rtr` | 10.77.0.1 | Ubuntu: filter, address translation, DHCP, DNS | none |
| `hy-dc1` | 10.77.0.10 | Windows Server 2022, domain controller | a few alerts, none from the HTAs |
| `hy-sync1` | 10.77.0.11 | Windows Server 2022, Entra Connect Sync, Azure Arc agent | none |
| `hy-w11` | 10.77.0.20 | Windows 11 Pro, a domain member: an employee's workstation | every HTA was opened here, by the staff account `emma.devries` |
| `hy-atk` | 10.77.0.30 | Ubuntu with the usual attack tools | the HTAs fetch from its port 8090 and connect back to its port 4444 |

A second domain controller (`hy-dc2`) runs in Azure behind a WireGuard
tunnel. It had no alert in the window.

What watches the Windows machines:

- **Windows auditing** by group policy, with process starts (and their
  command lines) and PowerShell script blocks among what it records.
- **Sysmon** 15.22 with the sysmon-modular default config.
- **Elastic Agent** ships the Security and System logs, Sysmon and both
  PowerShell logs to an Elastic Security project (`logs-*-hylab`). The
  detection rules run there.
- **Elastic's endpoint behaviour rules** in detect mode on 9 December: they
  record and alert, they block nothing. For the PowerShell test of 10
  December the workstation's policy was in prevent mode, and the domain
  controllers' in detect mode.
- **Microsoft Defender** is active and does block, but its log is not shipped
  to Elastic.
