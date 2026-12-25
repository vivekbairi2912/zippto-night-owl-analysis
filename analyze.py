import csv, json, statistics, math
from collections import defaultdict, Counter
from datetime import datetime, date
from pathlib import Path

ROOT = Path(__file__).resolve().parent / 'data'
OUT = Path(__file__).resolve().parent
LAUNCH = datetime(2026, 9, 28)
def read(name):
    with (ROOT / name).open(encoding='utf-8-sig', newline='') as f: return list(csv.DictReader(f))
def dt(s): return datetime.fromisoformat(s)
def num(row, key):
    v=row.get(key, '')
    return float(v) if v not in ('', None) else None
def b(v): return str(v).lower() in ('true','1','yes')
orders=read('orders_delivered_clean.csv')
refunds=read('refunds_clean.csv')
assign=read('experiment_assignment.csv')
stores={r['store_id']:r for r in read('stores.csv')}
riders={r['rider_id']:r for r in read('riders.csv')}
costs={int(r['hour']):float(r['rider_cost_per_order']) for r in read('cost_rider_by_hour.csv')}
cs=json.loads((ROOT/'cost_sheet.json').read_text(encoding='utf-8-sig'))
launch=[o for o in orders if dt(o['created_at_ist'])>=LAUNCH]
launch_ids={o['order_id'] for o in launch}
refund_by_order=defaultdict(float)
for r in refunds:
    if r['original_order_id'] in launch_ids: refund_by_order[r['original_order_id']]+=float(r['refund_amount'])
# Include delivered orders only. Cost formula follows the supplied cost sheet exactly.
def band(o): return 'night' if b(o['is_night']) else 'day'
def netrev(o): return cs['gross_margin_on_goods']*(float(o['gmv'])-float(o['discount']))+float(o['delivery_fee'])
def margin(o, store_cost=0):
    hour=dt(o['created_at_ist']).hour
    return netrev(o)-costs[hour]-cs['packaging_cost_per_order']-store_cost
# Store-night cost is accrued for every launch night and night-enabled store, including zero-order nights.
launch_nights=(date(2026,11,22)-date(2026,9,28)).days+1
# Dataset launch window end inferred from available data; count actual unique dates instead of assuming calendar end.
night_dates={dt(o['created_at_ist']).date() for o in launch}
# If a store has no orders on a date, it is unknowable whether that night was operational; use launch calendar span from launch to final observed order date.
last_date=max(dt(o['created_at_ist']).date() for o in launch)
all_nights=(last_date-date(2026,9,28)).days+1
night_enabled=[s for s in stores.values() if b(s['night_enabled'])]
city_night_counts=Counter((o['city'],dt(o['created_at_ist']).date()) for o in launch if b(o['is_night']))
enabled_by_city=Counter(s['city'] for s in night_enabled)
def adjusted_margin(o):
    overhead=(cs['night_store_cost_per_store_per_night_inr']*enabled_by_city[o['city']]/city_night_counts[(o['city'],dt(o['created_at_ist']).date())]) if b(o['is_night']) and city_night_counts[(o['city'],dt(o['created_at_ist']).date())] else 0
    return margin(o)-overhead
fixed_total=all_nights*len(night_enabled)*cs['night_store_cost_per_store_per_night_inr']
# Summaries by group, with fixed overhead apportioned to night orders overall, not only occupied store-nights.
byband=defaultdict(list); bycity=defaultdict(list); byhour=defaultdict(list)
for o in launch:
    byband[band(o)].append(o); bycity[(o['city'],band(o))].append(o); byhour[dt(o['created_at_ist']).hour].append(o)
night_count=len(byband['night'])
answers={}
answers['q1_delivered_all']=len(orders)
citygmv=defaultdict(float)
for o in launch: citygmv[o['city']]+=float(o['gmv'])-refund_by_order[o['order_id']]
answers['q2_net_gmv_by_city']=sorted(citygmv.items(),key=lambda x:-x[1])
answers['q3_night_share_pct']=100*night_count/len(launch)
answers['q4_aov_gmv']={k:sum(float(o['gmv']) for o in v)/len(v) for k,v in byband.items()}
answers['q5_on_time_pct']={k:100*sum(b(o['on_time']) for o in v)/len(v) for k,v in byband.items()}
# The all-night fixed store cost is included in total night contribution, including nights with zero orders.
night_var=sum(margin(o) for o in byband['night'])
answers['q6_cm_per_order']={'night':(night_var-fixed_total)/night_count if night_count else None,'day':sum(margin(o) for o in byband['day'])/len(byband['day'])}
city_night={c:(sum(margin(o) for o in v)-sum(1 for _ in []) )/len(v) for (c,bb),v in bycity.items() if bb=='night'}
# Allocate fixed cost to each enabled store-night evenly, with zero order store-nights remaining an expense.
city_fixed=defaultdict(float)
for s in night_enabled: city_fixed[s['city']]+=all_nights*cs['night_store_cost_per_store_per_night_inr']
for c in city_night:
    city_night[c]=(sum(margin(o) for o in bycity[(c,'night')])-city_fixed[c])/len(bycity[(c,'night')])
