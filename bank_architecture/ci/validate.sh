#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python tools/static_check.py
cd dbt
dbt deps
dbt parse --profiles-dir . --target ci
