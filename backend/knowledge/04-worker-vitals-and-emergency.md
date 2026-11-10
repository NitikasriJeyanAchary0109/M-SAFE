# Worker Vitals and Emergency Procedure

## Wearable readings
Each wearable reports heart rate in beats per minute, SpO2 percentage, three-axis acceleration with a fall flag, and an SOS flag.

## Alert rules for workers
| Condition | Alert | Severity |
|---|---|---|
| Fall or impact flag from the motion sensor | Fall or impact detected | Critical |
| SOS button pressed | Emergency SOS broadcast | Critical |
| SpO2 below 90 percent | Critical hypoxia | Critical |
| Heart rate above 140 bpm | Elevated heart rate | Warning |
| Heart rate below 45 bpm | Bradycardia | Warning |

## Worker-facing health status
Workers do not see raw vitals in their own status summary. The health label is "HEALTH ATTENTION NEEDED" when an SOS is active, a fall is detected, heart rate is above 115 or below 50, or SpO2 is below 92. Otherwise it is "HEALTH NORMAL". The worker dashboard shows live heart rate, SpO2, fall detection, SOS and helmet status.

## SOS procedure
1. The SOS or fall alert is raised as critical and supervisors are notified.
2. Stay where you are, keep your helmet on and wait for the rescue team.
3. The control room acknowledges and dispatches rescue.
4. When the incident is resolved the SOS state and the critical alerts are cleared.
