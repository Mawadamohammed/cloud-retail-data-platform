"""Validate raw Olist files in Bronze (ADLS Gen2) and write an ingestion log.

Local (original CSVs in one flat folder):
  python validate_ingestion.py --mode local --path C:\\Users\\HI-55\\olist_raw --batch-date 2026-01-01

Cloud (01-raw/<group>/ on stretaildatalake01):
  Option A, SAS token:  $env:AZURE_SAS = "<token>"
  Option B, your Azure login (needs a Storage Blob Data Reader role): az login
  python validate_ingestion.py --mode cloud --batch-date 2026-01-01
"""
import argparse, io, json, os
import datetime as dt
import pandas as pd

ACCOUNT, CONTAINER = "stretaildatalake01", "retail-data"

# file -> (group folder under 01-raw, expected rows)
FILES = {
    "olist_orders_dataset.csv":              ("sales",     99441),
    "olist_order_items_dataset.csv":         ("sales",     112650),
    "olist_order_payments_dataset.csv":      ("sales",     103886),
    "olist_products_dataset.csv":            ("products",  32951),
    "product_category_name_translation.csv": ("products",  71),
    "olist_customers_dataset.csv":           ("customers", 99441),
    "olist_sellers_dataset.csv":             ("stores",    3095),
    "olist_geolocation_dataset.csv":         ("pending",   1000163),
    "olist_order_reviews_dataset.csv":       ("pending",   99224),
}

ap = argparse.ArgumentParser()
ap.add_argument("--mode", choices=["local", "cloud"], default="local")
ap.add_argument("--path", help="local folder that holds the CSV files")
ap.add_argument("--batch-date", required=True,
                help="YYYY-MM-DD, must match BATCH_DATE in the Silver notebooks")
args = ap.parse_args()
dt.datetime.strptime(args.batch_date, "%Y-%m-%d")  # fail early on a bad format

if args.mode == "cloud":
    from azure.storage.blob import ContainerClient
    sas = os.environ.get("AZURE_SAS", "").lstrip("?")
    if sas:
        cred = sas
    else:
        from azure.identity import DefaultAzureCredential
        cred = DefaultAzureCredential()
    cc = ContainerClient(f"https://{ACCOUNT}.blob.core.windows.net", CONTAINER, credential=cred)

def location(name):
    group = FILES[name][0]
    return f"01-raw/{group}/{name}"

def load(name):
    if args.mode == "local":
        return pd.read_csv(os.path.join(args.path, name))
    data = cc.get_blob_client(location(name)).download_blob().readall()
    return pd.read_csv(io.BytesIO(data))

now = dt.datetime.now(dt.timezone.utc)
run_id = now.strftime("%Y%m%dT%H%M%SZ")
log = []

for name, (group, expected) in FILES.items():
    try:
        rows = len(load(name))
        status = "SUCCESS" if rows == expected else "MISMATCH"
    except Exception as e:
        rows, status = None, f"FAILED: {type(e).__name__}"
    log.append({
        "run_id": run_id,
        "batch_date": args.batch_date,
        "file": name,
        "group": group,
        "location": location(name) if args.mode == "cloud" else "local",
        "source": "Kaggle - Olist Brazilian E-Commerce",
        "mode": args.mode,
        "expected_rows": expected,
        "actual_rows": rows,
        "status": status,
        "checked_at_utc": now.isoformat(),
    })
    print(f"{name:45} {group:10} {rows!s:>10}  {status}")

out_dir = os.path.dirname(os.path.abspath(__file__))
out_file = os.path.join(out_dir, f"ingestion_log_{run_id}.json")
with open(out_file, "w", encoding="utf-8") as f:
    json.dump(log, f, indent=2)
print("log saved:", out_file)

failed = [r for r in log if r["status"] != "SUCCESS"]
raise SystemExit(1 if failed else 0)