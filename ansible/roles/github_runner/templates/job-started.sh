#!/usr/bin/env bash
# Runs before every job, outside the workflow's control. A non-zero exit fails
# the job before any step runs. This is what keeps fork PRs off this machine:
# a PR can rewrite workflow files, but it cannot change this script.
set -euo pipefail

ALLOWED_REPO="{{ github_runner_repo }}"

refuse() {
  echo "pre-job hook: refusing job: $*" >&2
  exit 1
}

[[ "${GITHUB_REPOSITORY:-}" == "$ALLOWED_REPO" ]] \
  || refuse "repository is '${GITHUB_REPOSITORY:-unset}'"

case "${GITHUB_EVENT_NAME:-}" in
  push | workflow_dispatch | schedule)
    # Only people with write access can push branches or dispatch workflows,
    # and scheduled runs always use the default branch's workflow files
    ;;
  pull_request)
    head_repo=$(jq -r '.pull_request.head.repo.full_name // empty' "$GITHUB_EVENT_PATH")
    [[ "$head_repo" == "$ALLOWED_REPO" ]] \
      || refuse "pull request comes from '${head_repo:-unknown}', not $ALLOWED_REPO"
    ;;
  *)
    refuse "event '${GITHUB_EVENT_NAME:-unset}' is not allowed"
    ;;
esac

echo "pre-job hook: allowed ${GITHUB_EVENT_NAME} on ${GITHUB_REPOSITORY}"
