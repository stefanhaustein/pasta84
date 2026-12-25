#!/usr/bin/env python3
"""PASTA/80 cross-target test runner and report card generator."""

import argparse
import datetime
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time

# Keep expected assertion counts in sync with InitSuites in pasta84/selftest.pas
SUITES = [
    ("core", 1572),
    ("heap", 26),
    ("files", 194),
    ("more", 61),
    ("params", 6),
    ("sound", 4),
    ("overlays", 32),
]

PARAMS_ARGS = ("TIC", "TAC", "TOE")
AGON_DEBUG_BP = "0x000d5f"  # Agon MOS warm-boot / return-to-MOS address
EXPECTED_WIDTH_FAILS = {
    (t, s)
    for t in ("agon", "amiga", "arm64", "virt", "web")
    for s in ("core", "more", "params")
}
# (fast_timeout_s, realtime_timeout_s)
TIMEOUTS = {
    ("amiga", "core"): (60, 240),
    ("amiga", "heap"): (60, 240),
    ("amiga", "files"): (180, 600),
    ("amiga", "more"): (90, 300),
    ("amiga", "*"): (20, 90),
    ("x16gs", "*"): (60, 300),
    ("x16gs", "one"): (20, 90),
    ("x16", "*"): (10, 60),
    ("agon", "*"): (45, 120),
    ("c64", "files"): (60, 600),
    ("c64", "more"): (30, 300),
    ("c64", "*"): (15, 90),
    ("zx81", "more"): (20, 300),
    ("zx81", "heap"): (12, 180),
    ("zx81", "overlays"): (12, 180),
    ("zx81", "*"): (12, 90),
    ("cpm", "core"): (120, 600),
    ("cpm", "heap"): (60, 120),
    ("cpm", "*"): (30, 60),
}


def get_timeout(target, suite, realtime=False):
    pair = TIMEOUTS.get((target, suite)) or TIMEOUTS.get((target, "*"), (30, 60))
    return pair[1] if realtime else pair[0]

ALL_TARGETS = ["agon", "amiga", "arm64", "c64", "cpm", "virt", "web", "x16", "x16gs", "zx81"]

