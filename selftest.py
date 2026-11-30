#!/usr/bin/env python3
"""PASTA/80 cross-target test runner and report card generator."""

import argparse
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time

SUITES = [
    ("core", 1572),
    ("heap", 26),
    ("files", 194),
    ("more", 49),
    ("params", 6),
    ("sound", 4),
    ("overlays", 32),
]

ALL_TARGETS = ["agon", "arm64", "c64", "cpm", "virt", "web", "x16", "x16gs", "zx81"]

TARGET_INFO = {
    "agon": {
        "label": "Agon",
        "arch": "eZ80 ADL (24-bit int, 24-bit addr)",
        "suites": {"core", "heap", "files", "more", "params", "sound", "overlays"},
    },
    "arm64": {
        "label": "ARM64",
        "arch": "AArch64 JIT (64-bit int, 64-bit addr)",
        "suites": {"core", "heap", "files", "more", "params", "sound", "overlays"},
    },
    "c64": {
        "label": "C64",
        "arch": "6502 (16-bit int, 16-bit addr)",
        "suites": {"heap", "files", "more", "sound", "overlays"},
    },
    "cpm": {
        "label": "CP/M",
        "arch": "Z80 (16-bit int, 16-bit addr)",
        "suites": {"heap", "files", "more", "params", "sound", "overlays"},
    },
    "virt": {
        "label": "RV32",
        "arch": "QEMU RISC-V virt (32-bit int, 32-bit addr)",
        "suites": {"core", "heap", "more", "sound", "overlays"},
    },
    "web": {
        "label": "Web",
        "arch": "Bytecode VM bc32 (32-bit int, 32-bit addr)",
        "suites": {"core", "heap", "more", "sound", "overlays"},
    },
    "x16": {
        "label": "X16",
        "arch": "65C02 (16-bit int, 16-bit addr, Low RAM .prg)",
        "suites": {"heap", "more", "sound", "overlays"},
    },
    "x16gs": {
        "label": "X16GS",
        "arch": "W65C816 (16-bit int, 24-bit addr)",
        "suites": {"core", "heap", "files", "more", "params", "sound", "overlays"},
    },
    "zx81": {
        "label": "ZX81",
        "arch": "Z80 (16-bit int, 16-bit addr, 48 KB RAM)",
        "suites": {"heap", "more", "sound", "overlays"},
    },
}


def repo_root():
    return os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))


def pasta_version(root):
    p80 = os.path.join(root, "pasta84", "pasta80")
    if os.path.isfile(p80) and os.access(p80, os.X_OK):
        res = subprocess.run([p80, "--version"], capture_output=True, text=True)
        if res.returncode == 0 and res.stdout.strip():
            return res.stdout.strip()
    return "1.00"


def find_js_runner():
    node = shutil.which("node")
    if node:
        return [node]
    jsc = "/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc"
    if os.path.isfile(jsc) and os.access(jsc, os.X_OK):
        return [jsc]
    return None


def find_x16emu(root):
    emu = os.environ.get("X16_EMU") or os.path.join(root, "x16-emulator", "build", "x16emu")
    rom = os.environ.get("X16_ROM") or os.path.expanduser("~/opt/x16emu_macos_m1-r49/rom.bin")
    if os.path.isfile(emu) and os.access(emu, os.X_OK) and os.path.isfile(rom):
        return emu, rom
    return None, None


def find_agon_emu():
    cand = os.environ.get("AGON_EMU") or os.path.expanduser(
        "~/opt/fab-agon-emulator/fab-agon-emulator"
    )
    if os.path.isfile(cand) and os.access(cand, os.X_OK):
        return cand
    which = shutil.which("fab-agon-emulator")
    return which


def find_zesarux():
    cand = os.environ.get("ZESARUX_EMU") or "/Applications/zesarux.app/Contents/MacOS/zesarux"
    if os.path.isfile(cand) and os.access(cand, os.X_OK):
        return cand
    return shutil.which("zesarux")


def target_available(root, target):
    if target == "arm64":
        return platform.machine().lower() in ("arm64", "aarch64"), "non-arm64 host"
    if target == "c64":
        return (shutil.which("x64sc") is not None), "x64sc not found"
    if target in ("x16gs", "x16"):
        emu, rom = find_x16emu(root)
        return (emu is not None), "x16emu or rom.bin not found"
    if target == "agon":
        emu = find_agon_emu()
        return (emu is not None), "fab-agon-emulator not found"
    if target == "cpm":
        return (shutil.which("tnylpo") is not None), "tnylpo not found"
    if target == "virt":
        return (shutil.which("qemu-system-riscv32") is not None), "qemu-system-riscv32 not found"
    if target == "web":
        return (find_js_runner() is not None), "node / jsc not found"
    if target == "zx81":
        return (find_zesarux() is not None), "zesarux not found"
    return False, "unknown target"


