# Contributing

Thank you for helping improve WindowsStartupAudit.

## Good first contributions

- Report a false positive with a sanitized command line and explanation.
- Add a safe fixture that represents a legitimate auto-start pattern.
- Improve Windows version compatibility or bilingual documentation.
- Propose one narrowly scoped, explainable heuristic.

## Development workflow

1. Open an issue before a large change.
2. Create a focused branch and avoid unrelated formatting changes.
3. Add or update a dependency-free test in `tests/WindowsStartupAudit.Tests.ps1`.
4. Run the tests in Windows PowerShell 5.1 and, when available, PowerShell 7.
5. Explain false-positive tradeoffs in the pull request.

New detections must have a stable code, an understandable message, a bounded score, and a documented benign case. The project will not include automatic removal or disabling behavior without a separate design and safety review.

By contributing, you agree that your contribution is licensed under the MIT License.