TARGET_INFO = {
    "agon": {
        "label": "Agon",
        "arch": "eZ80 ADL (24-bit int, 24-bit addr)",
        "suites": {"core", "heap", "files", "more", "params", "sound", "overlays"},
    },
    "amiga": {
        "label": "Amiga",
        "arch": "m68k HUNK (32-bit int, 32-bit addr)",
        "suites": {"core", "heap", "files", "more", "params", "overlays"},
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
        "arch": "Z80 (16-bit int, 16-bit addr, overlays)",
        "suites": {"core", "heap", "files", "more", "params", "sound", "overlays"},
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
    if target == "amiga":
        return (shutil.which("fs-uae") is not None), "fs-uae not found"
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
    shutil.copyfile(
        os.path.join(root, "pasta84", "tests", "report.inc"),
        os.path.join(workdir, "report.inc"),
    )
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
    return os.path.join(workdir, f"{suite}.i4g")


def run_with_timeout(cmd, timeout=45, **kwargs):
    try:
        return subprocess.run(cmd, timeout=timeout, capture_output=True, **kwargs)
    except subprocess.TimeoutExpired:
        return None


def build_suite(root, suite, workdir, target, out_path, extra=()):
    ir4 = compile_pas_to_ir4(root, suite, workdir)
    if not ir4:
        return None
    ir4c = os.path.join(root, "build", "ir4c")
    rtl = os.path.join(root, "pasta84", "rtl")
    cmd = [ir4c, "-I", rtl, "-t", target, *extra, "-o", out_path, ir4]
    res = subprocess.run(cmd, capture_output=True)
    return out_path if res.returncode == 0 else None


def x16_bas_lines(target, suite, uname):
    lines = []
    if suite == "params":
        msg = b"IR4A\x04\x00" + "".join(f"{a}\x00" for a in PARAMS_ARGS).encode("ascii")
        pokes = ",".join(str(b) for b in msg)
        lines.append("NEW")
        lines.append(f"10 FOR I=0 TO {len(msg) - 1}:READ B:POKE $0500+I,B:NEXT")
        lines.append(f"20 DATA {pokes}")
        lines.append("RUN")
    elif target == "x16gs":
        lines.append("POKE $0500,0")
    lines.append(f'PRINT"@@BEGIN_{uname}"')
    lines.append(f'LOAD"{uname}.PRG"')
    lines.append("RUN")
    lines.append(f'PRINT"@@END_{uname}"')
    return lines


def x16_cmd(emu, rom, target, workdir, bas_path, realtime):
    cmd = [emu]
    cmd += ["-gs", "-mhz", "12"] if target == "x16gs" else ["-mhz", "8"]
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
    return cmd


def parse_markers(raw, uname):
    m = re.search(rf"@@BEGIN_{uname}\n(.*?)@@END_{uname}", raw, flags=re.DOTALL)
    return parse_counts(m.group(1) if m else "")


def poll_until(proc, reader, sentinel_re, timeout, interval=0.1):
    t0 = time.monotonic()
    txt = ""
    while time.monotonic() - t0 < timeout:
        new_txt = reader()
        if new_txt is not None:
            txt = new_txt
            if re.search(sentinel_re, txt):
                break
        if proc.poll() is not None:
            break
        time.sleep(interval)
    if proc.poll() is None:
        proc.kill()
    proc.wait()
    return txt


def run_x16_one(emu, rom, target, suite, uname, workdir, timeout=20, realtime=False):
    bas_lines = x16_bas_lines(target, suite, uname) + ["POWEROFF"]
    bas_path = os.path.join(workdir, f"run_{suite}.bas")
    with open(bas_path, "w", encoding="ascii") as f:
        f.write("\n".join(bas_lines) + "\n")

    cmd = x16_cmd(emu, rom, target, workdir, bas_path, realtime)
    env = os.environ.copy()
    env["SDL_VIDEODRIVER"] = "dummy"
    proc = run_with_timeout(cmd, timeout=timeout, env=env)
    if proc is None:
        return None, None
    raw = proc.stdout.decode("latin1", errors="replace").replace("\r", "\n")
    return parse_markers(raw, uname)


def run_x16_family(root, target, suites_to_run, workdir, realtime=False):
    emu, rom = find_x16emu(root)
    results = {}

    compiled = []
    for suite in suites_to_run:
        prg = os.path.join(workdir, f"{suite}.prg")
        if not build_suite(root, suite, workdir, target, prg):
            results[suite] = (None, None)
            continue
        compiled.append((suite, suite.upper()))

    if not compiled:
        return results

    if target != "x16gs":
        tmo = get_timeout("x16", "*", realtime)
        for suite, uname in compiled:
            results[suite] = run_x16_one(
                emu, rom, target, suite, uname, workdir, timeout=tmo, realtime=realtime
            )
        return results

    bas_lines = []
    for suite, uname in compiled:
        bas_lines.extend(x16_bas_lines(target, suite, uname))
    bas_lines.append("POWEROFF")
    bas_path = os.path.join(workdir, "run_suites.bas")
    with open(bas_path, "w", encoding="ascii") as f:
        f.write("\n".join(bas_lines) + "\n")

    cmd = x16_cmd(emu, rom, target, workdir, bas_path, realtime)
    env = os.environ.copy()
    env["SDL_VIDEODRIVER"] = "dummy"
    proc = run_with_timeout(cmd, timeout=get_timeout("x16gs", "*", realtime), env=env)
    if proc is None:
        tmo = get_timeout("x16gs", "one", realtime)
        for suite, uname in compiled:
            results[suite] = run_x16_one(
                emu, rom, target, suite, uname, workdir, timeout=tmo, realtime=realtime
            )
        return results
    raw = proc.stdout.decode("latin1", errors="replace").replace("\r", "\n")

    for suite, uname in compiled:
        results[suite] = parse_markers(raw, uname)
    return results


def run_agon(root, suites_to_run, workdir, realtime=False):
    emu = find_agon_emu()
    emu_dir = os.path.dirname(emu)
    emu_bin = "./" + os.path.basename(emu)
    ir4c = os.path.join(root, "build", "ir4c")
    sd_dir = os.path.join(workdir, "sdcard")
    os.makedirs(sd_dir, exist_ok=True)
    results = {}

    vdu_ir4 = os.path.join(workdir, "vdu2.ir4")
    vdu_bin = os.path.join(sd_dir, "vdu2.bin")
    with open(vdu_ir4, "w", encoding="ascii") as f:
        f.write('require "stdio.ir4"\nfn main ( ) 2 emit end\n')
    subprocess.run([ir4c, "-t", "agon", "-o", vdu_bin, vdu_ir4], capture_output=True)

    for suite in suites_to_run:
        bin_path = os.path.join(sd_dir, f"{suite}.bin")
        if not build_suite(root, suite, workdir, "agon", bin_path):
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
            AGON_DEBUG_BP,
        ]
        run_with_timeout(
            agon_cmd,
            timeout=get_timeout("agon", suite, realtime),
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
    home_tmp = os.path.join(workdir, "vice_home")
    fs_dir = os.path.join(workdir, "fs8")
    os.makedirs(home_tmp, exist_ok=True)
    os.makedirs(fs_dir, exist_ok=True)
    results = {}

    for suite in suites_to_run:
        prg = os.path.join(workdir, f"{suite}.prg")
        if not build_suite(root, suite, workdir, "c64", prg):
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

        def read_c64_log():
            if not os.path.exists(mon_log):
                return None
            with open(mon_log, "r", encoding="latin1", errors="replace") as lf:
                return decode_c64_monlog(lf.read())

        txt = poll_until(
            proc,
            read_c64_log,
            r"Failed assertions:\s*\d+\n\*{10,}",
            get_timeout("c64", suite, realtime),
            interval=0.1,
        )
        results[suite] = parse_counts(txt)
    return results


def run_zx81(root, suites_to_run, workdir, realtime=False):
    emu = find_zesarux()
    results = {}

    for suite in suites_to_run:
        p_path = os.path.join(workdir, f"{suite}.p")
        if not build_suite(root, suite, workdir, "zx81", p_path):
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

        def read_zx81_out():
            chunk = proc.stdout.read(4096)
            if not chunk:
                return None
            buf.extend(chunk)
            return buf.decode("latin1", "replace").replace("\r", "\n")

        txt = poll_until(
            proc,
            read_zx81_out,
            r"FAILED ASSERTIONS:\s*\d+\n\*{10,}",
            get_timeout("zx81", suite, realtime),
            interval=0.05,
        )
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


def _host_cmd_cpm(root, suite, out_com):
    cmd = ["tnylpo", os.path.basename(out_com)]
    if suite == "params":
        cmd.extend(PARAMS_ARGS)
    return cmd


def _host_cmd_virt(root, suite, out_elf):
    return [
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
    ]


def _host_cmd_web(root, suite, out_bin):
    js = find_js_runner()
    vm_js = os.path.join(root, "tools", "web", "ir4vm.js")
    if os.path.basename(js[0]) == "jsc":
        return js + [vm_js, "--", out_bin]
    return js + [vm_js, out_bin]


HOST_TARGETS = {
    "arm64": ("_arm64", "macos" if sys.platform == "darwin" else "linux", (), lambda _r, _s, out: [out]),
    "cpm": (".com", "cpm-ovl", (), _host_cmd_cpm),
    "virt": (".elf", "virt", (), _host_cmd_virt),
    "web": ("_web.bin", "bc32", ("--platform", "web"), _host_cmd_web),
}


def run_single_host_suite(root, target, suite, workdir):
    spec = HOST_TARGETS.get(target)
    if not spec:
        return None, None
    ext, ir4_target, ir4_flags, cmd_fn = spec
    out_path = os.path.join(workdir, f"{suite}{ext}")
    if target == "arm64":
        if not build_suite(root, suite, workdir, ir4_target, out_path, ir4_flags):
            return None, None
        cmd = [out_path] + (list(PARAMS_ARGS) if suite == "params" else [])
        res = run_with_timeout(cmd, timeout=30, cwd=workdir)
        if res is None:
            return None, None
        return parse_counts(res.stdout.decode("latin1", errors="replace"))

    if not build_suite(root, suite, workdir, ir4_target, out_path, ir4_flags):
        return None, None
    cmd = cmd_fn(root, suite, out_path)
    res = run_with_timeout(cmd, timeout=get_timeout(target, suite, True), cwd=workdir)
    if res is None:
        return None, None
    return parse_counts(res.stdout.decode("latin1", errors="replace"))


def run_amiga(root, suites_to_run, workdir, realtime=False):
    fsuae_bin = shutil.which("fs-uae")
    if not fsuae_bin:
        return {s: (None, None) for s in suites_to_run}
    sys.path.insert(0, os.path.join(root, "tools", "m68k"))
    from run_amiga import run_fsuae

    results = {}
    for suite in suites_to_run:
        hd_dir = os.path.join(workdir, f"amiga_hd_{suite}")
        c_dir = os.path.join(hd_dir, "C")
        s_dir = os.path.join(hd_dir, "S")
        os.makedirs(c_dir, exist_ok=True)
        os.makedirs(s_dir, exist_ok=True)

        out_bin = os.path.join(c_dir, suite)
        if not build_suite(root, suite, workdir, "amiga", out_bin, ()):
            results[suite] = (None, None)
            continue

        cmd = f"C:{suite}"
        if suite == "params":
            cmd += " " + " ".join(PARAMS_ARGS)
        cmd += f" <NIL: >DH0:{suite}.out"
        lines = ["FailAt 1000000", cmd, 'Echo "done" >DH0:done.txt']
        with open(os.path.join(s_dir, "Startup-Sequence"), "w", encoding="ascii") as f:
            f.write("\n".join(lines) + "\n")

        timeout_s = float(get_timeout("amiga", suite, realtime))
        run_fsuae(fsuae_bin, hd_dir, timeout_s)

        out_p = os.path.join(hd_dir, f"{suite}.out")
        if os.path.isfile(out_p):
            text = open(out_p, encoding="latin1", errors="replace").read()
            results[suite] = parse_counts(text)
        else:
            results[suite] = (None, None)
    return results


TARGET_RUNNERS = {
    "amiga": run_amiga,
    "x16gs": lambda root, s, w, rt: run_x16_family(root, "x16gs", s, w, realtime=rt),
    "x16": lambda root, s, w, rt: run_x16_family(root, "x16", s, w, realtime=rt),
    "agon": run_agon,
    "c64": run_c64,
    "zx81": run_zx81,
}


def run_target(root, target, realtime=False, only_suites=None):
    info = TARGET_INFO[target]
    supported = info["suites"]
    selected = [s for s, _ in SUITES if only_suites is None or s in only_suites]
    suites_list = [s for s in selected if s in supported]
    t0 = time.monotonic()
    with tempfile.TemporaryDirectory(prefix=f"pasta84_{target}_", dir=os.path.join(root, "build")) as workdir:
        runner = TARGET_RUNNERS.get(target)
        if runner:
            raw_res = runner(root, suites_list, workdir, realtime)
        else:
            raw_res = {s: run_single_host_suite(root, target, s, workdir) for s in suites_list}
    elapsed = time.monotonic() - t0

    suite_rows = {}
    all_failures = []
    pass_total = 0
    fail_total = 0
    expected_total = 0
    missing_any = False

    for s, exp in SUITES:
        if only_suites is not None and s not in only_suites:
            continue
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


def format_report_card(version, host_desc, res, use_color=False, show_time=True, verbose=False):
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
        if s not in res["rows"]:
            continue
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
    if verbose and res.get("failures"):
        out.append("")
        out.append("Failed assertions:")
        for fl in res["failures"]:
            out.append(f"  {fl}")
    return "\n".join(out)


def print_report_card(version, host_desc, res, use_color=True, show_time=True, verbose=False):
    print(format_report_card(version, host_desc, res, use_color=use_color, show_time=show_time, verbose=verbose))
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
    if f > 0 and (target, suite) in EXPECTED_WIDTH_FAILS:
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
            if f > 0 and (r["target"], s) not in EXPECTED_WIDTH_FAILS:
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

    today = datetime.date.today().isoformat()
    lines = [
        "# PASTA/80 Cross-Target Test Results",
        "",
        f"Automated results from running the PASTA/80 v{version} test suites across IR4(th) targets with pasta84/selftest.py.",
        "",
        f"Date: {today}",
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
            "1. 64 KB RAM targets (C64, X16, ZX81): core exceeds the 64 KB address space without bank switching or disk overlays (CP/M uses `-t cpm-ovl`).",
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

    if os.path.exists(out_path):
        prev_date = None
        with open(out_path, "r", encoding="utf-8", errors="replace") as f:
            for _ in range(12):
                ln = f.readline()
                if not ln:
                    break
                m = re.match(r"^Date:\s*(\d{4}-\d{2}-\d{2})\s*$", ln.strip())
                if m:
                    prev_date = m.group(1)
                    break
        if prev_date is None:
            prev_date = datetime.date.fromtimestamp(os.path.getmtime(out_path)).isoformat()
        if prev_date != today:
            prev_path = os.path.join(os.path.dirname(out_path), "test-results-prev.md")
            os.replace(out_path, prev_path)
            print(f"Saved previous results to {os.path.relpath(prev_path, root)}")

    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print(f"Updated {os.path.relpath(out_path, root)}")


def run_ide_seam_test(root):
    with tempfile.TemporaryDirectory(prefix="pasta84_ide_seam_", dir=os.path.join(root, "build")) as workdir:
        ir4 = compile_pas_to_ir4(root, "ide_seam", workdir)
        if not ir4:
            sys.stderr.write("error: failed to compile pasta84/tests/ide_seam.pas\n")
            return False
        ir4c = os.path.join(root, "build", "ir4c")
        rtl = os.path.join(root, "pasta84", "rtl")
        out_bin = os.path.join(workdir, "ide_seam_arm64")
        host_t = "macos" if sys.platform == "darwin" else "linux"
        res = run_with_timeout([ir4c, "-I", rtl, "-t", host_t, "-o", out_bin, ir4], timeout=30, cwd=workdir)
        if res is None or res.returncode != 0:
            sys.stderr.write("error: ide_seam compilation failed\n")
            return False
        res = run_with_timeout([out_bin], timeout=30, cwd=workdir)
        if res is None or res.returncode != 0:
            sys.stderr.write("error: ide_seam test execution failed\n")
            return False
        p, f, _ = parse_counts(res.stdout.decode("latin1", errors="replace"))
        if p is None or f is None or f != 0:
            sys.stderr.write(f"error: ide_seam test failed (passed={p}, failed={f})\n")
            return False
        print(f"IDE seam test: {p} passed, {f} failed\n")
        return True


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
        "-s",
        "--suite",
        action="append",
        help="Suite(s) to run (comma-separated or repeatable: " + ", ".join(s for s, _ in SUITES) + ")",
    )
    parser.add_argument(
        "-v",
        "--verbose",
        action="store_true",
        help="Print failed assertion locations under each target report",
    )
    parser.add_argument(
        "--realtime",
        action="store_true",
        help="Disable emulator warp/turbo and print timings (implied by --update-docs)",
    )
    parser.add_argument(
        "--update-docs",
        action="store_true",
        help="Write docs/frontend/pasta80/test-results.md",
    )
    args = parser.parse_args()
    only_suites = None
    if args.suite:
        valid = {s for s, _ in SUITES}
        only_suites = set()
        for item in args.suite:
            for s in item.split(","):
                s = s.strip()
                if not s:
                    continue
                if s not in valid:
                    parser.error(f"unknown suite '{s}' (choose from {', '.join(n for n, _ in SUITES)})")
                only_suites.add(s)
        if args.update_docs:
            parser.error("--update-docs cannot be combined with --suite")
    realtime = args.realtime or args.update_docs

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
        res = run_target(root, t, realtime=realtime, only_suites=only_suites)
        print_report_card(version, host_desc, res, use_color=use_color, show_time=realtime, verbose=args.verbose)
        results.append(res)

    if len(results) > 1 and only_suites is None:
        print_summary_matrix(results, show_time=realtime)

    if args.update_docs and results:
        write_docs_markdown(root, version, host_desc, results, skipped)

    if only_suites is None and args.target in ("all", "arm64") and target_available(root, "arm64")[0]:
        if not run_ide_seam_test(root):
            return 1

    if args.target != "all" and results and not results[0]["ok"]:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
