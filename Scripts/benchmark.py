"""Create and preserve a synthetic scan corpus plus timing evidence."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile


def run(binary: str, count: int) -> None:
    root = Path(tempfile.mkdtemp(prefix="maccare-benchmark-", dir="/private/tmp"))
    fixture = root / "fixture"
    fixture.mkdir()
    print(f"Preserved fixture and logs: {root}", flush=True)
    def capture(name: str, arguments: list[str]) -> subprocess.CompletedProcess:
        env = dict(os.environ, LC_ALL="C")
        result = subprocess.run([binary, str(fixture), *arguments],
                                capture_output=True, text=True, check=False, env=env)
        log = f"{result.stdout}{result.stderr}exit={result.returncode}\n"
        with (root / f"{name}.log").open("x") as file:
            file.write(log)
        print(f"{name}\n{log}", flush=True)
        return result

    previous = 0
    for size in (10_000, 50_000, 100_000, 500_000):
        if size > count:
            break
        for index in range(previous, size):
            with (fixture / f"{index:08}.sample").open("xb") as file:
                file.write(b"MacCare benchmark fixture\n")
        previous = size
        for iteration in (1, 2):
            result = capture(f"{size}-{iteration}", [])
            if result.returncode != 0 or f"entries={size} " not in result.stdout:
                raise SystemExit("Scan result does not match the fixture manifest")
    if count >= 50_000:
        result = capture(f"{count}-cancel", ["--cancel"])
        if result.returncode != 0:
            raise SystemExit("Cancellation was not observed before scan completion")


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[2] not in {"10000", "50000", "100000", "500000"}:
        raise SystemExit("Usage: python3 Scripts/benchmark.py <benchmark-binary> <maximum-fixture-count>")
    run(sys.argv[1], int(sys.argv[2]))