def parse_counts(text):
    clean = text.replace("\r", "\n")
    mp = re.findall(r"Passed assertions:\s*(\d+)", clean)
    mf = re.findall(r"Failed assertions:\s*(\d+)", clean)
    if not mp or not mf:
        return None, None, []
    cur_sec = ""
    failures = []
    for raw_line in clean.splitlines():
        line = raw_line.strip()
        msec = re.match(r"^---\s*(\S+)\s*---$", line)
        if msec:
            cur_sec = msec.group(1)
            continue
        mfail = re.search(r"Assertion failed in .*?([A-Za-z0-9_.-]+\.(?:pas|inc)) line (\d+)", line)
        if mfail:
            loc = f"{mfail.group(1)}:{mfail.group(2)}"
            if cur_sec:
                loc += f" ({cur_sec})"
            failures.append(loc)
    return int(mp[-1]), int(mf[-1]), failures


def compile_pas_to_ir4(root, suite, workdir):
    p80 = os.path.join(root, "pasta84", "pasta80")
    src = os.path.join(root, "pasta84", "tests", f"{suite}.pas")
    dst_pas = os.path.join(workdir, f"{suite}.pas")
    shutil.copyfile(src, dst_pas)
    if suite == "more":
        shutil.copyfile(
            os.path.join(root, "pasta84", "tests", "more.inc"),
            os.path.join(workdir, "more.inc"),
        )
    env = os.environ.copy()
    env["HOME"] = workdir
    res = subprocess.run([p80, dst_pas], env=env, capture_output=True)
    if res.returncode != 0:
        return None
    return os.path.join(workdir, f"{suite}.ir4")


def run_with_timeout(cmd, timeout=45, **kwargs):
    try:
        return subprocess.run(cmd, timeout=timeout, capture_output=True, **kwargs)
    except subprocess.TimeoutExpired:
        return None


def run_x16_one(emu, rom, target, suite, uname, workdir, timeout=20, realtime=False):
    bas_lines = []
    if suite == "params":
        msg = b"IR4A\x04\x00TIC\x00TAC\x00TOE\x00"
        pokes = ",".join(str(b) for b in msg)
        bas_lines.append("NEW")
        bas_lines.append(f"10 FOR I=0 TO {len(msg) - 1}:READ B:POKE $0500+I,B:NEXT")
        bas_lines.append(f"20 DATA {pokes}")
        bas_lines.append("RUN")
    elif target == "x16gs":
        bas_lines.append("POKE $0500,0")
    bas_lines.append(f'PRINT"@@BEGIN_{uname}"')
    bas_lines.append(f'LOAD"{uname}.PRG"')
    bas_lines.append("RUN")
    bas_lines.append(f'PRINT"@@END_{uname}"')
    bas_lines.append("POWEROFF")
    bas_path = os.path.join(workdir, f"run_{suite}.bas")
    with open(bas_path, "w", encoding="ascii") as f:
        f.write("\n".join(bas_lines) + "\n")

    cmd = [emu]
    if target == "x16gs":
        cmd += ["-gs", "-mhz", "12"]
    else:
        cmd += ["-mhz", "8"]
    cmd += [
        "-rom",
        rom,
        "-fsroot",
        workdir,
        "-bas",
        bas_path,
        "-echo",
        "raw",
        "-sound",
        "none",
    ]
    if not realtime:
        cmd.append("-warp")
    env = os.environ.copy()
    env["SDL_VIDEODRIVER"] = "dummy"
    proc = run_with_timeout(cmd, timeout=timeout, env=env)
    if proc is None:
        return None, None
    raw = proc.stdout.decode("latin1", errors="replace").replace("\r", "\n")
    m = re.search(rf"@@BEGIN_{uname}\n(.*?)@@END_{uname}", raw, flags=re.DOTALL)
    return parse_counts(m.group(1) if m else "")


