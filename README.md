# Feel++ for Homebrew

This tap builds the [Feel++](https://feelpp.org/) C++ core from source on Apple Silicon.
It installs the shared library, headers, CMake package, command-line tools and mesh data.
Examples, toolboxes, MOR, the test suite and Python bindings are excluded.

## Install

Use native Homebrew on Apple Silicon. The CI runner uses macOS 26.
If you have the old tap, follow the [migration instructions](#migrate-from-feelppfeelpp) first.

```sh
brew tap feelpp/tap
brew trust --formula feelpp/tap/feelpp
brew install feelpp/tap/feelpp
brew test feelpp/tap/feelpp
```

On older Homebrew versions that lack `brew trust`, skip that command.
If serial HDF5 is linked, check its dependents before unlinking it. Feel++ uses
`hdf5-mpi` and Open MPI 5.

The test runs `feelpp_info` and builds an independent CMake project against
`Feelpp::feelpp`. On one and two MPI ranks it integrates 1 and `x + 2y` over the
unit square. Each run uses a fresh home directory and checks that GiNaC created
a compiled module without a compiler path override. The expected integrals are 1 and 1.5
because each coordinate integrates to 0.5. Both must agree within an absolute
tolerance of `1e-12` for roundoff, and each run must report the requested rank count.

## Migrate from feelpp/feelpp

The repository moved from `feelpp/homebrew-feelpp` to `feelpp/homebrew-tap`.
Check for installed packages before removing the old tap. Older receipts can omit
the tap name.

```sh
brew list --formula --full-name | grep -E '^feelpp/feelpp/|^(feelpp(-.*)?|petsc-feelpp|napp)$'
```

If no legacy packages remain, run `brew untap feelpp/feelpp` and follow the
[installation instructions](#install). Otherwise, keep the old tap and check
dependents with `brew uses --installed <formula>` for each listed package.
For an existing standalone core with no dependents, uninstall
that formula with `brew uninstall feelpp/feelpp/feelpp` before switching.
Never force an untap to remove packages still in use.

## Source and verification

[Formula/feelpp.rb](Formula/feelpp.rb) uses the standalone core archive from
[Feel++ releases](https://github.com/feelpp/feelpp/releases). It contains
the ten pinned source dependencies, their revisions in `SOURCE_REVISIONS`,
the license notices and the `feelpp-core.cmake` profile.
Homebrew verifies the archive SHA-256 before building offline.
The bundled nanoflann and indicators headers remain under `include/feelpp`.
The formula omits their global pkg-config files so standalone installations
can coexist with Feel++.
The library uses at most two compile jobs and the mesh tools build serially.
The other recipes have moved unchanged into `Formula/` to keep them discoverable.
Only `feelpp/tap/feelpp` is tested here.

For a stable update, set `FEELPP_HOMEBREW_TAP` to this checkout before running
`fpp-version bump` in the Feel++ repository. Review the URL and SHA-256 together.
Wait for both upstream release assets to be downloadable before opening the tap PR.
See the [core source guide](https://github.com/feelpp/feelpp/blob/develop/packaging/homebrew/core.md).

## Bottle verification

The [workflow](.github/workflows/homebrew.yml) runs two macOS 26 jobs on Apple Silicon.
The first builds the core with `brew install --build-bottle`, checks linkage and runs
`brew test`. It packages the tested installation and keeps the bottle as a workflow
artifact for one day. The workflow never publishes a release or updates the formula.

The second job checks that Feel++ is absent from the Cellar, verifies the SHA-256
from the build job and installs the downloaded bottle. It checks the tap and
`poured_from_bottle` in the Homebrew receipt to catch a fallback to a source build.
It checks linkage before installing the test dependencies and repeats the CMake
and MPI tests against the installed package.

Each job reports the elapsed time and maximum resident set size from macOS
`/usr/bin/time -l` for `brew install`, including dependency installation. The memory
figure is a per-process maximum. Concurrent compilers can use more memory in total.
The build summary also records the bottle size and SHA-256.
