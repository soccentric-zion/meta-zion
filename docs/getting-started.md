# Getting started with meta-zion

## Prerequisites

- Make and a POSIX shell for `make test`; Docker (privileged) for the update and disk tests.
- A Zion-OS checkout to build images.

## Build

Not applicable: this repository has no build step (`make build` is a no-op). Build images from Zion-OS.

## Run

Not applicable: the layer is consumed by the Zion-OS build.

## Test

```bash
make test        # check the scripts of the layer
make test-disk   # disk and update scripts (Docker, privileged)
```

## Troubleshooting

- Development builds follow the tip of every component's `master`; pin revisions with `scripts/pin-release-revisions.sh` for a release.
