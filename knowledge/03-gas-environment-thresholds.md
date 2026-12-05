# Gas and Environment Alert Thresholds

Readings come per zone from the gas sensor grid. The alert rules are:

| Sensor | Gas | Condition | Alert severity |
|---|---|---|---|
| Flame sensor | Fire or thermal event | flame detected | Critical |
| MQ4 | Methane (CH4) | above 380 ppm | Critical |
| MQ4 | Methane (CH4) | above 250 ppm | Warning |
| MQ7 | Carbon monoxide (CO) | above 180 ppm | Critical |
| MQ2 | Smoke and aerosols | above 450 ppm | Warning |
| Temperature | Ambient temperature | above 44 degrees Celsius | Warning |

MQ9 (flammable gas) and MQ135 (general air quality) are recorded and shown, but they have no alert rule.

## Zone gas status label
The ingestion server also returns a simple status label when a reading arrives: critical if a flame is detected or methane is above 380 or carbon monoxide is above 180; warning if methane is above 250, smoke is above 400 or temperature is above 44; otherwise safe. This label uses a smoke limit of 400, while the alert rule uses 450.

## Response guidance
- Methane warning: increase forced exhaust airflow in the zone.
- Critical methane, critical carbon monoxide or flame: treat as an explosive or toxic hazard, follow the evacuation order from the control room and keep the siren active until the incident is resolved.
- High temperature: check the cooling unit.
