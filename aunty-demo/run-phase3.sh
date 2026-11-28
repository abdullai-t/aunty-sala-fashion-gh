#!/bin/bash
# Phase 3: real checkout, payment and expiry functions. Prepared input.
set -e
dir="$(cd "$(dirname "$0")" && pwd)"
docker exec -i supabase_db_aunty-sala-fashion-gh psql -U postgres < "$dir/demo-phase3.sql"
