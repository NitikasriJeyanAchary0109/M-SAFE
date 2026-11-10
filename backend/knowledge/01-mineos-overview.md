# MineOS Platform Overview

MineOS (project name IRON MINDS, internal name M-SAFE) is an underground coal mine safety platform. It combines four data sources and shows them to supervisors and workers.

## Data sources
- Entry gate camera (Nvidia Jetson): checks that a worker wears all four required PPE items before entering the shaft portal turnstile.
- Wearable (ESP32): reports heart rate, blood oxygen (SpO2), a 6-axis motion sensor (MPU6050) for falls, and an SOS button.
- Gas sensor grid: MQ4 methane, MQ7 carbon monoxide, MQ2 smoke, MQ9 flammable gas, MQ135 air quality, a flame sensor and temperature, reported per zone.
- Helmet sensor: reports whether the helmet is being worn during the shift.

## Mine zones
The mine is divided into four zones, each with an assigned risk weight used in risk scoring:
- Zone A, Main Shaft and Hoist Entry (surface adit), risk weight 10.
- Zone B, Conveyor Drift and Transfer Point (haulage drift), risk weight 20.
- Zone C, Deep Longwall Extraction Face (methane and dust exposure), risk weight 30.
- Zone D, Return Airway and Vent Substation, risk weight 15.

## Shifts
- Shift A runs 06:00 to 14:00 (morning).
- Shift B runs 14:00 to 22:00 (evening).
- Shift C runs 22:00 to 06:00 (night, highest fatigue risk).

## How data flows
Devices send readings to the MineOS ingestion server. The server stores each reading, keeps the latest value per worker and zone, and checks alert rules. Alerts are warning or critical. The mobile app and the chatbot read from the same stored records.
