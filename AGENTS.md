# go-config

Shared Go tooling for the owner's API projects: the canonical `golangci-lint` config and the
shared architecture checks. Projects consume it as a git submodule under `packages/go-config`
and reference the files by path. The repo is public.

## Read first

- `README.md`: how a project wires it in, and why each part is shaped the way it is.
- `.golangci.yml`: the linter config. `arch-check-base.sh`: the arch checks, each with its reason.
- `sample/`: a minimal layout that CI runs the arch checks against.

## Plans and tickets

Plans, tickets and status live in Notion, under "Personal projects and tickets". This repo's page
is https://app.notion.com/p/41f3d2146787812993f3fb08b3a6cbd7. Find the ticket before you start.
There is no changelog in this repo.

## Checks

```sh
golangci-lint config verify --config .golangci.yml
shellcheck -x --source-path=SCRIPTDIR arch-check-base.sh sample/arch-check.sh
./sample/arch-check.sh
```

`.github/workflows/ci.yml` runs these, then checks that a known violation fails the arch check.

## Conventions

- A new arch rule needs a reason in its comment and a failure message that says what to do.
- Nothing here may identify the owner: no names, emails, domains or NAS paths. This repo does
  not run the identity gate, so nothing catches a slip.
- `.gitleaks.toml` is ci-config's copy. Keep the two in sync.

## Docs

- Docs do not restate config. Name the file instead of copying linter lists, rules or counts.
- Change a doc in the same commit as the change that makes it wrong. If a Notion page describes
  what you changed, update it in the same session.
- A comment says why, never what.
