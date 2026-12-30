#!/usr/bin/env python3
"""Compile selected PASTA/80 example programs into docs/web/*.js payloads."""

import os
import shutil
import subprocess
import sys
import tempfile

DEMOS = [
    ("2048", "games/2048.pas"),
    ("boing", "graphics/boing.pas"),
    ("life", "games/life.pas"),
    ("hat", "graphics/hat.pas"),
    ("wire3d", "graphics/wire3d.pas"),
]


def main():
    pasta_dir = os.path.dirname(os.path.abspath(__file__))
    root_dir = os.path.dirname(pasta_dir)
    pasta80 = os.path.join(pasta_dir, "pasta80")
    ir4c = os.path.join(root_dir, "build", "ir4c")
    rtl_dir = os.path.join(pasta_dir, "rtl")
    examples_dir = os.path.join(pasta_dir, "examples")
    out_dir = os.path.join(root_dir, "docs", "web")

    if not os.path.exists(pasta80):
        print(f"Error: {pasta80} not found. Build it with: (cd {pasta_dir} && fpc pasta80.pas)", file=sys.stderr)
        return 1
    if not os.path.exists(ir4c):
        print(f"Error: {ir4c} not found. Build IR4th first with: make", file=sys.stderr)
        return 1

    os.makedirs(out_dir, exist_ok=True)

    with tempfile.TemporaryDirectory() as tmpdir:
        for name, rel_pas in DEMOS:
            src_pas = os.path.join(examples_dir, rel_pas)
            tmp_pas = os.path.join(tmpdir, f"{name}.pas")
            tmp_ir4 = os.path.join(tmpdir, f"{name}.i4g")
            out_js = os.path.join(out_dir, f"{name}.js")

            shutil.copy2(src_pas, tmp_pas)
            r1 = subprocess.run([pasta80, "--release", tmp_pas], capture_output=True, text=True)
            if r1.returncode != 0:
                print(f"pasta80 failed for {name}.pas:\n{r1.stdout}{r1.stderr}", file=sys.stderr)
                return r1.returncode

            r2 = subprocess.run(
                [ir4c, "-I", rtl_dir, "-t", "web-js", "-o", out_js, tmp_ir4],
                capture_output=True,
                text=True,
            )
            if r2.returncode != 0:
                print(f"ir4c failed for {name}.i4g:\n{r2.stdout}{r2.stderr}", file=sys.stderr)
                return r2.returncode

            print(f"Built {os.path.relpath(out_js, root_dir)} ({os.path.getsize(out_js)} bytes)")

    return 0


if __name__ == "__main__":
    sys.exit(main())