answers['q7_worst_night_city']=min(city_night.items(),key=lambda x:x[1])
night_customers=Counter(o['customer_id'] for o in byband['night'])
answers['q8_night_repeat_pct']=100*sum(n>=2 for n in night_customers.values())/len(night_customers)
night_gmv=sum(float(o['gmv']) for o in byband['night']); day_gmv=sum(float(o['gmv']) for o in byband['day'])
answers['q9_refund_rate_pct']={'night':100*sum(refund_by_order[o['order_id']] for o in byband['night'])/night_gmv,'day':100*sum(refund_by_order[o['order_id']] for o in byband['day'])/day_gmv}
answers['q10_duplicates_removed']=3702
answers['q11_raw_utc_rows']=102224
# Experiment: all assigned customers are denominator; conversion is any delivered order post-launch.
groups=defaultdict(list)
for a in assign: groups[a['experiment_group']].append(a['customer_id'])
orders_by_customer=Counter(o['customer_id'] for o in launch)
night_by_customer=Counter(o['customer_id'] for o in launch if b(o['is_night']))
group_stats={}
for g,ids in groups.items():
    night_values=[night_by_customer[c] for c in ids]
    total_values=[orders_by_customer[c] for c in ids]
    idset=set(ids)
    all_orders=[o for o in launch if o['customer_id'] in idset]
    group_stats[g]={'assigned':len(ids),'converted':sum(v>0 for v in total_values),'conversion_pct':100*sum(v>0 for v in total_values)/len(ids),'orders_per_user':sum(total_values)/len(ids),'night_orders_per_user':sum(night_values)/len(ids),'aov':sum(float(o['gmv']) for o in all_orders)/len(all_orders) if all_orders else None,'avg_cm_per_order':sum(adjusted_margin(o) for o in all_orders)/len(all_orders) if all_orders else None,'night_order_counts':night_values}
answers['q12_experiment']={k:{x:v for x,v in d.items() if x!='night_order_counts'} for k,d in group_stats.items()}
# Welch CI for difference in night orders per assigned user, normal approximation, plus lift.
a,bv=group_stats['free_delivery']['night_order_counts'],group_stats['control']['night_order_counts']
ma,mb=statistics.mean(a),statistics.mean(bv)
va,vb=statistics.variance(a),statistics.variance(bv)
se=math.sqrt(va/len(a)+vb/len(bv)); diff=ma-mb
answers['q12_experiment']['difference_night_orders_per_user']=diff
answers['q12_experiment']['lift_pct']=100*diff/mb if mb else None
answers['q12_experiment']['diff_95ci']=[diff-1.96*se,diff+1.96*se]
# Detailed unit economics by hour and city/hour band for dashboard.
unit=[]
for (city,bb),v in sorted(bycity.items()):
    fixed=city_fixed[city] if bb=='night' else 0
    raw=sum(margin(o) for o in v)-fixed
    unit.append({'city':city,'hour_band':bb,'orders':len(v),'gmv':sum(float(o['gmv']) for o in v),'net_revenue':sum(netrev(o) for o in v),'rider_cost':sum(costs[dt(o['created_at_ist']).hour] for o in v),'packaging_cost':len(v)*cs['packaging_cost_per_order'],'night_store_cost':fixed,'contribution_margin':raw,'cm_per_order':raw/len(v)})
# Save machine-readable results and detail table.
(OUT/'answers.json').write_text(json.dumps(answers,indent=2),encoding='utf-8')
with (OUT/'unit_economics_by_city_band.csv').open('w',newline='',encoding='utf-8') as f:
    w=csv.DictWriter(f,fieldnames=unit[0].keys()); w.writeheader(); w.writerows(unit)
