# CFO memo: midnight-to-4 AM delivery

**Decision: keep the service in a limited, targeted test while fixing night unit economics. Do not scale the current operating model unchanged.**

1. Night demand is real: 16.89% of delivered orders since launch were placed from midnight to 4 AM. Customers who tried nights also repeated: 85.72% placed at least two night orders.
2. The randomized offer increased night orders: free delivery generated 0.747 night orders per assigned user versus 0.650 in control, a +14.85% lift (95% CI +0.067 to +0.126 orders/user). But the gap narrowed across the observed weeks, from +36.6% in week 40 to 0% in week 47. The last week may be incomplete.
3. The current economics do not work: night contribution is −₹21.52 per order after rider, packaging and all enabled-store night costs, compared with +₹97.17 in daytime. Hyderabad is lowest at −₹52.14 per night order. Night AOV is also lower (₹475 vs ₹575), although night on-time delivery is higher (80.31% vs 66.58%).

**Action:** keep coverage targeted, prioritize Hyderabad and low-utilization store-nights, and test store-hour/coverage changes alongside a narrower free-delivery offer. Require positive contribution after full store-night overhead before expansion. Recheck the experiment after a complete final week and obtain eligible sessions if conversion is a decision metric.

**Main risks:** fixed cost allocation is based on the supplied cost sheet and all 56 launch nights; no raw file was supplied to independently validate cleaning counts; and a week-level novelty trend can be distorted by partial weeks. Signup-city balance looks close, but pre-treatment behavior was unavailable for a stronger randomization check.
