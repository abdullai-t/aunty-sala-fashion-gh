#!/bin/bash
# Phase 1: reproduce the problem. Prepared input, run from the project folder.
set -e
dir="$(cd "$(dirname "$0")" && pwd)"
docker exec -i supabase_db_aunty-sala-fashion-gh psql -U postgres < "$dir/demo-phase1.sql"
