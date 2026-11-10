# Risk Scoring and Compliance Analytics

MineOS ranks workers by a predictive risk score from 5 to 100. The score adds three factors and subtracts a champion discount.

## Factors
1. Recency of the last PPE violation: within 3 days adds 40, within 7 days adds 25, within 14 days adds 15, within 30 days adds 8, older or none adds 0.
2. Shift timing and fatigue: Shift A adds 5, Shift B adds 15, Shift C (night) adds 30.
3. Zone risk: Zone A adds 10, Zone B adds 20, Zone C adds 30, Zone D adds 15.
4. Champion discount: a safe streak of 30 days or more subtracts 15, a streak of 15 days or more subtracts 10.

## Tiers
- HIGH risk: score 66 and above.
- MODERATE risk: score 35 to 65.
- LOW risk: below 35.

## Using the score
High-risk workers should get pre-shift briefings and closer supervision. A worker on the night shift in the deep extraction face with a recent violation scores highest.
