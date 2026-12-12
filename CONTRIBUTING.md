# Working on Folio

This private experiment uses synthetic data. Keep it separate from NewYou. Use the [launcher](README.md) in an isolated worktree for each change, including delegated work.

```bash
git fetch origin
git worktree add -b experiment/my-change ../folio-my-change origin/main
cd ../folio-my-change
mise install
./lab prepare
./lab test --seed 0
```

Each worktree has a separate TEST allocation. Keep the loopback ports free for one browser run at a time. Never point the lab at another database. Keep runtime configuration, credentials, dumps, participant material and proprietary methodology out of Git, including screenshots and logs. Check redistribution rights before adding donor files. Inspect all new commits before pushing.

## Review

Push only your feature branch. Open one focused pull request per contribution, including work from subagents. Resolve shared interface conflicts at the owning module. No direct changes to main or self-approval. A different reviewer must inspect the exact base and head, check the diff and relevant inventories, verify passing CI and record the decision on the PR. Changes invalidate earlier approval. Keep a PR open if a check or review is missing. Only the owner may authorize integration. These are operating rules even where the GitHub plan cannot enforce them.

Maintain the [lifecycle inventory](docs/architecture.md), [resource actions](docs/resources.md), [dependency licences](docs/dependencies.md), [verification record](docs/verification.md) and [extraction matrix](docs/extraction.md) with relevant changes. Experimental review grants no production clearance.

## Accepted material

- [Folio at 320fc11](https://github.com/Carpe-Diem-Media/newyou-content-lab/tree/accepted/folio) retains the integrated experiment. The six verify branches preserve the original component histories.
- [WELL-294 at 768916b](https://github.com/Carpe-Diem-Media/newyou-content-lab/tree/accepted/well-294) retains the independent research root, 67-row matrix, prototype, package evidence and logs.
- [Preservation packet](https://github.com/Carpe-Diem-Media/newyou-content-lab/tree/archive/accepted/preservation) includes the original archive, digest, restoration instructions and Master Gate adaptation conditions. Check the outer SHA-256 before unpacking. Inside the extracted directory check SHA256SUMS before restoring either bundle. Keep both accepted tags and archival refs unchanged.

## Source notices

The unchanged [Builder module](assets/vendor/README.md) carries its [Apache licence](assets/vendor/LICENSE). Base CSS and design tokens derive from Hallmark under the [MIT licence](assets/vendor/HALLMARK-LICENSE). Retain that notice with historical copies too. The administration branch includes unchanged Inter 4.1 and its SIL Open Font License in priv/fonts/inter. None of these licences grants rights to unrelated material.

## Local checks

Run from the lab root on Linux with Docker and Chrome installed. The pinned Node version runs the browser driver. Use a clean checkout when changing toolchains.

```bash
export MIX_ENV=test
./lab prepare
mise exec -- mix deps.unlock --check-unused
mise exec -- mix hex.audit
mise exec -- mix compile --warnings-as-errors
mise exec -- mix format --check-formatted
./lab test --seed 0
npm ci --ignore-scripts --prefix scripts/browser
npm audit --audit-level=high --prefix scripts/browser
scripts/check-browser
scripts/dialyzer
```

The browser check owns a temporary TEST server, writes captures under a temporary directory and runs the administration journey when present. It leaves the committed screenshots untouched. The first Dialyzer run builds a dependency table under the ignored build directory. The cache key covers the BEAM versions and Mix lock. The workflow uses read-only repository access and needs no project credentials.

### Reading Dialyzer results

OTP 29 reports the same three diagnostics for the accepted application and the administration experiment. One is a constant pattern reported at the VersionLive module declaration. The other two concern the partial test fixture passed to the Gervaz pagination contract and the resulting no-return inference. Keep the adapter test-only. The connected LiveView and Gervaz comparison tests exercise these paths.

The [baseline](scripts/dialyzer.baseline) records each complete diagnostic. The check prints them and fails on analyzer errors or differences while warnings remain. A clean run passes. Review changes to this list independently. Only dependency table construction skips unknown optional dependency symbols, such as uninstalled SQL drivers. Application analysis retains unknown-call checks.

## Proposed manual review procedure for this private lab

This procedure requires owner acceptance. GitHub reports no protected branches and denies protection and ruleset access on the current private plan. These steps cannot prevent direct pushes. They apply only to Carpe-Diem-Media/newyou-content-lab.

1. Keep auto-merge off. The author supplies the base and head SHAs, the complete diff, local results and the hosted Folio run URL. A skipped third-party check provides no Folio evidence.
2. A reviewer other than the author verifies those SHAs on GitHub, reviews the full diff and checks the relevant test logs, licence and data boundaries. Require a successful Folio run for the candidate. When hosted evidence is unavailable, keep integration stopped and report the missing proof to the owner.
3. The reviewer records findings and a decision against that exact pair on the PR. Resolve blockers and repeat verification whenever either revision changes. Review the workflow first. Retarget and recheck the administration PR against the resulting main after any separately authorized integration.
4. The owner must explicitly authorize integration of the reviewed revision. The integrator rechecks the base, head, unresolved threads, required results and approval before acting. Record the resulting commit. Never infer permission from a green check or a lack of findings.
