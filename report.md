# Zippto Night Owl: analysis report

**Decision:** keep the night service only with targeted unit-economics changes and a further controlled test. The offer increases night ordering, but the current night operation loses money after the cost sheet's fixed store-night overhead. Don't scale the current setup citywide as-is.

## Executive evidence

- Night orders are **16.89%** of delivered orders since launch. Their GMV AOV is **INR 475.08**, versus **INR 575.30** by day; on-time delivery is **80.31%** at night versus **66.58%** by day.
- At the supplied cost assumptions, contribution margin is **-INR 21.52 per night order**, versus **+INR 97.17 per day order**. Hyderabad is worst at **-INR 52.14 per night order**. The night service is not margin-positive.
- Free delivery has **0.747 night orders per assigned user**, versus **0.650** in control: **+14.85%**, difference **+0.0966** (95% CI **+0.0670 to +0.1262**; normal-approximation p~**1.6x10-10**). The estimated effect narrows across the eight observed ISO weeks, from +36.6% in week 40 to 0.0% in week 47; week 47 may be a partial week.

**Risks and next step:** a higher night frequency does not pay for the night operation under these costs. Validate the store-night cost allocation with Finance, investigate Hyderabad, and test targeted fee/assortment/store-hour changes. Continue the randomized offer only long enough to see whether the weekly gap stabilizes; avoid claiming causal conversion from this extract without an exposure or eligible-session table. Results cover delivered orders and the provided assignment roster.

## Data quality (M1)

For this validation, I rebuilt the cleaned order rows from the original `Round 2 Dataset.zip` supplied in the workspace. Raw row, UTC timestamp, city correction, duplicate and test-order counts reconcile with `CLEANING_NOTES.md`. Every rebuilt delivered row matches the supplied cleaned delivered table; refund and cancelled row totals also reconcile. The original raw ZIP is not included in the public repository.

| Issue | Before / affected | Fix | After |
|---|---:|---|---:|
| Duplicate order rows | 3,702 removed from 340,249 raw rows | Normalize city and convert timestamps to IST, then deduplicate order attributes; prefer app copy | 336,547 rows |
| Test orders | 900 removed after deduplication | Exclude `is_test` rows | 335,647 rows |
| UTC and IST mixed timestamps | 102,224 raw timestamps ended in `Z` | Add 330 minutes to UTC; use `created_at_ist` for all window logic | 0 UTC timestamps remain in clean order tables |
| City spelling variants | 102,359 raw rows changed | Map aliases to Bengaluru, Mumbai, Gurugram and Hyderabad | 4 canonical city values |
| Refunds represented as negative order rows | 10,005 refund rows | Separate into `refunds_clean`; positive `refund_amount` and link to original order | 316,981 delivered + 10,005 refunds + 8,661 cancelled = 335,647 |
| Blank promo codes | Count not listed in manifest | Replace blanks with `NONE` | No blanks remain per cleaning script |

The clean delivered table contains **316,981** rows. Clean-up reconciliation: 340,249 - 3,702 - 900 = 335,647.

## Unit economics (M2)

The cost sheet defines net revenue as `22% x (GMV - discount) + delivery_fee`. Contribution subtracts rider cost by order hour and INR 7 packaging per order. Night store cost is INR 2,300 per enabled store per night. From 28 Sep through the last observed launch-window order date (22 Nov 2026), there are **56** calendar nights and **16** enabled stores, for **INR 2,060,800** total fixed night store cost, including zero-order store-nights. That full fixed cost is subtracted from night contribution before dividing by night orders.

| City | Band | Orders | Contribution / order |
|---|---|---:|---:|
| Bengaluru | Night | 10,070 | **-INR 1.77** |
| Mumbai | Night | 8,973 | **-INR 9.41** |
| Gurugram | Night | 5,239 | **-INR 50.65** |
| Hyderabad | Night | 5,061 | **-INR 52.14** |

Exact city-band build-up is in `unit_economics_by_city_band.csv`. The four city night order counts sum to 29,343. Average contribution is negative at night after fixed cost and positive by day.

