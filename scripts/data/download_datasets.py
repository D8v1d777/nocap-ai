#!/usr/bin/env python3
"""Download only explicitly approved datasets; raw data is never committed to Git."""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import sys
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REGISTRY = ROOT / "dataset_sources.json"
RAW = ROOT / ".training-data" / "raw"
MAX_DOWNLOAD_BYTES = 100 * 1024 * 1024


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_source(source_id: str) -> dict:
    registry = json.loads(REGISTRY.read_text(encoding="utf-8"))
    matches = [item for item in registry["sources"] if item["id"] == source_id]
    if len(matches) != 1:
        raise ValueError(f"Unknown or duplicate dataset source: {source_id}")
    source = matches[0]
    if source.get("status") != "approved_for_download":
        raise PermissionError(
            f"{source_id} is not approved for automated download: "
            f"{source.get('reason', 'manual review required')}"
        )
    if source.get("license") != "CC-BY-4.0":
        raise PermissionError("Dataset licence is not on the explicit download allow-list.")
    return source


def download(source: dict, accept_license: bool) -> Path:
    if not accept_license:
        raise PermissionError("Pass --accept-license after reviewing the source licence and attribution.")
    source_dir = RAW / source["id"]
    source_dir.mkdir(parents=True, exist_ok=True)
    archive = source_dir / "source.zip"
    request = urllib.request.Request(
        source["url"],
        headers={"User-Agent": "NocapAI-DatasetPipeline/1.0"}
    )
    total = 0
    try:
        with urllib.request.urlopen(request, timeout=45) as response, archive.open("wb") as output:
            final_url = response.geturl()
            if not final_url.startswith("https://"):
                raise ValueError("Refusing non-HTTPS download redirect.")
            while True:
                chunk = response.read(1024 * 1024)
                if not chunk:
                    break
                total += len(chunk)
                if total > MAX_DOWNLOAD_BYTES:
                    raise ValueError(f"Download exceeds safety limit ({MAX_DOWNLOAD_BYTES} bytes).")
                output.write(chunk)
    except Exception:
        archive.unlink(missing_ok=True)
        raise

    if not zipfile.is_zipfile(archive):
        archive.unlink(missing_ok=True)
        raise ValueError("Downloaded payload is not a ZIP archive.")
    with zipfile.ZipFile(archive) as zf:
        names = zf.namelist()
        member = source["member"]
        if member not in names:
            archive.unlink(missing_ok=True)
            raise ValueError(f"Expected archive member {member!r}; found {names[:20]!r}.")
        info = zf.getinfo(member)
        if info.file_size > MAX_DOWNLOAD_BYTES:
            archive.unlink(missing_ok=True)
            raise ValueError("Expected dataset member exceeds safety limit.")
        extracted = source_dir / member
        with zf.open(info) as src, extracted.open("wb") as dst:
            shutil.copyfileobj(src, dst)
    manifest = {
        "source_id": source["id"],
        "source_url": source["url"],
        "landing_page": source["landing_page"],
        "doi": source["doi"],
        "declared_license": source["license"],
        "attribution": source["attribution"],
        "retrieved_at_utc": datetime.now(timezone.utc).isoformat(),
        "archive_sha256": sha256_file(archive),
        "archive_bytes": archive.stat().st_size,
        "extracted_file": extracted.name,
        "extracted_sha256": sha256_file(extracted),
        "extracted_bytes": extracted.stat().st_size,
    }
    (source_dir / "download_manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\\n", encoding="utf-8"
    )
    print(f"Downloaded {source['id']} to {source_dir}")
    print(f"Archive SHA-256: {manifest['archive_sha256']}")
    print(f"Extracted SHA-256: {manifest['extracted_sha256']}")
    return extracted


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, help="Dataset source ID from dataset_sources.json")
    parser.add_argument("--accept-license", action="store_true",
                        help="Confirm you reviewed the source licence and attribution requirements.")
    args = parser.parse_args()
    try:
        source = load_source(args.source)
        download(source, args.accept_license)
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