def run_x16_family(root, target, suites_to_run, workdir, realtime=False):
    emu, rom = find_x16emu(root)
    ir4c = os.path.join(root, "build", "ir4c")
    rtl = os.path.join(root, "pasta84", "rtl")
    results = {}

    compiled = []
    for suite in suites_to_run:
        ir4 = compile_pas_to_ir4(root, suite, workdir)
        if not ir4:
            results[suite] = (None, None)
            continue
        prg = os.path.join(workdir, f"{suite}.prg")
        res = subprocess.run(
            [ir4c, "-I", rtl, "-t", target, "-o", prg, ir4],
            capture_output=True,
        )
        if res.returncode != 0:
            results[suite] = (None, None)
            continue
        compiled.append((suite, suite.upper()))

    if not compiled:
        return results

    if target != "x16gs":
        tmo = 60 if realtime else 10
        for suite, uname in compiled:
            results[suite] = run_x16_one(
                emu, rom, target, suite, uname, workdir, timeout=tmo, realtime=realtime
            )
        return results

    bas_lines = []
    for suite, uname in compiled:
        if suite == "params":
            msg = b"IR4A\x04\x00TIC\x00TAC\x00TOE\x00"
            pokes = ",".join(str(b) for b in msg)
            bas_lines.append("NEW")
            bas_lines.append(f"10 FOR I=0 TO {len(msg) - 1}:READ B:POKE $0500+I,B:NEXT")
            bas_lines.append(f"20 DATA {pokes}")
            bas_lines.append("RUN")
        else:
            bas_lines.append("POKE $0500,0")
        bas_lines.append(f'PRINT"@@BEGIN_{uname}"')
        bas_lines.append(f'LOAD"{uname}.PRG"')
        bas_lines.append("RUN")
        bas_lines.append(f'PRINT"@@END_{uname}"')

    bas_lines.append("POWEROFF")
    bas_path = os.path.join(workdir, "run_suites.bas")
    with open(bas_path, "w", encoding="ascii") as f:
        f.write("\n".join(bas_lines) + "\n")

    cmd = [
        emu,
        "-gs",
        "-mhz",
        "12",
        "-rom",
        rom,
        "-fsroot",
        workdir,
        "-bas",
        bas_path,
        "-echo",
        "raw",
        "-sound",
        "none",
    ]
    if not realtime:
        cmd.append("-warp")
    env = os.environ.copy()
    env["SDL_VIDEODRIVER"] = "dummy"
    proc = run_with_timeout(cmd, timeout=(300 if realtime else 60), env=env)
    if proc is None:
        tmo = 90 if realtime else 20
        for suite, uname in compiled:
            results[suite] = run_x16_one(
                emu, rom, target, suite, uname, workdir, timeout=tmo, realtime=realtime
            )
        return results
    raw = proc.stdout.decode("latin1", errors="replace").replace("\r", "\n")

    for suite, uname in compiled:
        m = re.search(
            rf"@@BEGIN_{uname}\n(.*?)@@END_{uname}",
            raw,
            flags=re.DOTALL,
        )
        chunk = m.group(1) if m else ""
        results[suite] = parse_counts(chunk)
    return results


def run_agon(root, suites_to_run, workdir, realtime=False):
    emu = find_agon_emu()
    emu_dir = os.path.dirname(emu)
    emu_bin = "./" + os.path.basename(emu)
    ir4c = os.path.join(root, "build", "ir4c")
    rtl = os.path.join(root, "pasta84", "rtl")
    sd_dir = os.path.join(workdir, "sdcard")
    os.makedirs(sd_dir, exist_ok=True)
    results = {}

    vdu_ir4 = os.path.join(workdir, "vdu2.ir4")
    vdu_bin = os.path.join(sd_dir, "vdu2.bin")
    with open(vdu_ir4, "w", encoding="ascii") as f:
        f.write('require "stdio.ir4"\nfn main ( ) 2 emit end\n')
    subprocess.run([ir4c, "-t", "agon", "-o", vdu_bin, vdu_ir4], capture_output=True)

    for suite in suites_to_run:
        ir4 = compile_pas_to_ir4(root, suite, workdir)
        if not ir4:
            results[suite] = (None, None)
            continue
        bin_path = os.path.join(sd_dir, f"{suite}.bin")
        res = subprocess.run(
            [ir4c, "-I", rtl, "-t", "agon", "-o", bin_path, ir4],
            capture_output=True,
        )
        if res.returncode != 0:
            results[suite] = (None, None)
            continue
        log_path = os.path.join(workdir, f"{suite}_agon.log")
        if os.path.exists(log_path):
            os.remove(log_path)
        run_cmd = "run . TIC TAC     TOE" if suite == "params" else "run"
        autoexec = os.path.join(sd_dir, "autoexec.txt")
        with open(autoexec, "w", encoding="ascii") as f:
            f.write(f"load vdu2.bin\nrun\nload {suite}.bin\n{run_cmd}\n")

        env = os.environ.copy()
        env["SDL_AUDIODRIVER"] = "dummy"
        env["SDL_VIDEO_DRIVER"] = "dummy"
        env["SDL_VIDEODRIVER"] = "dummy"
        agon_cmd = [emu_bin]
        if not realtime:
            agon_cmd.append("-u")
        agon_cmd += [
            "--sdcard",
            sd_dir,
            "--printer-file",
            log_path,
            "--debugger",
            "-b",
            "0x000d5f",
        ]
        run_with_timeout(
            agon_cmd,
            timeout=(120 if realtime else 45),
            cwd=emu_dir,
            env=env,
            input=b"continue\nexit\n",
        )
        txt = ""
        if os.path.isfile(log_path):
            with open(log_path, "rb") as lf:
                txt = lf.read().decode("latin1", errors="replace")
        results[suite] = parse_counts(txt)
    return results


