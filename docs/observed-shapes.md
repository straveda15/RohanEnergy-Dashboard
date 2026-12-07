# Observed response shapes (2026-12-02T11:23:35.320970, http://127.0.0.1:8100/)

## error(401)
```
ok: b
error: s
```

## error(login)
```
ok: b
error: s
```

## auth.login
```
ok: b
user: m
csrf: s
```

## auth.login.user
```
username: s
role: s
label: s
filter: null
hidden_cols: l
hidden_pages: l
org: null
ros: l
level: s
sales_areas: l
```

## auth.check
```
ok: b
user: m
csrf: s
```

## orders.meta
```
ok: b
me: m
outlet: null
zones: m
zone_ros: m
sheet_zones: m
state_ro: m
state_zones: m
items: l
products: l
brands: m
foc: l
foc_info: l
litres_per_ea: i
min_order: m
prices: l
perms: m
stock: l
stock_enabled: b
pod: m
receipt: m
outlets_loaded: i
approvers: l
counts: m
awaiting: m
month: m
ret: m
```

## orders.meta.me
```
email: s
mobile: s
org: s
org_name: s
role_name: s
username: s
label: s
kind: s
zone: null
zones: l
ros: l
level: s
sap_code: s
sales_areas: l
hsuper: b
ast: l
```

## orders.meta.perms
```
hpcl_edit_rates: b
auto_invoice: b
hpcl_receipt: b
payment_step: b
hpcl_tax_invoice: b
ret_rohan_admin: b
ret_rohan_zone: b
ret_rohan_regional: b
ret_hpcl_admin: b
ret_hpcl_zone: b
ret_hpcl_regional: b
by: s
at: s
```

## orders.meta.min_order
```
ea: i
by: s
at: s
ctn: i
ctn_by: s
ctn_at: s
max: i
```

## orders.meta.receipt
```
max_bytes: i
types: l
required: b
```

## order
```
id: i
status: s
order_date: s
zone: s
state: s
ro: s
ro_code: s
outlet: s
district: s
sales_area: s
outlet_address: s
outlet_phone: s
outlet_pincode: s
outlet_gstin: s
outlet_pan: s
invoice_name: s
invoice_address: s
invoice_state: s
invoice_pan: s
invoice_gstin: s
remarks: s
total_ea: i
total_vol: i
created_by: s
created_by_name: s
created_at: s
updated_at: s
submitted_at: s
decided_by: s
decided_by_name: s
decided_at: s
review_comment: null
delivery_stage: s
voucher_no: null
doc_type: s
doc_token: null
invoice_no: null
invoice_mode: s
invoice_edits: null
placed_role: null
has_receipt: b
has_invoice_file: b
decided_org: s
ref: s
sap_code: s
approvers_label: s
tax_inv: b
pay: null
items: l
direct: b
ret: null
can_decide: b
```

## order.items[]
```
item: s
ea: i
vol: i
rate: null
gst: null
foc: i
paid: null
```

## orders.get.order
```
id: i
status: s
order_date: s
zone: s
state: s
ro: s
ro_code: s
outlet: s
district: s
sales_area: s
outlet_address: s
outlet_phone: s
outlet_pincode: s
outlet_gstin: s
outlet_pan: s
invoice_name: s
invoice_address: s
invoice_state: s
invoice_pan: s
invoice_gstin: s
remarks: s
total_ea: i
total_vol: i
created_by: s
created_by_name: s
created_at: s
updated_at: s
submitted_at: s
decided_by: s
decided_by_name: s
decided_at: s
review_comment: null
delivery_stage: s
voucher_no: null
doc_type: s
doc_token: null
invoice_no: null
invoice_mode: s
invoice_edits: null
placed_role: null
has_receipt: b
has_invoice_file: b
decided_org: s
ref: s
sap_code: s
approvers_label: s
tax_inv: b
pay: null
items: l
direct: b
ret: null
can_decide: b
events: l
pod: null
receipt: null
invoice_file: null
approvers: l
```

## orders.get.order.events[]
```
action: s
from_status: null
to_status: s
username: s
user_label: s
org: null
comment: s
created_at: s
```

## orders.history
```
ok: b
events: l
```

## orders.profile
```
ok: b
profile: m
```

## orders.profile.profile
```
name: s
username: s
org_name: s
role_name: s
email: s
mobile: s
created_by: s
password_changed: m
zones: l
regions: l
states: l
scope_note: s
sap_count: i
```

## orders.return_list
```
ok: b
returns: l
can_decide: b
```

## orders.sap_list
```
ok: b
rows: l
total: i
page: i
pages: i
per: i
can_edit: b
scope: m
edit_regions: l
```

## error(403)
```
ok: b
error: s
```

## orders.outlet
```
ok: b
found: b
allowed: b
outlet: m
```

## error(422)
```
ok: b
error: s
fields: m
```

## orders.save
```
ok: b
order: m
submitted: b
```