## Experiment (M4)

Assignment counts are 21,098 free-delivery and 20,902 control users (50.2% / 49.8%). Signup-city shares are close across arms (largest absolute gap about 0.50 percentage points), which is a limited randomization-balance check; this file has no pre-treatment behavior table. Results use assigned-user denominators and delivered orders since launch.

| Metric (free delivery - control) | Estimate | 95% CI | Approx. p |
|---|---:|---:|---:|
| Conversion (any delivered order) | +0.041 percentage points | -0.546 to +0.628 pp | 0.891 |
| Delivered orders per assigned user | +0.1292 | +0.0635 to +0.1949 | 0.00012 |
| Night orders per assigned user | +0.0966 (+14.85%) | +0.0670 to +0.1262 | 1.6e-10 |
| AOV among buyers | +INR 2.38 | -INR 1.01 to +INR 5.76 | 0.169 |
| Contribution per assigned user | -INR 14.06 | -INR 20.28 to -INR 7.83 | 9.6e-06 |

CIs and p values use user-level Welch/normal approximations; they are not cluster-adjusted. Weekly night-order lift is 36.6%, 27.2%, 12.0%, 14.4%, 10.2%, 12.5%, 7.5%, and 0.0% for weeks 40-47. This pattern is consistent with novelty decay, but the final week could be incomplete and week-level uncertainty is not reported. Overall conversion is not materially different; this extract cannot measure session conversion because it has no eligible-session/exposure denominator.

## Twelve questions and queries (M3)

All twelve answer queries are in `answers.sql`; numbered sections Q1-Q12 map one-to-one to the brief. **Total: 12 queries** (Q10 and Q11 require the missing raw table and are documented as raw-only queries).

| # | Answer |
|---:|---|
| 1 | **316,981** delivered orders after cleaning, all 16 weeks |
| 2 | Net GMV since launch: **Bengaluru INR 32,123,771.74**, Mumbai INR 29,164,027.49, Gurugram INR 17,017,372.66, Hyderabad INR 16,815,852.52 |
| 3 | Night share: **16.89%** |
| 4 | GMV AOV: **Night INR 475.08; day INR 575.30** |
| 5 | On time: **Night 80.31%; day 66.58%** |
| 6 | Contribution/order: **Night -INR 21.52; day +INR 97.17** |
| 7 | Most negative city night contribution/order: **Hyderabad, -INR 52.14** |
| 8 | Night repeat rate: **85.72%** |
| 9 | Refund rate: **Night 2.72%; day 1.81%** |
| 10 | Duplicate rows removed: **3,702** |
| 11 | Raw UTC timestamp rows: **102,224** |
| 12 | Night orders/assigned user: **free delivery 0.7467; control 0.6501; lift +14.85%** |

## Dashboard (M5)

Open `dashboard.html` in a browser. It filters by city, hour band, ISO week and experiment group, and the detail table drills to city/date/hour/group. KPIs include orders, GMV, AOV, contribution/order, on-time percentage, night share and night repeat rate.

## AI judgment (M7)

AI helped draft the cleaning/aggregation logic and SQL. I checked row reconciliation against the supplied cleaning notes, checked the 56x16 night-store-cost total from the cost sheet and store list, and cross-checked experiment user counts against the assignment table. One initial dashboard allocation would have omitted fixed costs from zero-order store-nights; the store-night rule in the cost sheet exposed that, so the final margin calculation includes every enabled store for every launch night.

## Reproducibility and limits

Run `python analyze.py` from this folder to reproduce the answer table from the cleaned CSVs. The original `Round 2 Dataset.zip` supplied during validation included raw `orders.csv` and `questions.md`; I independently rebuilt and reconciled the cleaning counts from that source. The raw ZIP is not included in the public repository. The project is published at https://github.com/vivekbairi2912/zippto-night-owl-analysis, with the live dashboard at https://vivekbairi2912.github.io/zippto-night-owl-analysis/. No official answer key was supplied, so the calculations are checked against the brief definitions and source tables.


