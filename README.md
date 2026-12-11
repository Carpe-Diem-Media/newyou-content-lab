# Folio administration experiment

The [UX guide and screenshots](docs/admin.md) cover the branch `experiment/folio-admin`. Use [localhost:4367](http://localhost:4367/) for this experiment and [localhost:4357](http://localhost:4357/) for the unchanged accepted lab. Open the root first to start the editor session. Select the account at upper right to switch demo role or language. Choose **Content → Posts → Edit** to try the new canvas. Other global areas are navigation examples.

Run a bilingual article through editing, independent review, publication and withdrawal on one workstation. All identities, approvals, content and rights claims are synthetic. Publishing here changes a row in the local PostgreSQL database. Nothing goes to a public site.

**Keep this app on loopback. Anyone with local access can switch to any demo role.** Do not expose it through forwarding, upload real material or connect it to another application's data.

## Launch

Use Linux with Bash, Docker Engine, GNU coreutils, Mise with the Elixir and Erlang plugins, Hex, Rebar and native build tools. The first run needs access to the locked packages, the PostgreSQL image and the asset build tools. From the root of this standalone repository run

```bash
mise install
./lab prepare
./lab setup
./lab seed
./lab start
```

Open [Folio](http://localhost:4367/) in a fresh browser session. The root starts a new session as editor. An unrecognised session visiting a deep link starts as guest. Use the header to switch accounts or UI language. Stop the server with Ctrl+C and restart with `./lab start`. Sessions may expire after restart. Data remains in the lab allocation.

The [launcher](lab) uses a path-specific Docker container with PostgreSQL 18.6, no network, no TCP listener and a Unix socket under a private directory. It checks the project label, database and restricted application role before migration. Setup builds assets. [Seed](priv/repo/seeds.exs) populates an empty DEV library with six examples, including a scheduled article due in 24 hours and an active article with a private image. Rerunning seed skips a populated library. Each checkout has distinct DEV and TEST data. Browser and independent verification have further TEST allocations. No Redis, shared NewYou database or cloud account is required.

## Try a release

1. As **editor**, open [Library](http://localhost:4367/library), select **New content**, enter a synthetic title, select low risk and create an article. Add a paragraph and a heading, edit their text and reorder them by dragging or using the move buttons. Try narrow preview. Save the EN draft, switch the canvas to AF, add the translation and save again. Submit for review. Keep the exact version URL.
2. Switch to **reviewer_en** and record approval on that version. Switch to **reviewer_af** and select AF to inspect and approve the translation. The actor determines the review scope. For an elevated example the **approver** must also approve the synthetic risk check. Requesting changes or rejecting a version requires a successor for further review.
3. Switch to **participant**. The approved article is absent. As **publisher**, use [Work queue](http://localhost:4367/queue) or the version URL to schedule a future UTC time. Inspect [Calendar](http://localhost:4367/calendar), reschedule or cancel, then publish immediately. The DEV scheduler also picks up due releases automatically.
4. As **participant**, open [Reading list](http://localhost:4367/reading) and read both variants. **guest** and **revoked** have no reading access. The internal worker has no browser account.
5. As **editor**, reopen the original draft, change one language, save and submit. The original stays live. Repeat review, then as **publisher** use *Publish correction* with a reason. Inspect [History](http://localhost:4367/history), withdraw the active version with a reason and verify that the participant loses access. Staff can still inspect the exact submissions and attributed events.
6. At [Media](http://localhost:4367/media), use [sample.png](priv/repo/sample.png) with EN and AF alt text and synthetic rights. Copy an asset version into an image block through the inspector. Try supplying a derivative, simulating a missing object, then selecting that failed source and recovering with the original file. A failed activation can be retried by the publisher. Withdrawal is terminal for that asset version.

The editor saves explicitly. A conflicting save keeps the local changes on the open socket. Copy them before reloading the current revision. Changing the session or reloading discards unsaved edits.

## Reproduce and inspect

Run `./lab test --trace --seed 0` and `scripts/restart` from this directory. For an automated browser run, start `./lab browser` in a separate terminal and follow the [administration verification instructions](docs/admin.md#verification). Tests commit synthetic rows to their own allocations to exercise concurrency and recovery.

- [Architecture, ownership and lifecycle diagrams](docs/architecture.md) · [Resource and action inventory](docs/resources.md) · [Dependency and licence inventory](docs/dependencies.md)
- [Independent findings at the initial candidate](docs/findings.md) · [Accepted baseline results and limitations](docs/verification.md) · [Gervaz comparison](docs/gervaz.md)
- [Updated reuse matrix and extraction candidates](docs/extraction.md) · [Builder attribution](assets/vendor/README.md)
- The [current captures](docs/admin.md#screen-gallery) show the new shell. Accepted baseline captures include the [overview](proof/screens/overview.png), [library](proof/screens/library.png), [editor](proof/screens/builder.png), [mobile editor](proof/screens/builder-mobile.png), [media](proof/screens/media.png), [EN review](proof/screens/review.png), [AF review](proof/screens/review-af.png), [AF queue](proof/screens/queue-af.png), [release](proof/screens/publish.png), [calendar](proof/screens/calendar.png), [reader](proof/screens/reader.png) and [history](proof/screens/history.png).

This experiment carries no production approval. The [accepted research](https://app.plane.so/symphony-development/browse/WELL-294#comment-a18b852a-15d3-4783-a916-bb6f2289b47b) remains separate at `768916be03109b5bd07255a1a14b9111cccfa3bb`. The companion archive includes that frozen packet.
