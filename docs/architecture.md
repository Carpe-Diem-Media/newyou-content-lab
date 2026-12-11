# Architecture and lifecycle

The lab uses one AshPostgres Repo and three cooperating modules within one experimental Content & Media boundary. [Resource actions](resources.md) implement persistence. Phoenix calls domain functions and renders escaped data. Synthetic actor maps are trusted in-process fixtures. The session switcher is the only browser mechanism for selecting a role. Internal write roles and the scheduler are absent from its choices. Ordinary staff cannot use raw Ash update actions to skip command checks. Code running inside the VM can construct maps, so this convention cannot replace real authentication.

## Workstream ownership

The [initial contract](../CONTRACT.md) fixed resource owners, command shapes, shared styles, transaction boundaries, migration numbers and ExUnit conventions. The lead owned session routing, fixtures, Repo, asset wiring, scheduler, release and reading views, shared changes, integration and conflict resolution. A owned Content, B the builder and renderer, C Publishing, D the desk, E Media and F independent tests and findings. Each worker returned only its assigned files. Conflicts were resolved at the owning interface and covered by integrated tests.

The orchestrator refused to put a child of the NewYou thread in a different project. Workers therefore used separate submission directories. The lead imported their changes through six isolated lab verification branches and worktrees, verify/a through verify/f. These were lead-managed worktrees. Workers had no NewYou implementation task. Git recorded C, E, B, D and A as separate imports before the full integration check. F reviewed the assembled candidate on a separate allocation. A second independent review followed fixes. The integration branch and its history suffice to restore the result.

Tests use synchronous ExUnit cases with unique synthetic IDs. Committed records are intentional. The execution path, environment and verifier/browser suffix select separate containers. The standalone lab had no DevCore project configuration or allocation at inspection. No shared DevCore provisioning, migrations or resets were performed.

## Authoring

```text
create → draft r0 → save EN or AF at expected revision → draft r+1
                 ↘ conflict → retain local changes, reload and reconcile
draft with valid EN + AF → cut → immutable version and two locale references
same draft → later save → successor revision → new cut with fresh decisions
```

[Content](../lib/lab/content.ex) locks the article and checks its revision. [Resources](../lib/lab/content/resources.ex) apply Ash policies and optimistic locking. A cut reuses equal locale digests within the same article and language, retaining the original source author and revision. The frozen shared version records both IDs and both block lists. This models independently changing variants. It does not certify translation equivalence or bind a translator to a particular source-language review.

[BuilderLive](../lib/lab_web/builder_live.ex) owns unsaved selection and placement. Its [browser hook](../assets/js/builder.js) proposes an anchor using the licensed Builder geometry. The server resolves indices from its own sequence and checks the [catalogue](../lib/lab/content/blocks.ex) at save and submission. Version 1 allows 1–60 unique occurrences, 4,000 characters each, with typed image UUIDs and HTTPS destinations. Lists and sections use lines, columns use two fields split by a pipe. The renderer has fixed HEEx clauses. There is no stored template evaluation, arbitrary schema, executable helper, plugin, CMS endpoint or AI publication path.

## Review and release

```text
cut → submitted → partial decision → submitted
                → rejected | changes_requested (terminal for this cut)
                → all required approvals → approved
approved → schedule → scheduled → reschedule → scheduled
                          ↘ cancel → approved
approved → publish now or correct ─┐
scheduled → due worker ────────────┼→ recheck → published → withdrawn
failed → publisher retries ────────┘     │            ↘ superseded by next release
                                        ├→ unavailable media → failed
                                        └→ revision changed → stale
```

[Publishing](../lib/lab/publishing.ex) treats a new cut without an entry as submitted. It creates the entry on first successful command. A language reviewer has one scope, cannot review the author's own work and cannot decide twice. Elevated content adds a synthetic risk scope. Approval never activates. A changed draft invalidates pending evidence even before a worker runs. A due stale schedule records a stale event. Rejection, changes requested, stale, withdrawal and supersession require a fresh cut for another release.

[AshStateMachine](../lib/lab/publishing/entry.ex) restricts transitions. Within one article lock and transaction, activation verifies state, exact revision, approvals and referenced assets, supersedes the old release, activates the successor and appends evidence. A correction records a reason and requires an active predecessor at initiation. Failure preserves the correction intent for retry. A failed candidate leaves the prior release in place. A unique partial index forbids two live versions. [Database guards](../priv/repo/migrations/20261201000004_guard_history.exs) also protect subject references and immutable snapshots and events.

[Scheduler](../lib/lab/scheduler.ex) scans on server startup and every three seconds. The stored UTC deadline and version survive process loss. The worker rechecks the locked deadline after selection. Interrupted transactions roll back and the next scan can resume. An eligibility failure is visible and requires publisher retry. This bounded workflow has no separate provider effects or queue service. AshOban was deferred. Explicit immutable cuts support historical reads without temporal tables. No cross-domain signals are needed for this single transaction.

## Media and reading

```text
private upload → validation → usable → interrupted / failed → same digest → usable
                     ↘ refuse     ↘ withdrawn (terminal)       ↘ withdrawal allowed from failed
usable source → new immutable version or derivative in same family
participant → active publication + eligible assets → requested locale
participant image → active article references exact usable version → private bytes
otherwise → unavailable content or generic 404
```

[Media](../lib/lab/media.ex) checks the PNG structure, CRCs, bounded decompression, row filters and SHA-256. It accepts an 8-bit non-interlaced grayscale or RGB subset with optional alpha, up to 5,000,000 bytes, 4,096 per dimension and four million pixels. PostgreSQL stores the private bytes. A [trigger](../priv/repo/migrations/20261201000003_create_media.exs) protects metadata and status transitions. Derivatives are supplied manually. Recovery cannot substitute another image. The usage list scans frozen versions. Removing an asset from service withholds affected content on subsequent checks.

[ReaderLive](../lib/lab_web/reader_live.ex) checks the active release on mount, language change and three-second refresh. The [media controller](../lib/lab_web/media_controller.ex) rechecks each request and sets private no-store and nosniff headers. Staff preview the exact version. Participants may retrieve assets referenced by either language of an eligible active article. No system can recall bytes already delivered to the browser.
