# Verification receipt · 12 December 2026 SAST

The source revision is `4cfd3648d1e9cdce34c4073b965283ff35741634`. The subsequent handoff commit adds documentation and evidence only. The browser processes started on the same implementation at `eda63cf`, immediately before the formatter split one call in Content.create/4 across lines. The archive receipt identifies both code and packet revisions.

## Results

| Check | Observed result |
|---|---|
| [Toolchain and audit](../proof/toolchain.log) | Mise resolved Erlang 29.1.2 and Elixir 1.20.5-otp-29. Runtime Elixir 1.20.5 and OTP 29. Format passed after correcting one line break. Forced TEST compilation of 27 files passed with warnings as errors. Hex reported no retired packages or known advisories at the time of the run. |
| [ExUnit trace](../proof/tests.log) | 35 passed, seed 0, PostgreSQL 18.6, real commits. Covers code-authoritative schemas, concurrent edits, bilingual submission, self-review, decisions, stale evidence, private reads, forged events, release races, correction retry, schedule contention, rollback, interruption and database constraints. |
| [BEAM restart](../proof/restart.log) | Four separate application VMs on the same TEST allocation persisted a due schedule and image, activated that exact version and cut a successor, found the original still live and withdrew it, then denied content and media and reconstructed versions and events. Only UUIDs pass between launches. PostgreSQL remained running. |
| [Chrome](../proof/browser.log) | All seven checkpoints passed with no page errors. The script verified PNG upload and exact-byte recovery, Enter on a move button, real pointer drag, saving and cutting both languages, EN and AF decisions, withholding before publish, scheduling and cancellation, immediate publication, bilingual reading, successor, withdrawal and immutable preview. The 375px editor fit without horizontal page overflow. [12 captures](../proof/screens) are from the browser TEST allocation. |
| [Hallmark](../proof/hallmark.log) | The overview produced five render captures, 0 FAIL, 2 WARN and no REFLEX. Retained the left rule to distinguish actual quotations and shared form-control styling for consistency. The stylesheet includes visible focus and reduced-motion rules. This is a targeted browser check, without full assistive technology or WCAG certification. |

### Reproduction

From the [prepared checkout](../README.md), run the following. The inventory command regenerates two documentation files. The browser script replaces the capture files with the current run.

```bash
mise current
mise exec -- elixir --version
mise exec -- env MIX_ENV=test mix format --check-formatted
mise exec -- env MIX_ENV=test mix compile --force --warnings-as-errors
mise exec -- mix hex.audit
./lab probe run scripts/inventory.exs
./lab test --trace --seed 0
scripts/restart
./lab browser
```

With the last command running, use a second terminal. The recorded machine had Node 26.2.0, Puppeteer Core 24.43.1 installed globally, Chrome 158.0.8127.88 at /usr/bin/google-chrome and the local Hallmark skill. Set CHROME_PATH if needed. These proof tools are optional for local use.

```bash
NODE_PATH=$(npm root -g) node scripts/journey.cjs
node ~/.agents/skills/hallmark/scripts/sloplint.mjs assets/css/app.css --scope app --genre modern-minimal --render --url http://localhost:4358/
```

The DEV server uses 4357. The browser harness uses 4358, an independent TEST database and synthetic data. Both use localhost cookies, so run manual checks in separate browser profiles. Tests leave their own rows in place. No shared allocation or production service is involved.

## Independent review and corrections

1. At `9732ac2f94e092d8645f3e96446836d9f6eb21e4` the [independent review](findings.md) passed 11/12 new checks and 17/17 existing checks. F-01 reproduced an exception on malformed article identifiers. No private bytes were observed. [Publishing.deliver/3](../lib/lab/publishing.ex) now validates the UUID before lookup. The [HTTP test](../test/independent_test.exs) checks a generic 404.
2. The independent recheck targeted `012c521bb778d3731243b6486e4705ab317ede2c`. It confirmed F-01 closed. The reviewer reported 34/34 twice with `LAB_VERIFIER=independent ./lab test --seed 0`, including a replay with the committed launcher and media module because the checkout changed during review. An aborted replay omitted that variable and may have left synthetic rows in ordinary lab TEST. Both completed rechecks used the verifier allocation. The reviewer examined the release transaction, single-active constraint, evidence, worker interruption and authorization boundaries. Neither browser upload nor VM restart was part of their review.
3. Separate reviewer probes found that retrying a failed correction lost its reason and event type, and the projection lost case-insensitive search and last-page clamping. The lead added [release](../test/release_test.exs) and [queue](../test/gervaz_test.exs) regressions. The [failing run](../proof/recheck-red.log) returned 4/6. Migration 06 preserves pending correction intent, activation reuses the reason, and the native reader applies a literal lowercase substring predicate and corrects empty offsets. The desk uses the returned offset. The [focused rerun](../proof/recheck-green.log) passed 6/6. The full 35-test run includes the three assertions. The lead also fixed the recovery form losing its selected operation and source, then exercised it in Chrome.
4. The independent reviewers assessed earlier revisions. The lead verified the final fixes locally. No final independent approval, hosted CI, merge review or production security assessment is implied.

## Limits that matter before reuse

- The demo grants entire synthetic roles to a local operator. It cannot establish a user's identity, eligibility, tenant, purpose, grant lifetime, independent real-world sign-off or paid access. A participant fixture can read every eligible release. Role changes disconnect the selected session's sockets. The reader rechecks current publication at intervals. This does not prove live external-grant revocation.
- Every submission requires both languages here. The title is shared, body variants are distinct and interface support is bilingual with some English-only editor controls, validation and event labels. The experiment covers a fixed block catalogue, manual saves and bounded text layout. It omits inline rich markup, real-time collaboration, structural schema migrations and template imports.
- The main queue and calendar page in PostgreSQL. Drafts and event history page after loading lists. The media inventory, reverse lookup, participant list and due scan enumerate records. No high-volume load test or production query budget was attempted.
- The local PNG validator is deliberately narrow. File checks do not establish safety, rights clearance or successful malware scanning. Recovery models missing bytes and digest verification. There is no external provider, transcoding pipeline, retention schedule, purge or disaster recovery exercise.
- A scheduled item retains its exact subject and approvals. A real deployment must also re-evaluate governed actor eligibility, entitlement, safety and processing purpose as applicable. The synthetic polling worker has no external side effects. Evidence is local and append-only, with no production Audit integration.
- No canonical NewYou changes, Plane transitions, release, remote archive or infrastructure provisioning form part of this lab. The archive preserves source, locks, original research and proof. It excludes personal environments, database volumes, build caches and package binaries. Restoring a clean machine requires access to the recorded packages and build tools.
