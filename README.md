# ingot-asm/.github

The shared CI of the Ingot packages.

- `.github/workflows/package.yml` — the reusable workflow every package calls:
  `ingot install`, `ingot package:check` (all targets), `ingot test` on x86-64 and arm64
  (qemu), the **downstream** check (the framework's integration tests, starter and docs
  against the change and every other package's main), and darwin-arm64 natively
  (experimental for now).
- `templates/tests.yml` — the caller, copied to `.github/workflows/tests.yml` in each package.
- `packages.txt` — the first-party packages, in release order.
- `ci/` — `deps.sh` (the other packages at main, as `[paths]`), `overlay.sh` (the
  framework repository's folders replaced by the packages' main, for starter and docs until
  they use the client), `darwin-as` / `darwin-ld` (darwin builds without Xcode).

On a branch, dependencies are the other packages' `main`. On a tag `vX.Y.Z`, they are
released versions, and the tag must match `ingot.toml`'s `version`.

## License

MIT — see [LICENSE](LICENSE).
