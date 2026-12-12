# Local preservation receipt · 2026-12-12 SAST

Folio is an isolated synthetic Content & Publishing Lab. This packet contains no live database, environment credentials, production approval or NewYou implementation.

- Lab branch integration, complete handoff `320fc11eb15179e77a0c9f769a8257d17e5dea72`. Executable source `4cfd3648d1e9cdce34c4073b965283ff35741634`. The final change contains documentation, logs and captures only.
- Original accepted research branch research/well-294, revision `768916be03109b5bd07255a1a14b9111cccfa3bb`. Original ZIP digest `e6d31327e673cf9741ce03bf13bf91cc37172bae43252e2a386c67a9155a6aca`.
- Both Git bundles verified and restored into new directories. Both restored heads matched and passed git fsck --full. Both ZIP files passed integrity checks. Extracted lab ZIP contents matched the restored lab tree. Check SHA256SUMS before use.
- The lab README links setup, synthetic accounts, the 35-test trace, four-VM proof, seven browser checkpoints, 12 screenshots, independent findings, corrections and future extraction notes. The original research preserves its 67-row matrix, donor licensing, package evidence, DETS prototype and logs.
- This is workstation-local preservation. It carries no offsite replication or remote repository guarantee.

From this directory use new destination paths and run

```bash
sha256sum -c SHA256SUMS
git clone -b integration ./content-lab.bundle ./content_lab
git clone -b research/well-294 ./WELL-294.bundle ./WELL-294
cd content_lab
git rev-parse HEAD
git fsck --full
```

Follow README.md for local setup. The ZIP copies are also usable without Git history.
