# How the results were read

- Alerts: the index `.alerts-security.alerts-default`, hosts `hy-w11` and
  `hy-dc1` (no other lab host had an alert), counted by the time of the event
  behind the alert. The few alerts that carry no event time are counted by
  the time they were raised.
- Openings: process starts of `mshta.exe` in `logs-*-hylab`
  (`endpoint.events.process`), plus opening 37 from Sysmon.
- An alert was tied to an opening through the process tree: the `mshta.exe`
  process, its child, or an ancestor.
- Connections: `endpoint.events.network`, destination `10.77.0.30`.
