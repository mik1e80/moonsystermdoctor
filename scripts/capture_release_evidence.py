"""Collect evidence for this exact Native CLI build; not a legal audit."""
from pathlib import Path
import hashlib
import os
import platform
import shutil
import subprocess

PIN = "v1.0.0-rc1+3c0520448 "
BINARY = Path("_build/native/release/build/cmd/doctor/doctor.exe")
EVIDENCE = Path("_build/release-evidence.txt")


def executable(name):
    path = shutil.which(name)
    if not path:
        raise RuntimeError(f"Required executable not found: {name}")
    return Path(path).resolve()


def capture(args, timeout=900):
    result = subprocess.run(
        [str(arg) for arg in args],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=True,
        text=True, encoding="utf-8", errors="replace", timeout=timeout,
    )
    if not result.stdout.strip():
        raise RuntimeError(f"Empty evidence from {args[0]}")
    return result.stdout.strip()


def sha256(path):
    with path.open("rb") as stream:
        h = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
        return h.hexdigest()


def inspector(system):
    if system == "Linux":
        return [executable("readelf"), "-d"]
    if system == "Darwin":
        return [executable("otool"), "-L"]
    if system == "Windows":
        for name in ("llvm-objdump", "objdump"):
            tool = shutil.which(name)
            if tool:
                return [Path(tool).resolve(), "-p"]
        tool = Path(os.environ.get("ProgramFiles", r"C:\Program Files")) / "LLVM/bin/llvm-objdump.exe"
        if tool.is_file():
            return [tool, "-p"]
        raise RuntimeError("Install llvm-objdump or objdump for PE dependency evidence")
    raise RuntimeError(f"Unsupported release platform: {system}")


def main():
    if EVIDENCE.exists():
        EVIDENCE.unlink()  # Do not accidentally package stale evidence after a failed build.
    git, moon, moonc = map(executable, ("git", "moon", "moonc"))
    source = capture([git, "rev-parse", "HEAD"])
    if os.environ.get("SOURCE_SHA", source) != source:
        raise RuntimeError("Source SHA differs from selected commit")
    status = subprocess.check_output(
        [str(git), "status", "--porcelain", "--untracked-files=no"]
    )
    if status.strip():
        raise RuntimeError("Build evidence requires a clean tracked checkout")
    compiler = capture([moonc, "-v"])
    if not compiler.startswith(PIN):
        raise RuntimeError(f"Pinned compiler required: {PIN.strip()}")
    if BINARY.exists():
        raise RuntimeError("Use a clean checkout or explicitly run moon clean first")
    versions = capture([moon, "version", "--all"])
    command = [moon, "build", "--target", "native", "--release", "--deny-warn", "cmd/doctor"]
    plan = capture(command + ["--dry-run"])
    if BINARY.exists():
        raise RuntimeError("Unexpected compiled binary after dry-run")
    build = capture(command + ["--verbose"])
    if not BINARY.is_file():
        raise RuntimeError("Expected CLI artifact missing after build")
    system = platform.system()
    inspect = inspector(system)
    dependencies = capture(inspect + [BINARY])
    # The actual verbose build log and dry-run plan are separate. Neither
    # a dynamic dependency report nor absence of a symbol proves static
    # linking provenance; the final distribution requires manual review.
    evidence = (
        f"source={source}\n"
        f"binary_sha256={sha256(BINARY)}\n"
        f"os={system}\narchitecture={platform.machine()}\n"
        f"moon_sha256={sha256(moon)}\nmoonc_sha256={sha256(moonc)}\n"
        "scope=Build evidence; not a completed static-link or license audit\n"
        f"\n[Toolchain version report]\n{versions}\n"
        f"\n[Dry-run plan (not execution)]\n{plan}\n"
        f"\n[Actual verbose build log]\n{build}\n"
        f"\n[Dynamic dependency / binary header report: {Path(inspect[0]).name}]\n{dependencies}\n"
    )
    EVIDENCE.write_text(evidence, encoding="utf-8", newline="\n")
    print(f"Captured release evidence for {source} ({system})")


if __name__ == "__main__":
    main()
