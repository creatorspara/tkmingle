"""
TKMingle — Academic Question Banks Catalog & Supabase Storage Uploader

Scans V:\\Hi\\Question_Papers (788 PDFs across 4 departments, 2023 & 2024 schemes),
normalizes department/scheme/semester/course metadata, generates clean ASCII storage
keys, and uploads files + metadata into Supabase (`question-banks` bucket and
`public.question_banks` table).

Usage:
  1. Dry-run & export SQL seed:
     python scripts/upload_question_banks.py --export-sql scripts/question_banks_seed.sql

  2. Upload all 788 PDFs + upsert metadata to Supabase Storage:
     $env:SUPABASE_SERVICE_ROLE_KEY="your-service-role-key"
     python scripts/upload_question_banks.py
"""

import argparse
import concurrent.futures
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

SUPABASE_URL = os.environ.get("SUPABASE_URL", "https://mwwjuibehscukzueykjc.supabase.co").rstrip("/")
BUCKET_NAME = "question-banks"
DEFAULT_SOURCE_DIR = r"V:\Hi\Question_Papers"

DEPT_DISPLAY_NAMES = {
    "Artificial_Intelligence_CSE_AI": "Artificial Intelligence (CSE AI)",
    "Chemical_Engineering": "Chemical Engineering",
    "Civil_Engineering": "Civil Engineering",
    "Computer_Science_and_Engineering": "Computer Science & Engineering",
}


def sanitize_key_part(value: str) -> str:
    cleaned = re.sub(r"[^A-Za-z0-9._-]+", "_", value).strip("_")
    cleaned = re.sub(r"_+", "_", cleaned)
    return cleaned or "file"


def parse_pdf_entry(root_dir: str, full_path: str) -> dict:
    rel = os.path.relpath(full_path, root_dir)
    parts = rel.replace("\\", "/").split("/")
    # Expected: <Department>/<Scheme>/<Semester>/<File.pdf>
    raw_dept = parts[0] if len(parts) > 0 else "General"
    raw_scheme = parts[1] if len(parts) > 1 else "2024_Scheme"
    raw_sem = parts[2] if len(parts) > 2 else "Semester_1"
    orig_file = parts[-1]

    department = DEPT_DISPLAY_NAMES.get(raw_dept, raw_dept.replace("_", " "))
    scheme = raw_scheme.replace("_", " ")
    semester = raw_sem.replace("_", " ")

    stem = os.path.splitext(orig_file)[0]
    stem_no_suffix = re.sub(r"_?Question_Bank$", "", stem, flags=re.IGNORECASE)

    # Extract course code prefix (e.g., 23CST105 or 23ESL109_23ESL209)
    m = re.match(r"^((?:\d{2}[A-Z]{2,4}\d{3}(?:_\d{2}[A-Z]{2,4}\d{3})*))_?(.*)$", stem_no_suffix)
    if m:
        course_code = m.group(1).replace("_", " / ")
        raw_name = m.group(2)
    else:
        tokens = stem_no_suffix.split("_", 1)
        course_code = tokens[0]
        raw_name = tokens[1] if len(tokens) > 1 else tokens[0]

    course_name = re.sub(r"[●•]+", " ", raw_name).replace("_", " ").strip()
    course_name = re.sub(r"\s+", " ", course_name) or course_code

    safe_parts = [sanitize_key_part(p) for p in parts[:-1]]
    safe_file = sanitize_key_part(os.path.splitext(orig_file)[0])[:110] + ".pdf"
    storage_path = "/".join(safe_parts + [safe_file])

    return {
        "full_path": full_path,
        "department": department,
        "scheme": scheme,
        "semester": semester,
        "course_code": course_code,
        "course_name": course_name,
        "file_name": orig_file,
        "storage_path": storage_path,
        "size_bytes": os.path.getsize(full_path),
    }


def scan_question_papers(source_dir: str) -> list[dict]:
    entries = []
    seen_paths = set()
    for root, _, files in os.walk(source_dir):
        for f in sorted(files):
            if not f.lower().endswith(".pdf"):
                continue
            entry = parse_pdf_entry(source_dir, os.path.join(root, f))
            # Ensure strictly unique storage_path even after ASCII sanitization
            sp = entry["storage_path"]
            if sp in seen_paths:
                base, ext = os.path.splitext(sp)
                idx = 2
                while f"{base}_{idx}{ext}" in seen_paths:
                    idx += 1
                sp = f"{base}_{idx}{ext}"
                entry["storage_path"] = sp
            seen_paths.add(sp)
            entries.append(entry)
    return entries


def sql_escape(val: str) -> str:
    return "'" + val.replace("'", "''") + "'"


