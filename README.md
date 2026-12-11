# MacCare

Native macOS storage inspection for macOS 13 and later. Select a folder to inspect local file usage, review unusual artifacts, find large files, compare duplicate data forks, or group visually similar images. The scanners and review workflow are read-only.

- Build and test using `swift build` and `swift test` in a fresh local SwiftPM build directory.
- Run `bash Scripts/package.sh` to build and ad-hoc sign a universal app, package a DMG, verify its checksum and print its preserved output directory.
- Run `python3 Scripts/benchmark.py <release-MacCareBenchmark> 10000` for the smallest synthetic fixture. The script keeps every fixture and result log.

Ad-hoc builds are for local validation. See [project status](docs/PROJECT_STATUS.md) and [validation results](docs/VALIDATION_RESULTS.md) for the current evidence and platform gaps.