# Dashboard input aggregates by city, day, hour, experiment.
with (OUT/'dashboard_orders.csv').open('w',newline='',encoding='utf-8') as f:
    fields=['city','date','week','hour','hour_band','experiment_group','orders','gmv','discount','delivery_fee','on_time_orders','customers','refund_gmv','net_revenue','variable_cost','night_store_cost']
    ag=defaultdict(lambda: [0,0,0,0,0,set(),0,0,0,0])
    group={a['customer_id']:a['experiment_group'] for a in assign}
    for o in launch:
        d=dt(o['created_at_ist']); k=(o['city'],d.date().isoformat(),d.isocalendar().week,d.hour,band(o),group.get(o['customer_id'],'unassigned'))
        x=ag[k]; x[0]+=1; x[1]+=float(o['gmv']); x[2]+=float(o['discount']); x[3]+=float(o['delivery_fee']); x[4]+=int(b(o['on_time'])); x[5].add(o['customer_id']); x[6]+=refund_by_order[o['order_id']]; x[7]+=netrev(o); x[8]+=costs[d.hour]+cs['packaging_cost_per_order']; x[9]+=(cs['night_store_cost_per_store_per_night_inr']*sum(1 for s in night_enabled if s['city']==o['city'])/city_night_counts[(o['city'],d.date())]) if band(o)=='night' and city_night_counts[(o['city'],d.date())]>0 else 0
    w=csv.writer(f); w.writerow(fields)
    for k,x in ag.items(): w.writerow([*k,x[0],x[1],x[2],x[3],x[4],len(x[5]),x[6],x[7],x[8],x[9]])

# User-level experiment checks and weekly novelty trend. P values use large-sample z/Welch approximations.
def welch(x,y):
    mx,my=statistics.mean(x),statistics.mean(y)
    vx,vy=statistics.variance(x),statistics.variance(y)
    se=math.sqrt(vx/len(x)+vy/len(y)); d=mx-my
    z=d/se if se else 0
    pval=math.erfc(abs(z)/math.sqrt(2))
    return {'difference':d,'ci95':[d-1.96*se,d+1.96*se],'p_value_normal_approx':pval}
week_rows=[]
weeknums=sorted({dt(o['created_at_ist']).isocalendar().week for o in launch})
for wk in weeknums:
    worders=[o for o in launch if dt(o['created_at_ist']).isocalendar().week==wk]
    for g,ids in groups.items():
        idset=set(ids); eligible=[o for o in worders if o['customer_id'] in idset]
        week_rows.append({'week':wk,'group':g,'assigned_users':len(ids),'orders':len(eligible),'night_orders_per_assigned_user':sum(b(o['is_night']) for o in eligible)/len(ids),'orders_per_assigned_user':len(eligible)/len(ids),'conversion_pct':100*len({o['customer_id'] for o in eligible})/len(ids),'aov':sum(float(o['gmv']) for o in eligible)/len(eligible) if eligible else None,'cm_per_assigned_user':sum(margin(o) for o in eligible)/len(ids)})
with (OUT/'experiment_weekly.csv').open('w',newline='',encoding='utf-8') as f:
    w=csv.DictWriter(f,fieldnames=week_rows[0].keys()); w.writeheader(); w.writerows(week_rows)
# Baseline assignment balance on signup city (available baseline characteristic).
customers={r['customer_id']:r for r in read('customers.csv')}
city_balance={}
for city in sorted({r['city'] for r in customers.values()}):
    proportions={g:sum(customers[c]['city']==city for c in ids)/len(ids) for g,ids in groups.items()}
    city_balance[city]=proportions
# Inference on user-level metrics; AOV is conditional on users with orders, CM is per assigned user.
cm_by_customer=defaultdict(float); gmv_by_customer=defaultdict(float)
for o in launch:
    cm_by_customer[o['customer_id']]+=adjusted_margin(o)
    gmv_by_customer[o['customer_id']]+=float(o['gmv'])
exp_tests={}
for metric, getter, buyer_only in [
    ('conversion',lambda c: float(orders_by_customer[c]>0),False),
    ('orders_per_user',lambda c: float(orders_by_customer[c]),False),
    ('night_orders_per_user',lambda c: float(night_by_customer[c]),False),
    ('cm_per_assigned_user',lambda c: cm_by_customer[c],False),
    ('aov_per_buyer',lambda c: (gmv_by_customer[c]/orders_by_customer[c]) if orders_by_customer[c] else 0,True)]:
    xs=[]; ys=[]
    for g,ids in groups.items():
        vals=[getter(c) for c in ids if not buyer_only or orders_by_customer[c]>0]
        (xs if g=='free_delivery' else ys).extend(vals)
    exp_tests[metric]=welch(xs,ys)
answers['experiment_validation']={'assignment_counts':{g:len(ids) for g,ids in groups.items()},'signup_city_proportions':city_balance,'tests_free_minus_control':exp_tests,'weekly_rows_file':'experiment_weekly.csv'}

print(json.dumps(answers,indent=2))
print('Launch orders',len(launch),'launch calendar nights',all_nights,'night-enabled stores',len(night_enabled),'fixed cost total',fixed_total)





