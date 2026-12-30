#!/usr/bin/env bash
# Parse one JSON value, rejecting unknown combinations before any cloud job.
set -euo pipefail
targets=$(jq -cse 'if length == 1 then .[0] else error("Expected one environment list") end' <<< "${TF_ENVIRONMENTS:-[]}")
case "$targets" in
  '[]') echo 'mode=validate' ;;
  '["prod"]') echo 'mode=direct' ;;
  '["dev"]') echo 'mode=dev' ;;
  '["dev","qa"]') echo 'mode=qa' ;;
  '["dev","qa","prod"]') echo 'mode=staged' ;;
  *) echo "::error::Unsupported TF_ENVIRONMENTS configuration" >&2; exit 1 ;;
esac
