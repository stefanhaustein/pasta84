#!/usr/bin/env python3
"""Stage the PASTA/80 web IDE VFS bundle into docs/web/ide_vfs.js."""

import base64
import json
import os
import re
import subprocess
import sys
import tempfile
import time


INCLUDE_RE = re.compile(r"\{\$[iI]\s+([^}\s]+)\s*\}")


def compile_web_example(pasta80, ir4c, rtl_dir, pas_path):
    r1 = subprocess.run([pasta80, "--release", pas_path], capture_output=True, text=True)
    if r1.returncode != 0:
        return False
    ir4_path = os.path.splitext(pas_path)[0] + ".i4g"
    bc_path = os.path.splitext(pas_path)[0] + ".bc"
    r2 = subprocess.run(
        [ir4c, "-I", rtl_dir, "-t", "bc32", "--platform", "web", "-o", bc_path, ir4_path],
        capture_output=True,
        text=True,
    )
    return r2.returncode == 0


def collect_includes(seed_names, files_by_lower):
    included = set()
    queue = list(seed_names)
    while queue:
        cur = queue.pop()
        data = files_by_lower.get(cur.lower())
        if data is None:
            continue
        text = data.decode("latin1")
        for inc in INCLUDE_RE.findall(text):
            low = inc.lower()
            if low in files_by_lower and low not in included:
                included.add(low)
                queue.append(low)
    return included


def add_dir(vfs_map, vfs_prefix, host_dir, exts=(".ir4",)):
    for root, _, files in os.walk(host_dir):
        rel_root = os.path.relpath(root, host_dir)
        for name in sorted(files):
            if not name.endswith(exts):
                continue
            hp = os.path.join(root, name)
            vp = vfs_prefix if rel_root == "." else f"{vfs_prefix}/{rel_root}"
            vp = f"{vp}/{name}".replace("\\", "/")
            with open(hp, "rb") as f:
                vfs_map[vp] = base64.b64encode(f.read()).decode("ascii")


