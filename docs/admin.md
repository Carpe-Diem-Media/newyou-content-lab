# Folio administration experiment

Open [the UX branch](http://localhost:4367/) at the root first. The lab starts a fresh session as Editor. Open the account menu to switch the synthetic role or language. In another tab, [the original lab](http://localhost:4357/) uses its own cookie and data.

The experiment lives on `experiment/folio-admin`. Its executable revision is `d373545d2d91ff4553e421e6444a08aca08f4fe0`. The handoff commit adds this guide, the README and captured evidence. The accepted base is `320fc11eb15179e77a0c9f769a8257d17e5dea72`. The original archive retained SHA-256 `0be440629a62e064da89b8902a0a0a72066eaac8317ca24900df5fc968700218`.

## Owner walkthrough

1. Collapse the left menu, visit Command Centre, then return to Content. The rail remembers its width. On a phone, use the menu button. Escape closes the drawer and restores focus. The ten global sections outside Content and the Content Settings page are labelled navigation demonstrations. Their links lead only to the real lab workflows.
2. Press `/` outside a form to focus content search. Open Posts and try a status filter and list mode. Select **Edit**, then **Back to inventory**. Search, view, page and status travel with the link. Open Pages and choose **New content** to create an educational draft. The original seed contains articles only.
3. In the editor, select a block, collapse either panel or enter fullscreen. Translation shows the other draft above the editable language. Preview renders the current working blocks, including unsaved edits. **Versions** opens immutable submissions. Review and Publication link to the exact submission, where the existing roles determine available actions. A reviewer cannot activate content.
4. To try the queue, switch to Afrikaans reviewer. To see scheduling controls, switch to Publisher and open the approved example. The participant and revoked fixtures never receive the staff rail. Keep all data synthetic.

## Reusable shell and component inventory

| Unit | Implemented behavior and boundary |
|---|---|
| [Layouts.app/1 and navigation/1](../lib/lab_web/layouts.ex) · [shell styling](../assets/css/shell.css) | Shared staff rail, native mobile dialog, section bar, content search, account menu, skip link and flash region. The participant layout omits staff navigation. |
| [Admin](../lib/lab_web/admin.ex) · [WorkspaceLive](../lib/lab_web/workspace_live.ex) | EN and AF area and tab definitions, local SVG icons, active context and bounded inventory return destinations. Demo pages show no invented records, roles or metrics. |
| [Shell hook](../assets/js/shell.js) · [Session](../lib/lab_web/session.ex) | Collapse preference, keyboard search, dialog focus, account dismissal and an unsaved-change warning. The session mount and existing actor checks protect staff routes. Browser state grants no access. |
| [DeskLive](../lib/lab_web/desk_live.ex) · [inventory styling](../assets/css/desk.css) | Posts projects article records, Pages projects education records, and Library combines both. Search, lifecycle filters, status totals, locale checks, editor, timestamps and row actions use the existing records. Work Queue and Calendar retain the actor-aware Ash projection. History opens exact versions. |
| [BuilderLive](../lib/lab_web/builder_live.ex) · [editor styling](../assets/css/builder.css) | Collapsible palette and inspector, central canvas, keyboard and drag ordering, dirty languages, explicit saves, focus mode, translation reference, preview and submission links. Upload and workflow commands stay with the existing owners. |
| [VersionLive](../lib/lab_web/version_live.ex) · [Blocks](../lib/lab_web/blocks.ex) | Narrow and wide exact preview shares the fixed renderer with the draft and reader. Review and publication stay separate. Historical links preserve the originating inventory. |
| [Shared CSS](../assets/css/app.css) · [tokens](../assets/css/tokens.css) · [Inter](../priv/fonts/inter/README.md) | Local Tailwind v4 build and semantic CSS. Inter 4.1 is the existing self-hosted typeface, supplied unchanged with its [OFL licence](../priv/fonts/inter/LICENSE.txt). No package or runtime dependency changes. |

The references were NewYou [Frontend Experience System §§2, 7 and 8](https://github.com/Carpe-Diem-Media/NewYou/blob/5dc0078d965e2170cfc2a076e0d3d28d2889330e/docs/governance/supporting/FRONTEND_EXPERIENCE_SYSTEM_v1.0.1.md), [DESIGN.md](https://github.com/Carpe-Diem-Media/NewYou/blob/5dc0078d965e2170cfc2a076e0d3d28d2889330e/DESIGN.md) and [design-system guide](https://github.com/Carpe-Diem-Media/NewYou/blob/5dc0078d965e2170cfc2a076e0d3d28d2889330e/docs/development/design_system.md). The green palette, Folio mark, custom icons and layout are experimental. They carry no NewYou design or extraction approval.

## Screen gallery

These are unedited Chrome captures from the browser TEST allocation. Counts include synthetic records from verification and can differ from the six-item DEV seed.

| Area | Captures |
|---|---|
| Workspace | [Command Centre](../proof/admin/command.png) · [Content overview](../proof/admin/overview.png) · [Mobile navigation](../proof/admin/mobile-nav.png) |
| Inventory | [Posts](../proof/admin/posts.png) · [Pages and type selector](../proof/admin/pages.png) · [Library](../proof/admin/library.png) · [Media Library](../proof/admin/media.png) |
| Authoring | [Visual editor](../proof/admin/editor.png) · [Saved draft](../proof/admin/builder.png) · [Mobile canvas](../proof/admin/builder-mobile.png) · [Translation](../proof/admin/translation.png) |
| Decisions | [English review](../proof/admin/review.png) · [Afrikaans review](../proof/admin/review-af.png) · [Mobile review](../proof/admin/review-mobile.png) · [Publication](../proof/admin/publish.png) · [Mobile publication](../proof/admin/publication-mobile.png) |
| Operations | [Work Queue](../proof/admin/queue.png) · [AF queue](../proof/admin/queue-af.png) · [Mobile queue](../proof/admin/queue-mobile.png) · [Calendar](../proof/admin/calendar.png) · [History](../proof/admin/history.png) · [Reader](../proof/admin/reader.png) |

## Verification

Use the [launch instructions](../README.md#launch) in this checkout. The existing launcher allocates private PostgreSQL 18.6 containers by worktree and mode. This separate lab has no shared DevCore allocation. DEV listens on 4367. The browser harness uses 4368 and a separate database from both DEV and ordinary TEST. Use a separate browser profile for manual TEST access. Browser cookies are host-scoped.

```bash
mise current
mise exec -- elixir --version
mise exec -- env MIX_ENV=test mix format --check-formatted
mise exec -- env MIX_ENV=test mix compile --force --warnings-as-errors
./lab test --trace --seed 0
./lab browser
```

With the TEST server running, use a second terminal and the existing local Chrome and Puppeteer Core installation. These scripts add synthetic TEST records and refresh the screenshots.

```bash
NODE_PATH=$(npm root -g) node scripts/journey.cjs
NODE_PATH=$(npm root -g) node scripts/admin.cjs
node ~/.agents/skills/hallmark/scripts/sloplint.mjs assets/css --scope app --genre modern-minimal --render --url http://localhost:4368/
```

- [Toolchain](../proof/admin/toolchain.log) and [ExUnit trace](../proof/admin/tests.log) show Elixir 1.20.5, OTP 29, clean formatting and compilation and 40 tests passed. All 35 baseline tests remain. [Five new tests](../test/admin_test.exs) cover navigation, typed views, safe return paths, query handling and denied actors.
- [Publishing journey](../proof/admin/journey.log) passed all seven checkpoints, including keyboard reordering, pointer drag, independent reviews, scheduled cancellation, publishing, withdrawal and historical preview. This ran at `8e3dd9707baaad455caaa33b9f66d7a5bcea8287`. The only subsequent executable change adjusted the selected demo label contrast and added its browser assertion.
- [Administration browser checks](../proof/admin/navigation.log) passed five groups at the final executable revision. They exercised 1440px desktop, 390px mobile, 320px reflow, reduced motion, 375px preview, keyboard drawer dismissal, account changes and participant denial. The first reduced-motion run exposed a one-frame transition from 768px to 375px. The corrected rule disables transitions and the test checks immediate width and animation state.
- [Hallmark](../proof/admin/hallmark.log) reported zero failures and zero reflex findings over seven stylesheets and the rendered overview. Two warnings remain. The left rule marks quoted article content, and four weights distinguish titles, controls, navigation and body text. No claim of full accessibility certification or hosted CI.

## Limits

Inventory status tracks the latest editable revision. An older active release remains accessible through its own link, and History records earlier withdrawals. The responsible editor is the existing synthetic author. Locale checks show recorded approvals, a dash indicates missing content and the labels expose draft or pending status. The main inventory still loads article and version lists before paging, suitable only for this small lab. Filtering by title is limited to Content. The clock and release controls use UTC. Some inherited editor controls and validation messages remain English-only. Fullscreen hides workspace chrome within the page.

No backend Domain, schema, action, migration, dependency, lockfile, canonical repository or approval state changed. [The original extraction matrix](extraction.md) and its Master Gate adaptation conditions still apply. This experiment provides no production identity, permission, entitlement or release certification.