def export_sql(entries: list[dict], out_path: str) -> None:
    lines = [
        "-- Auto-generated catalog seed for public.question_banks",
        "INSERT INTO public.question_banks (department, scheme, semester, course_code, course_name, file_name, storage_path, size_bytes)",
        "VALUES",
    ]
    values = []
    for e in entries:
        values.append(
            f"({sql_escape(e['department'])}, {sql_escape(e['scheme'])}, {sql_escape(e['semester'])}, "
            f"{sql_escape(e['course_code'])}, {sql_escape(e['course_name'])}, {sql_escape(e['file_name'])}, "
            f"{sql_escape(e['storage_path'])}, {e['size_bytes']})"
        )
    lines.append(",\n".join(values))
    lines.append(
        "ON CONFLICT (storage_path) DO UPDATE SET\n"
        "  department = EXCLUDED.department,\n"
        "  scheme = EXCLUDED.scheme,\n"
        "  semester = EXCLUDED.semester,\n"
        "  course_code = EXCLUDED.course_code,\n"
        "  course_name = EXCLUDED.course_name,\n"
        "  file_name = EXCLUDED.file_name,\n"
        "  size_bytes = EXCLUDED.size_bytes;"
    )
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines))
    print(f"Exported {len(entries)} rows to {out_path}")


def upload_one_pdf(entry: dict, service_key: str) -> tuple[bool, str]:
    encoded_path = urllib.parse.quote(entry["storage_path"], safe="/")
    url = f"{SUPABASE_URL}/storage/v1/object/{BUCKET_NAME}/{encoded_path}"
    with open(entry["full_path"], "rb") as fh:
        data = fh.read()

    req = urllib.request.Request(
        url,
        data=data,
        method="POST",
        headers={
            "Authorization": f"Bearer {service_key}",
            "apikey": service_key,
            "Content-Type": "application/pdf",
            "x-upsert": "true",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return resp.status in (200, 201), entry["storage_path"]
    except urllib.error.HTTPError as err:
        return False, f"{entry['storage_path']} -> HTTP {err.code}: {err.read().decode('utf-8', 'ignore')}"
    except Exception as ex:
        return False, f"{entry['storage_path']} -> {ex}"


def upsert_metadata_batch(entries: list[dict], service_key: str) -> None:
    url = f"{SUPABASE_URL}/rest/v1/question_banks?on_conflict=storage_path"
    batch_size = 100
    for i in range(0, len(entries), batch_size):
        chunk = [
            {
                "department": e["department"],
                "scheme": e["scheme"],
                "semester": e["semester"],
                "course_code": e["course_code"],
                "course_name": e["course_name"],
                "file_name": e["file_name"],
                "storage_path": e["storage_path"],
                "size_bytes": e["size_bytes"],
            }
            for e in entries[i : i + batch_size]
        ]
        headers = {
            "apikey": service_key,
            "Content-Type": "application/json",
            "Prefer": "resolution=merge-duplicates",
        }
        if not service_key.startswith("sb_"):
            headers["Authorization"] = f"Bearer {service_key}"
        req = urllib.request.Request(
            url,
            data=json.dumps(chunk).encode("utf-8"),
            method="POST",
            headers=headers,
        )
        with urllib.request.urlopen(req, timeout=30) as resp:
            if resp.status not in (200, 201):
                raise RuntimeError(f"Metadata upsert failed: HTTP {resp.status}")
    print(f"Upserted {len(entries)} metadata rows into public.question_banks.")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", default=DEFAULT_SOURCE_DIR)
    parser.add_argument("--export-sql", default=None)
    parser.add_argument("--workers", type=int, default=12)
    args = parser.parse_args()

    if not os.path.isdir(args.source):
        print(f"ERROR: Source directory not found: {args.source}", file=sys.stderr)
        return 1

    entries = scan_question_papers(args.source)
    print(f"Scanned {len(entries)} PDFs ({sum(e['size_bytes'] for e in entries) / 1024 / 1024:.2f} MB total).")

    if args.export_sql:
        export_sql(entries, args.export_sql)
        return 0

    service_key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    if not service_key:
        print(
            "ERROR: SUPABASE_SERVICE_ROLE_KEY environment variable is required to upload to private bucket.\n"
            "Set it with: $env:SUPABASE_SERVICE_ROLE_KEY='your-service-role-key'",
            file=sys.stderr,
        )
        return 1

    ok = 0
    failed = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [pool.submit(upload_one_pdf, e, service_key) for e in entries]
        for idx, fut in enumerate(concurrent.futures.as_completed(futures), 1):
            success, msg = fut.result()
            if success:
                ok += 1
            else:
                failed.append(msg)
            if idx % 100 == 0 or idx == len(entries):
                print(f"Upload progress: {idx}/{len(entries)} (ok={ok}, failed={len(failed)})")

    if failed:
        print("Sample failures:", failed[:5], file=sys.stderr)
        return 1

    upsert_metadata_batch(entries, service_key)
    print("All 788 Question Bank PDFs uploaded and cataloged successfully!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
