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
    # Check licence against allowed list
    allowed = source.get("allowed_licences", ["CC-BY-4.0"])
    declared = source.get("license", "")
    # Normalize for comparison: remove spaces, hyphens, version suffixes
    def norm(s: str) -> str:
        return s.replace(" ", "").replace("-", "").replace(".", "").lower()
    declared_norm = norm(declared)
    if not any(norm(allowed_lic) in declared_norm for allowed_lic in allowed):
        raise PermissionError(
            f"Dataset licence '{declared}' not in allowed licences: {allowed}"
        )
    return source


def download_zip(source: dict, accept_license: bool) -> Path:
    """Download and extract a ZIP archive (UCI format)."""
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
        "doi": source.get("doi", ""),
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
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Downloaded {source['id']} to {source_dir}")
    print(f"Archive SHA-256: {manifest['archive_sha256']}")
    print(f"Extracted SHA-256: {manifest['extracted_sha256']}")
    return extracted


def download_csv(source: dict, accept_license: bool) -> list[Path]:
    """Download pinned CSV files (Scam Shield format)."""
    if not accept_license:
        raise PermissionError("Pass --accept-license after reviewing the source licence and attribution.")

    source_dir = RAW / source["id"]
    source_dir.mkdir(parents=True, exist_ok=True)

    base_url = source["file_base_url"]
    if not base_url.startswith("https://"):
        raise ValueError("File base URL must use HTTPS.")

    files = source["files"]
    max_bytes = source.get("max_download_bytes", MAX_DOWNLOAD_BYTES)
    total_bytes = 0
    downloaded_files = []
    manifest_entries = []

    for file_spec in files:
        file_name = file_spec["path"]
        file_url = base_url + file_name
        output_path = source_dir / file_name

        request = urllib.request.Request(
            file_url,
            headers={"User-Agent": "NocapAI-DatasetPipeline/1.0"}
        )
        file_bytes = 0
        try:
            with urllib.request.urlopen(request, timeout=45) as response, output_path.open("wb") as output:
                final_url = response.geturl()
                if not final_url.startswith("https://"):
                    raise ValueError(f"Refusing non-HTTPS redirect for {file_name}.")
                while True:
                    chunk = response.read(1024 * 1024)
                    if not chunk:
                        break
                    file_bytes += len(chunk)
                    if file_bytes > max_bytes:
                        raise ValueError(f"File {file_name} exceeds per-file safety limit ({max_bytes} bytes).")
                    output.write(chunk)
        except Exception:
            output_path.unlink(missing_ok=True)
            raise

        if output_path.stat().st_size == 0:
            output_path.unlink(missing_ok=True)
            raise ValueError(f"Downloaded file {file_name} is empty.")

        total_bytes += file_bytes
        if total_bytes > max_bytes:
            raise ValueError(f"Total download exceeds corpus safety limit ({max_bytes} bytes).")

        sha256 = sha256_file(output_path)
        manifest_entries.append({
            "file": file_name,
            "url": file_url,
            "final_url": final_url,
            "bytes": file_bytes,
            "sha256": sha256,
            "expected_rows": file_spec.get("expected_rows"),
            "split": file_spec.get("split"),
        })
        downloaded_files.append(output_path)
        print(f"Downloaded {file_name} ({file_bytes} bytes, SHA-256: {sha256})")

    # Write combined manifest
    manifest = {
        "source_id": source["id"],
        "source_url": source["url"],
        "landing_page": source.get("landing_page", ""),
        "doi": source.get("doi", ""),
        "revision": source.get("revision", ""),
        "full_commit_sha": source.get("full_commit_sha", ""),
        "declared_license": source["license"],
        "attribution": source["attribution"],
        "retrieved_at_utc": datetime.now(timezone.utc).isoformat(),
        "total_bytes": total_bytes,
        "files": manifest_entries,
    }
    (source_dir / "download_manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Downloaded {source['id']} to {source_dir}")
    print(f"Total bytes: {total_bytes}")
    for entry in manifest_entries:
        print(f"  {entry['file']}: {entry['bytes']} bytes, SHA-256: {entry['sha256']}")
    return downloaded_files


