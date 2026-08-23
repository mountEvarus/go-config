#!/usr/bin/env bash
# arch-check-base.sh — shared architecture checks for Go API projects.
#
# Source this from your project's arch-check.sh after setting the variables below.
# Each check explains why the rule exists so the failure message is self-documenting.
#
# Required variables (set before sourcing):
#   INTERNAL — relative path to the internal/ directory (e.g. "internal")
#   EXEMPT   — space-separated domain names exempt from H/S/R completeness check
#   INFRA    — pipe-separated infrastructure package names to skip in H/S/R check

set -euo pipefail

FAIL=0

fail() {
    echo ""
    echo "FAIL: $1"
    echo "$2"
    FAIL=1
}

# ---------------------------------------------------------------------------
# SQL outside repository files
#
# Services and handlers must never contain SQL. All DB access goes through
# repository.go files, keeping the service layer free of persistence concerns
# and making queries easy to find and audit.
# ---------------------------------------------------------------------------
RESULT=$(grep -rn "QueryContext\|QueryRowContext\|ExecContext" "$INTERNAL/" \
    --include="*.go" \
    | grep -v "repository\.go:" \
    | grep -v "internal/db/db\.go:" \
    | grep -v "internal/events/events\.go:" \
    || true)

if [ -n "$RESULT" ]; then
    fail "SQL found outside repository files" "$RESULT"
fi

# ---------------------------------------------------------------------------
# Logging (slog) in handler files
#
# Handlers only parse, validate, delegate, and respond. Logging belongs in
# the service layer where business context is available. A log in a handler
# means business logic has leaked into the wrong layer.
# ---------------------------------------------------------------------------
RESULT=$(grep -rn "slog\." "$INTERNAL/" \
    --include="*.go" \
    | grep "/handler\.go:" \
    || true)

if [ -n "$RESULT" ]; then
    fail "slog call found in handler" "$RESULT"
fi

# ---------------------------------------------------------------------------
# http.Error instead of respond.Error
#
# respond.Error sets Content-Type: application/json consistently. Raw
# http.Error produces plain-text responses that break API clients expecting
# JSON everywhere. All error responses must go through respond.Error.
# ---------------------------------------------------------------------------
RESULT=$(grep -rn "http\.Error(" "$INTERNAL/" \
    --include="*.go" \
    || true)

if [ -n "$RESULT" ]; then
    fail "http.Error used instead of respond.Error" "$RESULT"
fi

# ---------------------------------------------------------------------------
# os.Getenv outside the config package
#
# All environment variable reads must go through internal/config so there is
# one place to audit configuration, set defaults, and document required vars.
# Scattered os.Getenv calls make config impossible to reason about.
# ---------------------------------------------------------------------------
RESULT=$(grep -rn "os\.Getenv" "$INTERNAL/" \
    --include="*.go" \
    | grep -v "internal/config/" \
    || true)

if [ -n "$RESULT" ]; then
    fail "os.Getenv used outside internal/config" "$RESULT"
fi

# ---------------------------------------------------------------------------
# Sentinel error comparison without errors.Is
#
# Direct == comparisons against sentinel errors (e.g. sql.ErrNoRows) break
# when errors are wrapped. errors.Is unwraps the chain correctly and is the
# required pattern throughout this codebase.
# ---------------------------------------------------------------------------
RESULT=$(grep -rn "== sql\.ErrNoRows\|!= sql\.ErrNoRows" "$INTERNAL/" \
    --include="*.go" \
    || true)

if [ -n "$RESULT" ]; then
    fail "Direct sql.ErrNoRows comparison — use errors.Is" "$RESULT"
fi

# ---------------------------------------------------------------------------
# Inline path param parsing in handlers
#
# respond.PathInt64 centralises path parameter parsing and error responses.
# Inline strconv.ParseInt calls duplicate that logic and produce inconsistent
# error messages. Handlers must use respond.PathInt64.
# ---------------------------------------------------------------------------
RESULT=$(grep -rn "strconv\.ParseInt" "$INTERNAL/" \
    --include="*.go" \
    | grep "/handler\.go:" \
    || true)

if [ -n "$RESULT" ]; then
    fail "strconv.ParseInt in handler — use respond.PathInt64" "$RESULT"
fi

# ---------------------------------------------------------------------------
# Cross-domain repository imports in service files
#
# Services may import another domain's Service, never its Repository.
# Importing a foreign Repository couples persistence details across domains
# and breaks the layering guarantee. Use the target domain's Service instead.
# ---------------------------------------------------------------------------
RESULT=$(grep -rn "\w\+\.NewRepository(" "$INTERNAL/" \
    --include="service.go" \
    || true)

if [ -n "$RESULT" ]; then
    fail "Cross-domain NewRepository call in service — import the domain's Service instead" "$RESULT"
fi

# ---------------------------------------------------------------------------
# err.Error() passed directly to respond.Error
#
# respond.Error messages are sent verbatim to API clients. Passing err.Error()
# leaks internal implementation details (stack traces, SQL, file paths) to
# the caller. Use a generic message and log the real error in the service.
# ---------------------------------------------------------------------------
RESULT=$(grep -rn 'respond\.Error(.*\.Error()' "$INTERNAL/" \
    --include="*.go" \
    || true)

if [ -n "$RESULT" ]; then
    fail "err.Error() passed to respond.Error — use a generic message, log the detail" "$RESULT"
fi

# ---------------------------------------------------------------------------
# Missing handler/service/repository files
#
# Every domain with database access must have all three layers. A missing file
# usually means SQL has leaked into the wrong layer or a service is being
# bypassed.
# ---------------------------------------------------------------------------
for dir in "$INTERNAL"/*/; do
    domain=$(basename "$dir")

    # Skip shared infrastructure packages
    if echo "$domain" | grep -qE "^($INFRA)$"; then
        continue
    fi

    # Skip explicitly exempted domains
    skip=0
    for e in $EXEMPT; do
        [ "$domain" = "$e" ] && skip=1 && break
    done
    [ "$skip" = "1" ] && continue

    has_handler=$([ -f "$dir/handler.go" ] && echo yes || echo no)
    has_service=$([ -f "$dir/service.go" ] && echo yes || echo no)
    has_repo=$([ -f "$dir/repository.go" ] && echo yes || echo no)

    if [ "$has_handler" = "no" ] || [ "$has_service" = "no" ] || [ "$has_repo" = "no" ]; then
        fail "Incomplete H/S/R layers in $domain" \
            "  handler.go: $has_handler  service.go: $has_service  repository.go: $has_repo"
    fi
done

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
echo ""
if [ "$FAIL" -eq 0 ]; then
    echo "arch-check: all checks passed"
else
    echo "arch-check: one or more checks failed — see above"
    exit 1
fi
