# go-config

Shared Go tooling for the API projects. Sibling to
[android-config](https://github.com/mountEvarus/android-config) and
[js-config](https://github.com/mountEvarus/js-config), consumed the same way: as a git
submodule under `packages/`.

Public on purpose. Nothing here is secret, and a public submodule needs no token to clone.
It holds no data and runs nothing itself.

Notion page: https://app.notion.com/p/41f3d2146787812993f3fb08b3a6cbd7

```
.golangci.yml                the canonical linter config
arch-check-base.sh           shared architecture checks, sourced by each project
.github/workflows/ci.yml     validates both of the above
sample/                      a minimal API layout that proves the arch checks work
```

## Adding it to a project

```bash
git submodule add https://github.com/mountEvarus/go-config.git packages/go-config
```

In the root `Makefile`:

```make
GOCONFIG := $(CURDIR)/packages/go-config

api-lint:   ; cd api && golangci-lint run --config "$(GOCONFIG)/.golangci.yml" ./...
api-format: ; cd api && golangci-lint fmt --config "$(GOCONFIG)/.golangci.yml" --diff
api-arch:   ; cd api && bash scripts/arch-check.sh
api-ci: api-lint api-format api-vet api-build api-test api-arch
```

The config is referenced by path, never copied. A project that copies it stops receiving
changes and quietly drifts, which is the whole failure mode this repo exists to prevent.

## The linter config

`golangci-lint` v2 schema. Formatting is `goimports`, which reads the module name from
`go.mod`, so there is no `local-prefixes` to keep in sync per project.

`default: none` means the `enable` list in `.golangci.yml` is exhaustive: enabling a linter is
a deliberate act, and an upgrade cannot switch new ones on behind your back.

`errcheck` runs with `check-type-assertions`, so `x := i.(T)` must be `x, ok := i.(T)`.
Unchecked assertions panic on the wrong type, and in an HTTP handler that takes the process
down rather than returning a 500.

Test files are excluded from `errcheck` and `gocritic`. Tests intentionally ignore errors
on setup calls and read fine that way.

Validate a change before pushing it, because `golangci-lint run` will *not* tell you:

```bash
golangci-lint config verify --config .golangci.yml
```

`run` ignores keys it does not recognise and reports success. A v1-shaped `linters-settings:`
block under `version: "2"` therefore lints clean while silently applying none of its settings.
CI runs `config verify` for exactly this reason.

## The architecture checks

`arch-check-base.sh` is sourced, not executed. Each project sets the variables below and gets
the shared rules, so a new rule lands everywhere on the next submodule bump.

`api/scripts/arch-check.sh` in a consuming project:

```bash
#!/usr/bin/env bash
INTERNAL="internal"
EXEMPT="auth workers export mcp"
INFRA="config|db|events|migrations|respond"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$REPO_ROOT/packages/go-config/arch-check-base.sh"
```

| Variable | Meaning |
|---|---|
| `INTERNAL` | path to the `internal/` directory, relative to where the script runs |
| `EXEMPT` | space-separated domains skipped by the handler/service/repository check |
| `INFRA` | pipe-separated shared packages that are not domains at all |

`EXEMPT` and `INFRA` differ on purpose. `INFRA` is for packages that were never domains
(`db`, `respond`); `EXEMPT` is for real domains that legitimately lack a layer, such as one
with no database access. Keeping them apart means an exemption stays visible as a decision
instead of hiding among the plumbing.

### What it enforces

| Rule | Why |
|---|---|
| No SQL outside `repository.go` (the shared `db` and `events` packages excepted) | keeps persistence out of the service layer and queries findable |
| No `slog` in `handler.go` | handlers parse, validate, delegate, respond; logging needs business context |
| No `http.Error` | `respond.Error` sets a JSON content type; raw `http.Error` returns plain text and breaks clients |
| No `os.Getenv` outside `internal/config` | one auditable place for configuration and defaults |
| No `== sql.ErrNoRows` | direct comparison breaks on wrapped errors; use `errors.Is` |
| No `strconv.ParseInt` in handlers | `respond.PathInt64` centralises parsing and its error response |
| No cross-domain `NewRepository` | a service may import another domain's Service, never its Repository |
| No `err.Error()` into `respond.Error` | response messages reach clients verbatim and would leak internals |
| Complete handler/service/repository | a missing layer usually means SQL leaked or a service was bypassed |

The checks are `grep`, deliberately. They run in under a second with no build step and no
dependency to install, and a rule that is cheap to run is a rule that actually runs.

## The sample

`sample/` is a minimal `internal/` layout wired up exactly as a real project is. CI runs the
arch check against it, then injects a known violation and asserts the check fails.

Both halves matter. Without the negative test a script that silently stopped matching would
still report "all checks passed", which is worse than no check at all.

```bash
./sample/arch-check.sh
```

## Secret scanning

`self-scan.yml` runs gitleaks against this repo on every push, using the vendored
`.gitleaks.toml` copied from [ci-config](https://github.com/mountEvarus/ci-config). Keep the
two in sync.

It deliberately skips the identity gate that `ci-config` offers. That gate needs an
`IDENTITY_PATTERN` secret, and secrets are unavailable to workflows triggered by a pull
request from a fork, so on a public repo it would fail every external contribution while
protecting nothing. There is no owner identity here by design, which is what makes this repo
publishable in the first place.

## How changes reach the projects

A project takes a change here when it bumps its submodule pointer, so a merged PR reaches each
project at that project's own pace. CI here (`.github/workflows/ci.yml`) is what stops a broken
config or a silent arch check from reaching them.
