#!/usr/bin/env python3
"""Run the glutamine biology contrasts on M607 + M437, compute concordance, dump JSON."""
import json, time, urllib.request

API = "http://localhost:8001"
OUT = "/tmp/claude-1000/-home-anita-Documents-SMC-SuperPathway-Analysis/4b385264-0a0d-46c5-ad4a-ed58d15a1be3/scratchpad"


def call(path, payload=None, token=None, method=None):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(API + path, data=data, method=method or ("POST" if data else "GET"))
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    with urllib.request.urlopen(req, timeout=300) as r:
        return json.loads(r.read().decode())


token = call("/auth/login", {"email": "admin@aol.com", "password": "password"})["token"]
print("authenticated")

# Stage both demo datasets -> staged counts/sampleinfo filenames.
m607 = call("/demo/stage", {"dataset_id": "smc-m607-e081"}, token)
m437 = call("/demo/stage", {"dataset_id": "smc-m437-e117"}, token)
print("staged both datasets")

# ── contrasts to run (case, control, group_name, dataset params) ─────────────
COMMON607 = dict(gene_col="Unnamed: 0", species="mouse", reactome_ver="V95",
                 padj_thresh=0.05, sample_info_filename=m607["sample_info_filename"],
                 sample_id_col="sample v2", covariates=[], filename=m607["counts_filename"])
COMMON437 = dict(gene_col="Unnamed: 0", species="mouse", reactome_ver="V95",
                 padj_thresh=0.05, sample_info_filename=m437["sample_info_filename"],
                 sample_id_col="sample", covariates=[], filename=m437["counts_filename"])

RUNS = [
    # key, case, control, group_name, common
    ("m607_fibGln", ["B1", "B2", "B3", "B4"], ["A1", "A2", "A3", "A4"],
     "BIO M607 fibrotic +Gln", COMMON607),
    ("m607_fibNoGln", ["E1", "E2", "E3", "E4"], ["C1", "C2", "C3", "C4"],
     "BIO M607 fibrotic -Gln", COMMON607),
    ("m437_fibGln", ["B1_M", "B2_M", "B3_M", "B4_M"], ["H1_M", "H2_M", "H3_M", "H4_M"],
     "BIO M437 fibrotic +Gln 48h", COMMON437),
    ("m437_fibNoGln", ["B5_M", "B6_M", "B7_M", "B8_M"], ["H5_M", "H6_M", "H7_M", "H8_M"],
     "BIO M437 fibrotic -Gln 48h", COMMON437),
]

jobs = {}
for key, case, ctrl, name, common in RUNS:
    payload = dict(common, group_name=name, case_samples=case, control_samples=ctrl)
    job = call("/counts/run", payload, token)
    jobs[key] = job["id"]
    print(f"  started {key} -> job {job['id']} ({name})")

# ── wait for all ─────────────────────────────────────────────────────────────
print("waiting for DESeq2 + enrichment...")
done = {}
deadline = time.time() + 1800
while len(done) < len(jobs) and time.time() < deadline:
    time.sleep(8)
    for key, jid in jobs.items():
        if key in done:
            continue
        st = call(f"/analysis/{jid}/status", token=token)
        if st["status"] in ("complete", "error"):
            done[key] = st["status"]
            print(f"  {key} (job {jid}) -> {st['status']}")

# ── pull results for the fibrotic-signature figures ──────────────────────────
for key in ("m607_fibGln", "m437_fibGln"):
    res = call(f"/analysis/{jobs[key]}/results", token=token)
    json.dump(res, open(f"{OUT}/bio_{key}_results.json", "w"))
    print(f"  saved results: bio_{key}_results.json")

# ── concordance within each dataset (+Gln vs -Gln fibrotic response) ──────────
for label, kx, ky in [("m607", "m607_fibGln", "m607_fibNoGln"),
                      ("m437", "m437_fibGln", "m437_fibNoGln")]:
    conc = call("/analysis/gene-concordance/membership",
                {"job_x_id": jobs[kx], "job_y_id": jobs[ky]}, token)
    json.dump(conc, open(f"{OUT}/bio_{label}_concordance.json", "w"))
    o = conc.get("overall", {})
    print(f"  {label} concordance: pct={o.get('pct_concordant')}, mean_gcs={o.get('mean_gcs')}, "
          f"n_shared={o.get('n_shared')}, super_pathways={len(conc.get('super_pathways', []))}")

json.dump(jobs, open(f"{OUT}/bio_jobs.json", "w"))
print("DONE. jobs:", jobs)