def download_parquet(source: dict, accept_license: bool) -> list[Path]:
    """Download pinned Parquet files (Hugging Face format)."""
    if not accept_license:
        raise PermissionError("Pass --accept-license after reviewing the source licence and attribution.")

    source_dir = RAW / source["id"]
    source_dir.mkdir(parents=True, exist_ok=True)

    base_url = source["file_base_url"]
    if not base_url.startswith("https://"):
        raise ValueError("File base URL must use HTTPS.")

    files = source["files"]
    max_bytes = source.get("max_download_bytes", MAX_DOWNLOAD_BYTES)
    total_bytes = 0
    downloaded_files = []
    manifest_entries = []

    for file_spec in files:
        file_name = file_spec["path"]
        file_url = base_url + file_name
        output_path = source_dir / file_name

        # Ensure parent directory exists
        output_path.parent.mkdir(parents=True, exist_ok=True)

        request = urllib.request.Request(
            file_url,
            headers={"User-Agent": "NocapAI-DatasetPipeline/1.0"}
        )
        file_bytes = 0
        try:
            with urllib.request.urlopen(request, timeout=45) as response, output_path.open("wb") as output:
                final_url = response.geturl()
                if not final_url.startswith("https://"):
                    raise ValueError(f"Refusing non-HTTPS redirect for {file_name}.")
                while True:
                    chunk = response.read(1024 * 1024)
                    if not chunk:
                        break
                    file_bytes += len(chunk)
                    if file_bytes > max_bytes:
                        raise ValueError(f"File {file_name} exceeds per-file safety limit ({max_bytes} bytes).")
                    output.write(chunk)
        except Exception:
            output_path.unlink(missing_ok=True)
            raise

        if output_path.stat().st_size == 0:
            output_path.unlink(missing_ok=True)
            raise ValueError(f"Downloaded file {file_name} is empty.")

        total_bytes += file_bytes
        if total_bytes > max_bytes:
            raise ValueError(f"Total download exceeds corpus safety limit ({max_bytes} bytes).")

        sha256 = sha256_file(output_path)
        manifest_entries.append({
            "file": file_name,
            "url": file_url,
            "final_url": final_url,
            "bytes": file_bytes,
            "sha256": sha256,
            "expected_rows": file_spec.get("expected_rows"),
            "split": file_spec.get("split"),
        })
        downloaded_files.append(output_path)
        print(f"Downloaded {file_name} ({file_bytes} bytes, SHA-256: {sha256})")

    # Write combined manifest
    manifest = {
        "source_id": source["id"],
        "source_url": source["url"],
        "landing_page": source.get("landing_page", ""),
        "doi": source.get("doi", ""),
        "revision": source.get("revision", ""),
        "full_commit_sha": source.get("full_commit_sha", ""),
        "declared_license": source["license"],
        "attribution": source["attribution"],
        "retrieved_at_utc": datetime.now(timezone.utc).isoformat(),
        "total_bytes": total_bytes,
        "files": manifest_entries,
    }
    (source_dir / "download_manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Downloaded {source['id']} to {source_dir}")
    print(f"Total bytes: {total_bytes}")
    for entry in manifest_entries:
        print(f"  {entry['file']}: {entry['bytes']} bytes, SHA-256: {entry['sha256']}")
    return downloaded_files


def download(source: dict, accept_license: bool) -> Path | list[Path]:
    """Route to appropriate downloader based on format."""
    fmt = source.get("format", "zip")
    if fmt == "zip":
        return download_zip(source, accept_license)
    elif fmt == "csv":
        return download_csv(source, accept_license)
    elif fmt == "parquet":
        return download_parquet(source, accept_license)
    else:
        raise ValueError(f"Unsupported format: {fmt}")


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