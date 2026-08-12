# Maintenance policy

WindowsStartupAudit is maintained as a small, evidence-driven open-source project.

## Triage targets

- New bug reports: acknowledge or classify within seven days when possible.
- Security reports: acknowledge privately within seven days.
- Pull requests: run both Windows PowerShell 5.1 and PowerShell 7 checks before merge.
- False-positive reports: require a sanitized reproduction and a documented benign case.

These are targets, not a paid support guarantee.

## Change and release policy

- Every bug fix should include a regression test.
- New heuristics must have a stable finding code, bounded score, clear message, and documented false-positive tradeoff.
- Automated removal or disabling behavior is out of scope unless it receives a separate design and safety review.
- User-visible changes are recorded in `CHANGELOG.md` and published as tagged GitHub Releases.

## Adoption evidence

Project claims should use only public, reproducible GitHub signals:

- GitHub Release dates and release-asset download counts
- repository traffic data when visible to the maintainer
- unique external Issue and Pull Request participants
- merged external contributions and contributor count
- successful CI history and response time to reproducible reports
- Stars, forks, and watchers as displayed by GitHub

Counts are snapshots and should always include the date observed. Maintainer-authored test Issues, duplicate accounts, purchased engagement, automated Stars, and fabricated downloads are never counted as user adoption.

## Pull request review

Maintainers review scope, test coverage, safety impact, compatibility, and documentation. Passing CI is required but does not guarantee merge. External code is reviewed before it runs with repository privileges.