def decode_c64_monlog(log_text):
    out = []
    charset = 0
    for m in re.finditer(r"\.C:e716 .*? - A:([0-9A-F]{2})", log_text):
        b = int(m.group(1), 16)
        if b == 14:
            charset = 1
        elif b == 142:
            charset = 0
        elif b == 13:
            out.append("\n")
        elif charset == 1 and 0x41 <= b <= 0x5A:
            out.append(chr(b + 32))
        elif charset == 1 and 0xC1 <= b <= 0xDA:
            out.append(chr(b - 128))
        elif b == 0xA4:
            out.append("_")
        elif b == 0xDD:
            out.append("|")
        elif 32 <= b <= 126:
            out.append(chr(b))
    return "".join(out)


def run_c64(root, suites_to_run, workdir, realtime=False):
    ir4c = os.path.join(root, "build", "ir4c")
    rtl = os.path.join(root, "pasta84", "rtl")
    home_tmp = os.path.join(workdir, "vice_home")
    fs_dir = os.path.join(workdir, "fs8")
    os.makedirs(home_tmp, exist_ok=True)
    os.makedirs(fs_dir, exist_ok=True)
    results = {}

    for suite in suites_to_run:
        ir4 = compile_pas_to_ir4(root, suite, workdir)
        if not ir4:
            results[suite] = (None, None)
            continue
        prg = os.path.join(workdir, f"{suite}.prg")
        res = subprocess.run(
            [ir4c, "-I", rtl, "-t", "c64", "-o", prg, ir4],
            capture_output=True,
        )
        if res.returncode != 0:
            results[suite] = (None, None)
            continue

        mon_txt = os.path.join(workdir, f"mon_{suite}.txt")
        mon_log = os.path.join(workdir, f"mon_{suite}.log")
        with open(mon_txt, "w", encoding="ascii") as mf:
            mf.write("trace exec e716\n")
        if os.path.exists(mon_log):
            os.remove(mon_log)

        env = os.environ.copy()
        env["HOME"] = home_tmp
        cmd = [
            "x64sc",
            "-console",
            "+confirmonexit",
            "-sounddev",
            "dummy",
            "-drive8type",
            "0",
            "-trapdevice8",
            "-busdevice8",
            "+drive8truedrive",
            "-fs8",
            fs_dir,
            "-moncommands",
            mon_txt,
            "-monlog",
            "-monlogname",
            mon_log,
            "-autostartprgmode",
            "1",
            "-autostart",
            prg,
        ]
        if not realtime:
            cmd.insert(3, "-warp")
        proc = subprocess.Popen(
            cmd,
            env=env,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        if realtime:
            timeout = 600 if suite == "files" else (300 if suite == "more" else 90)
        else:
            timeout = 60 if suite == "files" else (30 if suite == "more" else 15)
        t0 = time.monotonic()
        txt = ""
        while time.monotonic() - t0 < timeout:
            if os.path.exists(mon_log):
                with open(mon_log, "r", encoding="latin1", errors="replace") as lf:
                    txt = decode_c64_monlog(lf.read())
                if re.search(r"Failed assertions:\s*\d+\n\*{10,}", txt):
                    break
            if proc.poll() is not None:
                break
            time.sleep(0.1)
        if proc.poll() is None:
            proc.kill()
        proc.wait()
        results[suite] = parse_counts(txt)
    return results


def run_zx81(root, suites_to_run, workdir, realtime=False):
    emu = find_zesarux()
    ir4c = os.path.join(root, "build", "ir4c")
    rtl = os.path.join(root, "pasta84", "rtl")
    results = {}

    for suite in suites_to_run:
        ir4 = compile_pas_to_ir4(root, suite, workdir)
        if not ir4:
            results[suite] = (None, None)
            continue
        p_path = os.path.join(workdir, f"{suite}.p")
        res = subprocess.run(
            [ir4c, "-I", rtl, "-t", "zx81", "-o", p_path, ir4],
            capture_output=True,
        )
        if res.returncode != 0:
            results[suite] = (None, None)
            continue

        cmd = [
            emu,
            "--noconfigfile",
            "--machine",
            "ZX81",
            "--zx8081mem",
            "48",
            "--vo",
            "simpletext",
            "--ao",
            "null",
            "--quickexit",
            "--snap",
            p_path,
        ]
        if not realtime:
            cmd[7:7] = ["--emulatorspeed", "1000"]
        proc = subprocess.Popen(
            cmd,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
        os.set_blocking(proc.stdout.fileno(), False)
        buf = bytearray()
        if realtime:
            timeout = 300 if suite == "more" else (180 if suite in ("heap", "overlays") else 90)
        else:
            timeout = 20 if suite == "more" else 12
        t0 = time.monotonic()
        txt = ""
        while time.monotonic() - t0 < timeout:
            chunk = proc.stdout.read(4096)
            if chunk:
                buf.extend(chunk)
                txt = buf.decode("latin1", "replace").replace("\r", "\n")
                if re.search(r"FAILED ASSERTIONS:\s*\d+\n\*{10,}", txt):
                    break
            else:
                if proc.poll() is not None:
                    break
                time.sleep(0.05)
        if proc.poll() is None:
            proc.kill()
        proc.wait()
        # Normalize uppercase ZX81 simpletext output for parse_counts
        norm = re.sub(
            r"PASSED ASSERTIONS:\s*(\d+)",
            r"Passed assertions: \1",
            txt,
        )
        norm = re.sub(
            r"FAILED ASSERTIONS:\s*(\d+)",
            r"Failed assertions: \1",
            norm,
        )
        results[suite] = parse_counts(norm)
    return results


def run_single_host_suite(root, target, suite, workdir):
    ir4 = compile_pas_to_ir4(root, suite, workdir)
    if not ir4:
        return None, None
    ir4c = os.path.join(root, "build", "ir4c")
    rtl = os.path.join(root, "pasta84", "rtl")

    if target == "arm64":
        out_bin = os.path.join(workdir, f"{suite}_arm64.bin")
        cmd = [ir4c, "-I", rtl, "-t", "arm64", "-o", out_bin, "--run", ir4]
        if suite == "params":
            cmd += ["--", "TIC", "TAC", "TOE"]
        res = run_with_timeout(cmd, timeout=30, cwd=workdir)
        if res is None:
            return None, None
        return parse_counts(res.stdout.decode("latin1", errors="replace"))

    if target == "cpm":
        out_com = os.path.join(workdir, f"{suite}.com")
        res = subprocess.run(
            [ir4c, "-I", rtl, "-t", "cpm", "-o", out_com, ir4],
            capture_output=True,
        )
        if res.returncode != 0:
            return None, None
        cmd = ["tnylpo", f"{suite}.com"]
        if suite == "params":
            cmd += ["TIC", "TAC", "TOE"]
        res = run_with_timeout(cmd, timeout=30, cwd=workdir)
        if res is None:
            return None, None
        return parse_counts(res.stdout.decode("latin1", errors="replace"))

    if target == "virt":
        out_elf = os.path.join(workdir, f"{suite}.elf")
        res = subprocess.run(
            [ir4c, "-I", rtl, "-t", "virt", "-o", out_elf, ir4],
            capture_output=True,
        )
        if res.returncode != 0:
            return None, None
        res = run_with_timeout(
            [
                "qemu-system-riscv32",
                "-machine",
                "virt",
                "-cpu",
                "rv32",
                "-bios",
                "none",
                "-nographic",
                "-kernel",
                out_elf,
            ],
            timeout=30,
            cwd=workdir,
        )
        if res is None:
            return None, None
        return parse_counts(res.stdout.decode("latin1", errors="replace"))

    if target == "web":
        out_bin = os.path.join(workdir, f"{suite}_web.bin")
        res = subprocess.run(
            [ir4c, "-I", rtl, "-t", "bc32", "--platform", "web", "-o", out_bin, ir4],
            capture_output=True,
        )
        if res.returncode != 0:
            return None, None
        js = find_js_runner()
        vm_js = os.path.join(root, "tools", "web", "ir4_vm.js")
        if os.path.basename(js[0]) == "jsc":
            cmd = js + [vm_js, "--", out_bin]
        else:
            cmd = js + [vm_js, out_bin]
        res = run_with_timeout(cmd, timeout=30, cwd=workdir)
        if res is None:
            return None, None
        return parse_counts(res.stdout.decode("latin1", errors="replace"))

    return None, None


def run_target(root, target, realtime=False):
    info = TARGET_INFO[target]
    supported = info["suites"]
    suites_list = [s for s, _ in SUITES if s in supported]
    t0 = time.monotonic()
    with tempfile.TemporaryDirectory(prefix=f"pasta84_{target}_", dir=os.path.join(root, "build")) as workdir:
        if target in ("x16gs", "x16"):
            raw_res = run_x16_family(root, target, suites_list, workdir, realtime=realtime)
        elif target == "agon":
            raw_res = run_agon(root, suites_list, workdir, realtime=realtime)
        elif target == "c64":
            raw_res = run_c64(root, suites_list, workdir, realtime=realtime)
        elif target == "zx81":
            raw_res = run_zx81(root, suites_list, workdir, realtime=realtime)
        else:
            raw_res = {}
            for s in suites_list:
                raw_res[s] = run_single_host_suite(root, target, s, workdir)
    elapsed = time.monotonic() - t0

    suite_rows = {}
    all_failures = []
    pass_total = 0
    fail_total = 0
    expected_total = 0
    missing_any = False

    for s, exp in SUITES:
        if s not in supported:
            suite_rows[s] = ("n/a", None, None)
        else:
            expected_total += exp
            entry = raw_res.get(s)
            if not entry or entry[0] is None or entry[1] is None or (entry[0] + entry[1]) == 0:
                suite_rows[s] = ("???", None, None)
                missing_any = True
            else:
                p, f = entry[0], entry[1]
                fails = entry[2] if len(entry) > 2 else []
                suite_rows[s] = ("ran", p, f)
                pass_total += p
                fail_total += f
                all_failures.extend(fails)

    ok = (not missing_any) and (fail_total == 0) and (pass_total + fail_total == expected_total)
    return {
        "target": target,
        "label": info["label"],
        "arch": info["arch"],
        "rows": suite_rows,
        "failures": all_failures,
        "passed": pass_total,
        "failed": fail_total,
        "expected": expected_total,
        "missing": missing_any,
        "ok": ok,
        "elapsed": elapsed,
    }


def format_report_card(version, host_desc, res, use_color=False, show_time=True):
    out = [
        "======================================",
        f"Results of PASTA/80 version {version} tests",
        "======================================",
        "",
    ]
    route = f"{host_desc} ---> {res['label']}"
    pad = max(0, (38 - len(route)) // 2)
    out.append(" " * pad + route)
    out.append("")
    out.append(f"{'Tests':>8}  {'Cases':>8}  {'Passed':>8}  {'Failed':>8}")
    out.append("--------  --------  --------  --------")
    for s, _ in SUITES:
        kind, p, f = res["rows"][s]
        if kind == "n/a":
            out.append(f"{s:>8}  {'n/a':>8}  {'n/a':>8}  {'n/a':>8}")
        elif kind == "???":
            out.append(f"{s:>8}  {'???':>8}  {'???':>8}  {'???':>8}")
        else:
            out.append(f"{s:>8}  {p + f:>8}  {p:>8}  {f:>8}")
    out.append("--------  --------  --------  --------")
    tot = res["passed"] + res["failed"]
    out.append(f"{'Total':>8}  {tot:>8}  {res['passed']:>8}  {res['failed']:>8}")
    out.append("")
    if not res["missing"] and tot != res["expected"]:
        out.append(f"Wrong number of tests ({res['expected']} expected)!")
        out.append("")

    if res["ok"]:
        badge = "\033[1;30;42m   PASS   \033[0m" if use_color else "[  PASS  ]"
    else:
        badge = "\033[1;37;41m   FAIL   \033[0m" if use_color else "[  FAIL  ]"
    out.append(" " * 14 + badge)
    if show_time:
        out.append("")
        out.append(f"Tests finished ({res['elapsed']:.3f}s).")
    return "\n".join(out)


def print_report_card(version, host_desc, res, use_color=True, show_time=True):
    print(format_report_card(version, host_desc, res, use_color=use_color, show_time=show_time))
    print(flush=True)


def format_cell_short(row, exp):
    kind, p, f = row
    if kind in ("n/a", "???"):
        return kind
    if p + f != exp:
        return f"*{p}"
    return str(p)


SUITE_SHORT = {
    "params": "prm",
    "sound": "snd",
    "overlays": "ovl",
}


def print_summary_matrix(results, show_time=True):
    ordered = sorted(results, key=lambda r: r["label"].lower())
    suite_names = [s for s, _ in SUITES]
    suite_exp = dict(SUITES)
    total_exp = sum(exp for _, exp in SUITES)
    col_defs = [SUITE_SHORT.get(s, s) for s in suite_names] + ["Total"]
    if show_time:
        col_defs.append("Time")
    t_col_width = max([len("Expected")] + [len(r["label"]) for r in ordered])

    exp_cells = [str(suite_exp[s]) for s in suite_names] + [str(total_exp)]
    if show_time:
        exp_cells.append("")
    rows_formatted = [("    ", "Expected", exp_cells)]

    for r in ordered:
        icon = "PASS" if r["ok"] else "FAIL"
        cells = [format_cell_short(r["rows"][s], suite_exp[s]) for s in suite_names]
        tot = r["passed"] + r["failed"]
        if not r["missing"] and tot == total_exp:
            tot_cell = str(r["passed"])
        else:
            tot_cell = f"*{r['passed']}"
        cells.append(tot_cell)
        if show_time:
            cells.append(f"{r['elapsed']:.2f}s")
        rows_formatted.append((icon, r["label"], cells))

    widths = []
    for ci, cname in enumerate(col_defs):
        w = max([len(cname)] + [len(cells[ci]) for _, _, cells in rows_formatted])
        widths.append(w)

    hdr = f"      {'Target':<{t_col_width}}" + "".join(f"  {c:>{w}}" for c, w in zip(col_defs, widths))
    sep = "----  " + "-" * t_col_width + "".join("  " + "-" * w for w in widths)
    print("======================================")
    print("Cross-Target Summary")
    print("======================================")
    print()
    print(hdr)
    print(sep)
    for icon, label, cells in rows_formatted:
        line = (
            f"{icon}  {label:<{t_col_width}}"
            + "".join(f"  {cell:>{w}}" for cell, w in zip(cells, widths))
        ).rstrip()
        print(line)
    print()


def heading_slug(label):
    return re.sub(r"[^a-z0-9 -]", "", label.lower()).replace(" ", "-")


def format_md_cell(target, suite, row, exp):
    kind, p, f = row
    if kind == "n/a":
        if suite == "core":
            return "¹⁾n/a"
        if suite in ("files", "params"):
            return "³⁾n/a"
        return "n/a"
    if kind == "???":
        return "⁴⁾???"
    if p + f != exp:
        return f"⁴⁾{p}"
    if f > 0 and target in ("agon", "arm64", "virt", "web") and suite in ("core", "more", "params"):
        return f"²⁾{p}"
    return str(p)


def row_status_icon(r, suite_names, suite_exp):
    if r["ok"]:
        return "🟩"
    for s in suite_names:
        kind, p, f = r["rows"][s]
        exp = suite_exp[s]
        if kind == "???":
            return "🟥"
        if kind == "ran":
            if p + f != exp:
                return "🟥"
            if f > 0 and not (
                r["target"] in ("agon", "arm64", "virt", "web")
                and s in ("core", "more", "params")
            ):
                return "🟥"
    return "🟦"


def write_docs_markdown(root, version, host_desc, results, skipped):
    out_path = os.path.join(root, "docs", "frontend", "pasta80", "test-results.md")
    ordered = sorted(results, key=lambda r: r["label"].lower())
    suite_names = [s for s, _ in SUITES]
    suite_exp = dict(SUITES)
    total_exp = sum(exp for _, exp in SUITES)
    hdr_cols = suite_names + ["Total", "Time"]
    exp_md = [str(suite_exp[s]) for s in suite_names] + [str(total_exp), ""]

    lines = [
        "# PASTA/80 Cross-Target Test Results",
        "",
        f"Automated results from running the PASTA/80 v{version} test suites across IR4(th) targets with pasta84/selftest.py.",
        "",
        "## Results Matrix (Passed Assertions)",
        "",
        "|  | Target | " + " | ".join(hdr_cols) + " |",
        "| :---: | --- | " + " | ".join("---:" for _ in hdr_cols) + " |",
        "|  | Expected | " + " | ".join(exp_md) + " |",
    ]
    for r in ordered:
        icon = row_status_icon(r, suite_names, suite_exp)
        cells = []
        for s in suite_names:
            cells.append(format_md_cell(r["target"], s, r["rows"][s], suite_exp[s]))
        cells.append(f"{r['passed']}")
        cells.append(f"{r['elapsed']:.2f}s")
        slug = heading_slug(r["label"])
        lines.append(f"| {icon} | [{r['label']}](#{slug}) | " + " | ".join(cells) + " |")

    lines.extend(
        [
            "",
            "## Notes",
            "",
            "1. 64 KB RAM targets (C64, CP/M, X16, ZX81): core exceeds the 64 KB address space without bank switching or disk overlays.",
            "2. 24/32/64-bit integer targets (Agon, ARM64, RV32, Web): Pascal Integer maps to IR4(th)'s native :i cell (3, 4, or 8 bytes), which accounts for the core and more assertions checking SizeOf(Integer) = 2 or 16-bit overflow wraparound (plus ParamStr(0) = '' on POSIX ARM64).",
            "3. No host filesystem or CLI argument vector exposed for these targets/suites.",
            "4. Incomplete or mismatched suite assertion counts (including CP/M files 180/195 and timed-out ??? suites).",
            "",
            "## Reproducing",
            "",
            "```sh",
            "python3 pasta84/selftest.py                # run all available targets",
            "python3 pasta84/selftest.py -t x16gs       # run a single target",
            "python3 pasta84/selftest.py --update-docs  # refresh this page",
            "```",
            "",
            "## Individual Target Reports",
            "",
        ]
    )

    for r in ordered:
        lines.append(f"### {r['label']}")
        lines.append("")
        lines.append(f"Target flag: -t {r['target']} — {r['arch']}")
        lines.append("")
        lines.append("```text")
        lines.append(format_report_card(version, host_desc, r, use_color=False))
        fails = r.get("failures") or []
        if fails:
            lines.append("")
            lines.append("Failed assertions:")
            for fl in fails:
                lines.append(f"  {fl}")
        lines.append("```")
        lines.append("")

    if skipped:
        lines.append("### Skipped Targets")
        lines.append("")
        for t, reason in sorted(skipped, key=lambda x: TARGET_INFO[x[0]]["label"].lower()):
            info = TARGET_INFO[t]
            lines.append(f"- {info['label']} (-t {t}): {reason}")
        lines.append("")

    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print(f"Updated {os.path.relpath(out_path, root)}")


def main():
    parser = argparse.ArgumentParser(description="Run PASTA/80 test suites and print report card.")
    parser.add_argument(
        "-t",
        "--target",
        default="all",
        choices=["all"] + ALL_TARGETS,
        help="Target to test (default: all available targets)",
    )
    parser.add_argument(
        "--update-docs",
        action="store_true",
        help="Write docs/frontend/pasta80/test-results.md",
    )
    args = parser.parse_args()

    root = repo_root()
    os.makedirs(os.path.join(root, "build"), exist_ok=True)
    ir4c = os.path.join(root, "build", "ir4c")
    p80 = os.path.join(root, "pasta84", "pasta80")
    if not (os.path.isfile(ir4c) and os.access(ir4c, os.X_OK)):
        sys.stderr.write("error: build/ir4c not found (run `make` first)\n")
        return 1
    if not (os.path.isfile(p80) and os.access(p80, os.X_OK)):
        sys.stderr.write("error: pasta84/pasta80 not found (run `(cd pasta84 && fpc pasta80.pas)`)\n")
        return 1

    version = pasta_version(root)
    host_desc = f"{platform.system()} ({platform.machine()})"
    use_color = sys.stdout.isatty() or os.environ.get("FORCE_COLOR") == "1"

    targets = ALL_TARGETS if args.target == "all" else [args.target]
    results = []
    skipped = []

    for t in targets:
        avail, reason = target_available(root, t)
        if not avail:
            if args.target != "all":
                sys.stderr.write(f"error: target '{t}' unavailable: {reason}\n")
                return 1
            print(f"Skipping {TARGET_INFO[t]['label']} (-t {t}): {reason}\n")
            skipped.append((t, reason))
            continue
        res = run_target(root, t, realtime=args.update_docs)
        print_report_card(version, host_desc, res, use_color=use_color, show_time=args.update_docs)
        results.append(res)

    if len(results) > 1:
        print_summary_matrix(results, show_time=args.update_docs)

    if args.update_docs and results:
        write_docs_markdown(root, version, host_desc, results, skipped)

    if args.target != "all" and results and not results[0]["ok"]:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
