#!/bin/bash
# SKY: waits until a job of this workflow run has uploaded an artifact, so the build jobs can start
# without `needs` and fetch it only when they get to it. Usage: sky-wait-artifact.sh <artifact> <job name prefix>
set -uo pipefail
ART="$1"; JOB="$2"
API="repos/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
for i in $(seq 1 180); do   # up to 30 min
  n=$(gh api "$API/artifacts?per_page=100" --jq "[.artifacts[] | select(.name == \"$ART\")] | length" 2>/dev/null || echo 0)
  if [ "${n:-0}" -ge 1 ]; then echo "$ART is there (after $((i - 1)) checks)"; exit 0; fi
  bad=$(gh api "$API/jobs?per_page=100" --jq "[.jobs[] | select((.name | startswith(\"$JOB\")) and (.conclusion == \"failure\" or .conclusion == \"cancelled\"))] | length" 2>/dev/null || echo 0)
  if [ "${bad:-0}" -ge 1 ]; then echo "::error::job $JOB failed, no $ART"; exit 1; fi
  sleep 10
done
echo "::error::$ART did not appear in 30 min"; exit 1