def main():
    pasta_dir = os.path.dirname(os.path.abspath(__file__))
    root_dir = os.path.dirname(pasta_dir)
    pasta80 = os.path.join(pasta_dir, "pasta80")
    ir4c = os.path.join(root_dir, "build", "ir4c")
    rtl_dir = os.path.join(pasta_dir, "rtl")
    ide_dir = os.path.join(pasta_dir, "ide")
    examples_dir = os.path.join(pasta_dir, "examples")
    web_build = os.path.join(root_dir, "build", "web")
    out_dir = os.path.join(root_dir, "docs", "web")

    for req in (
        pasta80,
        ir4c,
        os.path.join(web_build, "ir4c.bc"),
        os.path.join(web_build, "pasta80.bc"),
    ):
        if not os.path.exists(req):
            print(f"Error: {req} not found. Run 'make && make web' first.", file=sys.stderr)
            return 1

    os.makedirs(out_dir, exist_ok=True)
    vfs_map = {}

    with tempfile.TemporaryDirectory() as tmpdir:
        # 1. dolce.bc (pure IR4 chain-loader)
        dolce_ir4 = os.path.join(ide_dir, "dolce.ir4")
        dolce_bc = os.path.join(tmpdir, "dolce.bc")
        r_d = subprocess.run(
            [ir4c, "-I", rtl_dir, "-t", "bc32", "--platform", "web", "-o", dolce_bc, dolce_ir4],
            capture_output=True,
            text=True,
        )
        if r_d.returncode != 0:
            print(f"ir4c failed for {dolce_ir4}:\n{r_d.stdout}{r_d.stderr}", file=sys.stderr)
            return r_d.returncode
        with open(dolce_bc, "rb") as f:
            vfs_map["/bin/dolce.bc"] = base64.b64encode(f.read()).decode("ascii")

        # 2. pano.bc & tela.bc (Pascal IDE editor & sprite editor)
        for name, src in (
            ("pano.bc", os.path.join(ide_dir, "pano.pas")),
            ("tela.bc", os.path.join(ide_dir, "tela.pas")),
        ):
            r1 = subprocess.run([pasta80, "--release", src], capture_output=True, text=True)
            if r1.returncode != 0:
                print(f"pasta80 failed for {src}:\n{r1.stdout}{r1.stderr}", file=sys.stderr)
                return r1.returncode
            ir4_path = os.path.splitext(src)[0] + ".i4g"
            bc_path = os.path.join(tmpdir, name)
            r2 = subprocess.run(
                [ir4c, "-I", rtl_dir, "-t", "bc32", "--platform", "web", "-o", bc_path, ir4_path],
                capture_output=True,
                text=True,
            )
            if os.path.exists(ir4_path):
                os.remove(ir4_path)
            if r2.returncode != 0:
                print(f"ir4c failed for {ir4_path}:\n{r2.stdout}{r2.stderr}", file=sys.stderr)
                return r2.returncode
            with open(bc_path, "rb") as f:
                vfs_map[f"/bin/{name}"] = base64.b64encode(f.read()).decode("ascii")

    for name in ("pasta80.bc", "ir4c.bc"):
        with open(os.path.join(web_build, name), "rb") as f:
            vfs_map[f"/bin/{name}"] = base64.b64encode(f.read()).decode("ascii")

    add_dir(vfs_map, "/lib", os.path.join(root_dir, "lib"))
    add_dir(vfs_map, "/pasta84/rtl", rtl_dir, exts=(".ir4", ".pas", ".inc"))

    # Skip upstream hardware-specific examples under platform/ and WIP projects.
    skip_dirs = {"platform", "games/ants"}
    project_exts = (".pas", ".inc", ".tga", ".hlp", ".mcs", ".txt", ".md")
    with tempfile.TemporaryDirectory() as tmpdir:
        for root, dirs, files in os.walk(examples_dir):
            rel_root = os.path.relpath(root, examples_dir).replace("\\", "/")
            dirs[:] = sorted(
                d for d in dirs
                if not d.startswith(".") and d != "__pycache__"
                and (d if rel_root == "." else f"{rel_root}/{d}") not in skip_dirs
            )
            vfs_dir = "/examples" if rel_root == "." else f"/examples/{rel_root}"
            sub_tmp = tmpdir if rel_root == "." else os.path.join(tmpdir, rel_root)
            os.makedirs(sub_tmp, exist_ok=True)

            # Copy all sibling project/asset files first so {$i ...} includes resolve.
            dir_files = []
            files_by_lower = {}
            for name in sorted(files):
                src = os.path.join(root, name)
                if not os.path.isfile(src):
                    continue
                if not name.lower().endswith(project_exts):
                    continue
                with open(src, "rb") as f:
                    data = f.read()
                with open(os.path.join(sub_tmp, name), "wb") as f:
                    f.write(data)
                dir_files.append((name, data))
                files_by_lower[name.lower()] = data

            compiled_pas = set()
            for name, _ in dir_files:
                if name.endswith(".pas") and compile_web_example(
                    pasta80, ir4c, rtl_dir, os.path.join(sub_tmp, name)
                ):
                    compiled_pas.add(name.lower())

            included_files = collect_includes(compiled_pas, files_by_lower)
            for name, data in dir_files:
                low = name.lower()
                if low.endswith((".tga", ".md")):
                    vfs_map[f"{vfs_dir}/{name}"] = base64.b64encode(data).decode("ascii")
                elif low in compiled_pas or low in included_files:
                    vfs_map[f"{vfs_dir}/{name}"] = base64.b64encode(data).decode("ascii")
                elif compiled_pas and not low.endswith((".pas", ".inc")):
                    vfs_map[f"{vfs_dir}/{name}"] = base64.b64encode(data).decode("ascii")

    ir4_examples_dir = os.path.join(root_dir, "examples")
    if os.path.isdir(ir4_examples_dir):
        for name in sorted(os.listdir(ir4_examples_dir)):
            src = os.path.join(ir4_examples_dir, name)
            if os.path.isfile(src) and name.lower().endswith((".ir4", ".tga")):
                with open(src, "rb") as f:
                    vfs_map[f"/examples/ir4/{name}"] = base64.b64encode(f.read()).decode("ascii")

    bundle_mtime_ms = int(time.time() * 1000)
    r_ts = subprocess.run(
        ["git", "-C", root_dir, "log", "-1", "--format=%ct"],
        capture_output=True,
        text=True,
    )
    if r_ts.returncode == 0 and r_ts.stdout.strip().isdigit():
        bundle_mtime_ms = int(r_ts.stdout.strip()) * 1000

    out_js = os.path.join(out_dir, "ide_vfs.js")
    with open(out_js, "w", encoding="ascii") as f:
        f.write(f"window.IR4_IDE_VFS_MTIME = {bundle_mtime_ms};\n")
        f.write("window.IR4_IDE_VFS = ")
        json.dump(vfs_map, f, separators=(",", ":"))
        f.write(";\n")
    print(f"Built {os.path.relpath(out_js, root_dir)} ({os.path.getsize(out_js)} bytes, {len(vfs_map)} files)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
