#!/usr/bin/env python3
"""PASTA/80 cross-target test runner and report card generator."""

import argparse
import datetime
import os
import platform
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time

# Keep expected assertion counts in sync with InitSuites in pasta84/selftest.pas
SUITES = [
    ("ops", 432),
    ("types", 621),
    ("ctrl", 369),
    ("text", 223),
    ("heap", 26),
    ("files", 194),
    ("params", 6),
    ("sound", 4),
    ("overlays", 32),
]

PARAMS_ARGS = ("TIC", "TAC", "TOE")
AGON_DEBUG_BP = "0x000d5f"  # Agon MOS warm-boot / return-to-MOS address
EXPECTED_WIDTH_FAILS = set()
# (fast_timeout_s, realtime_timeout_s)
TIMEOUTS = {
    ("amiga", "ops"): (60, 240),
    ("amiga", "types"): (60, 240),
    ("amiga", "ctrl"): (90, 300),
    ("amiga", "text"): (60, 240),
    ("amiga", "heap"): (60, 240),
    ("amiga", "files"): (180, 600),
    ("amiga", "*"): (20, 90),
    ("atari", "ops"): (60, 240),
    ("atari", "types"): (60, 240),
    ("atari", "ctrl"): (60, 240),
    ("atari", "text"): (60, 240),
    ("atari", "files"): (60, 180),
    ("atari", "*"): (20, 90),
    ("x16gs", "*"): (30, 120),
    ("x16", "ops"): (60, 180),
    ("x16", "types"): (60, 180),
    ("x16", "ctrl"): (60, 180),
    ("x16", "text"): (60, 180),
    ("x16", "files"): (60, 180),
    ("x16", "*"): (15, 60),
    ("agon", "*"): (45, 120),
    ("c64", "ops"): (60, 300),
    ("c64", "types"): (60, 300),
    ("c64", "ctrl"): (90, 480),
    ("c64", "text"): (60, 300),
    ("c64", "files"): (60, 600),
    ("c64", "*"): (15, 90),
    ("spectrum", "ops"): (60, 300),
    ("spectrum", "types"): (60, 300),
    ("spectrum", "ctrl"): (90, 360),
    ("spectrum", "text"): (60, 300),
    ("spectrum", "*"): (30, 120),
    ("zxnext", "ops"): (60, 180),
    ("zxnext", "types"): (60, 180),
    ("zxnext", "ctrl"): (60, 180),
    ("zxnext", "text"): (60, 180),
    ("zxnext", "*"): (30, 90),
    ("zxnext_24", "ops"): (60, 180),
    ("zxnext_24", "types"): (60, 180),
    ("zxnext_24", "ctrl"): (60, 180),
    ("zxnext_24", "text"): (60, 180),
    ("zxnext_24", "*"): (30, 90),
    ("cpm", "ops"): (60, 180),
    ("cpm", "types"): (60, 180),
    ("cpm", "ctrl"): (90, 300),
    ("cpm", "text"): (60, 180),
    ("cpm", "heap"): (60, 120),
    ("cpm", "*"): (30, 60),
    ("msx2", "ops"): (60, 300),
    ("msx2", "types"): (60, 300),
    ("msx2", "ctrl"): (90, 360),
    ("msx2", "text"): (60, 300),
    ("msx2", "files"): (60, 480),
    ("msx2", "*"): (30, 120),
    ("msx2_24", "ops"): (60, 300),
    ("msx2_24", "types"): (60, 300),
    ("msx2_24", "ctrl"): (90, 360),
    ("msx2_24", "text"): (60, 300),
    ("msx2_24", "files"): (60, 480),
    ("msx2_24", "*"): (30, 120),
}


def get_timeout(target, suite, realtime=False):
    pair = TIMEOUTS.get((target, suite)) or TIMEOUTS.get((target, "*"), (30, 60))
    return pair[1] if realtime else pair[0]

ALL_TARGETS = [
    "agon", "amiga", "arm64", "atari", "c64", "cpm",
    "msx2", "msx2_24", "spectrum", "virt", "web", "x16", "x16gs", "zxnext", "zxnext_24",
]

TARGET_INFO = {
    "agon": {
        "label": "Agon",
        "arch": "eZ80 ADL (24-bit int, 24-bit addr)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
    },
    "amiga": {
        "label": "Amiga",
        "arch": "m68k HUNK (32-bit int, 32-bit addr)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
    },
    "arm64": {
        "label": "ARM64",
        "arch": "AArch64 JIT (64-bit int, 64-bit addr)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
    },
    "atari": {
        "label": "Atari",
        "arch": "m68k TOS (32-bit int, 32-bit addr, TT030)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
    },
    "c64": {
        "label": "C64",
        "arch": "6502 (16-bit int, 16-bit addr)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "sound", "overlays"},
    },
    "cpm": {
        "label": "CP/M",
        "arch": "Z80 (16-bit int, 16-bit addr, overlays)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
    },
    "msx2": {
        "label": "MSX2",
        "arch": "Z80 (16-bit int, 16-bit addr, banked MSX-DOS 2 .com)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
    },
    "msx2_24": {
        "label": "MSX2-24",
        "arch": "Z80 (16-bit int, 24-bit addr, MSX-DOS 2 .com)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
    },
    "spectrum": {
        "label": "ZX Spectrum",
        "short": "ZX Spec.",
        "arch": "Z80 (16-bit int, 16-bit addr, 48 KB RAM)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "sound", "overlays"},
    },
    "virt": {
        "label": "RV32",
        "arch": "QEMU RISC-V virt (32-bit int, 32-bit addr)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "sound", "overlays"},
    },
    "web": {
        "label": "Web",
        "arch": "Bytecode VM bc32 (32-bit int, 32-bit addr)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "sound", "overlays"},
    },
    "x16": {
        "label": "X16",
        "arch": "65C02 (16-bit int, 16-bit addr, High RAM banked .prg)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
    },
    "x16gs": {
        "label": "X16GS",
        "arch": "W65C816 (16-bit int, 24-bit addr)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
    },
    "zxnext": {
        "label": "ZX Next",
        "arch": "Z80N (16-bit int, 16-bit addr, banked .nex)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
    },
    "zxnext_24": {
        "label": "ZXNext24",
        "arch": "Z80N (16-bit int, 24-bit addr, banked .nex)",
        "suites": {"ops", "types", "ctrl", "text", "heap", "files", "params", "sound", "overlays"},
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


def _emu_mod():
    tools_dir = os.path.join(repo_root(), "tools")
    if tools_dir not in sys.path:
        sys.path.insert(0, tools_dir)
    import emulators
    return emulators


def find_js_runner():
    return _emu_mod().find_js_runner()


def find_x16emu(root):
    emu, rom, _ = _emu_mod().find_x16emu(root)
    return (emu, rom) if (emu and rom) else (None, None)


def find_agon_emu():
    emu, _, _ = _emu_mod().find_agon_emu()
    return emu


def find_zesarux():
    emu, _ = _emu_mod().find_zesarux(repo_root())
    return emu


def find_openmsx():
    return _emu_mod().find_openmsx()


def find_msxdos2():
    return _emu_mod().find_msxdos2(False)


def find_tool(env_var, name):
    return _emu_mod().find_tool(env_var, name)


def target_available(root, target):
    if target == "arm64":
        return platform.machine().lower() in ("arm64", "aarch64"), "non-arm64 host"
    if target == "c64":
        return (find_tool("X64SC", "x64sc") is not None), "x64sc not found"
    if target in ("x16gs", "x16"):
        emu, rom, has_gs = _emu_mod().find_x16emu(root)
        if not emu or not rom:
            return False, "x16emu or rom.bin not found"
        if target == "x16gs" and not has_gs:
            return False, f"NO -gs ({emu} lacks W65C816 -gs support)"
        return True, ""
    if target == "agon":
        emu = find_agon_emu()
        return (emu is not None), "fab-agon-emulator not found"
    if target == "amiga":
        return (find_tool("FS_UAE", "fs-uae") is not None), "fs-uae not found"
    if target == "atari":
        return (find_tool("HATARI", "hatari") is not None), "hatari not found"
    if target == "cpm":
        return (find_tool("TNYLPO", "tnylpo") is not None), "tnylpo not found"
    if target in ("msx2", "msx2_24"):
        if find_openmsx() is None:
            return False, "openmsx not found"
        if find_msxdos2() is None:
            return False, "MSX-DOS 2 files (MSXDOS2.SYS, COMMAND2.COM) not found"
        return True, ""
    if target == "virt":
        return (find_tool("QEMU_RV32", "qemu-system-riscv32") is not None), "qemu-system-riscv32 not found"
    if target == "web":
        return (find_js_runner() is not None), "node / jsc not found"
    if target in ("spectrum", "zxnext", "zxnext_24"):
        emu, is_patched = _emu_mod().find_zesarux(repo_root())
        if not emu:
            return False, "zesarux not found"
        if target in ("zxnext", "zxnext_24") and not is_patched:
            return False, f"UNPATCHED ({emu} lacks NextREG $B0/$B1 & ESXDOS patches)"
        return True, ""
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
    if suite == "ctrl":
        shutil.copyfile(
            os.path.join(root, "pasta84", "tests", "more.inc"),
            os.path.join(workdir, "more.inc"),
        )
    env = os.environ.copy()
    env["HOME"] = workdir
    res = subprocess.run([p80, f"{suite}.pas"], cwd=workdir, env=env, capture_output=True)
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


def x16_bas_lines(suite, uname):
    lines = []
    if suite == "params":
        msg = b"IR4A\x04\x00" + "".join(f"{a}\x00" for a in PARAMS_ARGS).encode("ascii")
        pokes = ",".join(str(b) for b in msg)
        lines.append("NEW")
        lines.append(f"10 FOR I=0 TO {len(msg) - 1}:READ B:POKE $0500+I,B:NEXT")
        lines.append(f"20 DATA {pokes}")
        lines.append("RUN")
    else:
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


def with_elapsed(parsed, elapsed):
    p, f, fails = parsed
    return (p, f, fails, elapsed)


def run_x16_one(emu, rom, target, suite, uname, workdir, timeout=20, realtime=False):
    bas_lines = x16_bas_lines(suite, uname) + ["POWEROFF"]
    bas_path = os.path.join(workdir, f"run_{suite}.bas")
    with open(bas_path, "w", encoding="ascii") as f:
        f.write("\n".join(bas_lines) + "\n")

    cmd = x16_cmd(emu, rom, target, workdir, bas_path, realtime)
    env = os.environ.copy()
    env["SDL_VIDEODRIVER"] = "dummy"
    t0 = time.monotonic()
    proc = run_with_timeout(cmd, timeout=timeout, env=env)
    dt = time.monotonic() - t0
    if proc is None:
        return None, None, [], dt
    raw = proc.stdout.decode("latin1", errors="replace").replace("\r", "\n")
    return with_elapsed(parse_markers(raw, uname), dt)


def run_x16_family(root, target, suites_to_run, workdir, realtime=False):
    emu, rom = find_x16emu(root)
    results = {}

    for suite in suites_to_run:
        prg = os.path.join(workdir, f"{suite}.prg")
        if not build_suite(root, suite, workdir, target, prg):
            results[suite] = (None, None, [], 0.0)
            continue
        tmo = get_timeout(target, suite, realtime)
        results[suite] = run_x16_one(
            emu, rom, target, suite, suite.upper(), workdir, timeout=tmo, realtime=realtime
        )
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
            results[suite] = (None, None, [], 0.0)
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
        t0 = time.monotonic()
        run_with_timeout(
            agon_cmd,
            timeout=get_timeout("agon", suite, realtime),
            cwd=emu_dir,
            env=env,
            input=b"continue\nexit\n",
        )
        dt = time.monotonic() - t0
        txt = ""
        if os.path.isfile(log_path):
            with open(log_path, "rb") as lf:
                txt = lf.read().decode("latin1", errors="replace")
        results[suite] = with_elapsed(parse_counts(txt), dt)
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
    x64sc_bin = find_tool("X64SC", "x64sc")
    if not x64sc_bin:
        return {s: (None, None, [], 0.0) for s in suites_to_run}
    home_tmp = os.path.join(workdir, "vice_home")
    fs_dir = os.path.join(workdir, "fs8")
    os.makedirs(home_tmp, exist_ok=True)
    os.makedirs(fs_dir, exist_ok=True)
    results = {}

    for suite in suites_to_run:
        prg = os.path.join(workdir, f"{suite}.prg")
        extra = ("--compact",) if suite in ("ops", "ctrl", "text") else ()
        if not build_suite(root, suite, workdir, "c64", prg, extra=extra):
            results[suite] = (None, None, [], 0.0)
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
            x64sc_bin,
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
        t0 = time.monotonic()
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
        dt = time.monotonic() - t0
        results[suite] = with_elapsed(parse_counts(txt), dt)
    return results


def _host_cmd_cpm(root, suite, out_com):
    cmd = [find_tool("TNYLPO", "tnylpo") or "tnylpo", os.path.basename(out_com)]
    if suite == "params":
        cmd.extend(PARAMS_ARGS)
    return cmd


def _host_cmd_virt(root, suite, out_elf):
    return [
        find_tool("QEMU_RV32", "qemu-system-riscv32") or "qemu-system-riscv32",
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
        return None, None, [], 0.0
    ext, ir4_target, ir4_flags, cmd_fn = spec
    out_path = os.path.join(workdir, f"{suite}{ext}")
    if not build_suite(root, suite, workdir, ir4_target, out_path, ir4_flags):
        return None, None, [], 0.0
    if target == "arm64":
        cmd = [out_path] + (list(PARAMS_ARGS) if suite == "params" else [])
        timeout = 30
    else:
        cmd = cmd_fn(root, suite, out_path)
        timeout = get_timeout(target, suite, True)
    t0 = time.monotonic()
    res = run_with_timeout(cmd, timeout=timeout, cwd=workdir)
    dt = time.monotonic() - t0
    if res is None:
        return None, None, [], dt
    return with_elapsed(parse_counts(res.stdout.decode("latin1", errors="replace")), dt)


def run_amiga(root, suites_to_run, workdir, realtime=False):
    fsuae_bin = find_tool("FS_UAE", "fs-uae")
    if not fsuae_bin:
        return {s: (None, None, [], 0.0) for s in suites_to_run}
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
            results[suite] = (None, None, [], 0.0)
            continue

        cmd = f"C:{suite}"
        if suite == "params":
            cmd += " " + " ".join(PARAMS_ARGS)
        cmd += f" <NIL: >DH0:{suite}.out"
        lines = ["FailAt 1000000", cmd, 'Echo "done" >DH0:done.txt']
        with open(os.path.join(s_dir, "Startup-Sequence"), "w", encoding="ascii") as f:
            f.write("\n".join(lines) + "\n")

        timeout_s = float(get_timeout("amiga", suite, realtime))
        t0 = time.monotonic()
        run_fsuae(fsuae_bin, hd_dir, timeout_s, realtime=realtime)
        dt = time.monotonic() - t0

        out_p = os.path.join(hd_dir, f"{suite}.out")
        if os.path.isfile(out_p):
            text = open(out_p, encoding="latin1", errors="replace").read()
            results[suite] = with_elapsed(parse_counts(text), dt)
        else:
            results[suite] = (None, None, [], dt)
    return results


def _alloc_free_port():
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.bind(("127.0.0.1", 0))
    port = s.getsockname()[1]
    s.close()
    return port


def _zrcp_cmd(sock, command):
    if command:
        sock.sendall((command + "\n").encode("ascii"))
    buf = bytearray()
    while True:
        chunk = sock.recv(4096)
        if not chunk:
            break
        buf.extend(chunk)
        if buf.endswith(b"command> "):
            break
    out = buf.decode("latin1", errors="replace")
    return out[:-9] if out.endswith("command> ") else out


def zesarux_poll_zrcp(cmd, read_screen, sentinel_re, timeout, init_fn=None):
    port = _alloc_free_port()
    full_cmd = cmd + ["--enable-remoteprotocol", "--remoteprotocol-port", str(port)]
    proc = subprocess.Popen(
        full_cmd,
        cwd=os.path.dirname(os.path.abspath(cmd[0])),
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    sock = None
    seen_lines = []
    seen_set = set()
    last_screen = ""
    try:
        t0 = time.monotonic()
        while time.monotonic() - t0 < min(8.0, timeout):
            if proc.poll() is not None:
                return ""
            try:
                sock = socket.create_connection(("127.0.0.1", port), timeout=1.0)
                break
            except OSError:
                time.sleep(0.05)
        if sock is None:
            return ""
        sock.settimeout(2.0)
        _zrcp_cmd(sock, "")
        state = init_fn(sock) if init_fn else None
        while time.monotonic() - t0 < timeout:
            if proc.poll() is not None:
                break
            try:
                scr = read_screen(sock, state)
            except (OSError, ValueError):
                break
            if scr:
                last_screen = scr
                raw_lines = scr.splitlines()
                for idx, ln in enumerate(raw_lines):
                    s = ln.strip()
                    if s.startswith("---") and s not in seen_set:
                        seen_set.add(s)
                        seen_lines.append(s)
                    elif "Assertion failed" in s:
                        j = idx + 1
                        while j < len(raw_lines) and not re.search(r"line\s+\d+", s) and j <= idx + 4:
                            nxt = raw_lines[j].strip()
                            if not nxt:
                                break
                            s += nxt
                            j += 1
                        if s not in seen_set:
                            seen_set.add(s)
                            seen_lines.append(s)
                if re.search(sentinel_re, scr):
                    break
            time.sleep(0.03)
    finally:
        if sock is not None:
            try:
                sock.close()
            except OSError:
                pass
        if proc.poll() is None:
            proc.kill()
        proc.wait()
    if seen_lines:
        return "\n".join(seen_lines) + "\n" + last_screen
    return last_screen


def run_spectrum(root, suites_to_run, workdir, realtime=False):
    emu = find_zesarux()
    results = {}

    def load_font(sock):
        hex_font = _zrcp_cmd(sock, "read-memory 15616 768").strip()
        raw = bytes.fromhex(hex_font)
        glyphs = {}
        for i in range(96):
            g = raw[i * 8 : (i + 1) * 8]
            ch = chr(32 + i)
            glyphs[g] = ch
            glyphs[bytes(b ^ 0xFF for b in g)] = ch
        return glyphs

    def read_spec_screen(sock, glyphs):
        hex_scr = _zrcp_cmd(sock, "read-memory 16384 6144").strip()
        if len(hex_scr) < 12288:
            return ""
        scr = bytes.fromhex(hex_scr[:12288])
        lines = []
        for row in range(24):
            y0 = row * 8
            row_chars = []
            for col in range(32):
                g = bytes(
                    scr[
                        (((y0 + dy) & 0xC0) << 5)
                        | (((y0 + dy) & 7) << 8)
                        | (((y0 + dy) & 0x38) << 2)
                        | col
                    ]
                    for dy in range(8)
                )
                row_chars.append(glyphs.get(g, " "))
            lines.append("".join(row_chars).rstrip())
        return "\n".join(lines)

    for suite in suites_to_run:
        tap_path = os.path.abspath(os.path.join(workdir, f"{suite}.tap"))
        if not build_suite(root, suite, workdir, "spectrum", tap_path):
            results[suite] = (None, None, [], 0.0)
            continue
        cmd = [
            emu,
            "--noconfigfile",
            "--nosplash",
            "--nowelcomemessage",
            "--machine",
            "48k",
            "--vo",
            "null",
            "--ao",
            "null",
            "--quickexit",
        ]
        if not realtime:
            cmd.extend(["--emulatorspeed", "1000"])
        cmd.append(tap_path)
        t0 = time.monotonic()
        txt = zesarux_poll_zrcp(
            cmd,
            read_spec_screen,
            r"Failed assertions:\s*\d+\n\*{10,}",
            get_timeout("spectrum", suite, realtime),
            init_fn=load_font,
        )
        dt = time.monotonic() - t0
        results[suite] = with_elapsed(parse_counts(txt), dt)
    return results


def run_zxnext(root, suites_to_run, workdir, realtime=False, target="zxnext"):
    emu = find_zesarux()
    results = {}

    def read_next_tilemap(sock, _state):
        hex_tm = _zrcp_cmd(sock, "read-memory 16384 5120").strip()
        if len(hex_tm) < 10240:
            return ""
        raw = bytes.fromhex(hex_tm[:10240])
        lines = []
        for row in range(32):
            base = row * 160
            row_chars = [
                chr(raw[base + col * 2]) if 32 <= raw[base + col * 2] <= 126 else " "
                for col in range(80)
            ]
            lines.append("".join(row_chars).rstrip())
        return "\n".join(lines)

    for suite in suites_to_run:
        run_dir = os.path.abspath(os.path.join(workdir, f"{target}_{suite}"))
        os.makedirs(run_dir, exist_ok=True)
        nex_path = os.path.join(run_dir, f"{suite}.nex")
        if not build_suite(root, suite, workdir, target, nex_path):
            results[suite] = (None, None, [], 0.0)
            continue
        if suite == "params":
            raw = bytearray(open(nex_path, "rb").read())
            mb = (512 + 0x2000 + (0x7E1A - 0x6000)) if target == "zxnext_24" else (512 + (0x5E1A - 0x4000))
            payload = bytearray(b"IR4A\x04\x00") + "".join(
                f"{a}\x00" for a in PARAMS_ARGS
            ).encode("ascii")
            if mb + 230 <= len(raw):
                raw[mb : mb + 230] = payload.ljust(230, b"\x00")
                with open(nex_path, "wb") as nf:
                    nf.write(raw)
        cmd = [
            emu,
            "--noconfigfile",
            "--nosplash",
            "--nowelcomemessage",
            "--machine",
            "tbblue",
            "--allowturbotbbluerom",
            "--tbblue-autoconfigure-sd-already-asked",
            "--enable-divmmc-paging",
            "--enable-esxdos-handler",
            "--nex-no-automount-esxdos",
            "--esxdos-root-dir",
            run_dir,
            "--vo",
            "null",
            "--ao",
            "null",
            "--quickexit",
        ]
        if not realtime:
            cmd.extend(["--emulatorspeed", "1000"])
        cmd.extend(["--snap", nex_path])
        t0 = time.monotonic()
        txt = zesarux_poll_zrcp(
            cmd,
            read_next_tilemap,
            r"Failed assertions:\s*\d+\n\*{10,}",
            get_timeout(target, suite, realtime),
        )
        dt = time.monotonic() - t0
        results[suite] = with_elapsed(parse_counts(txt), dt)
    return results


def run_atari(root, suites_to_run, workdir, realtime=False):
    hatari_bin = find_tool("HATARI", "hatari")
    if not hatari_bin:
        return {s: (None, None, [], 0.0) for s in suites_to_run}
    ir4c = os.path.join(root, "build", "ir4c")
    results = {}

    for suite in suites_to_run:
        hd_dir = os.path.abspath(os.path.join(workdir, f"atari_hd_{suite}"))
        os.makedirs(hd_dir, exist_ok=True)
        tos_name = f"{suite.upper()}.TOS"
        out_tos = os.path.join(hd_dir, tos_name)
        if not build_suite(root, suite, workdir, "atari", out_tos):
            results[suite] = (None, None, [], 0.0)
            continue

        auto_prog = f"C:\\{tos_name}"
        if suite == "params":
            launch_ir4 = os.path.join(workdir, "run_atari_params.ir4")
            launch_tos = os.path.join(hd_dir, "RUNPARM.TOS")
            args_str = " ".join(PARAMS_ARGS)
            with open(launch_ir4, "w", encoding="ascii") as lf:
                lf.write(
                    'require "atari/sysexec.ir4"\n'
                    f'data p_prog "C:\\\\{tos_name}"\nend\n'
                    f'data p_args "{args_str}"\nend\n'
                    f"fn main ( -> :i ) p_prog {len(auto_prog)} p_args {len(args_str)} sysexec end\n"
                )
            res = subprocess.run([ir4c, "-t", "atari", "-o", launch_tos, launch_ir4], capture_output=True)
            if res.returncode != 0:
                results[suite] = (None, None, [], 0.0)
                continue
            auto_prog = "C:\\RUNPARM.TOS"

        cmd = [
            hatari_bin,
            "--machine",
            "tt",
            "--memsize",
            "10",
            "--tos-res",
            "ttmed",
            "--sound",
            "off",
            "--confirm-quit",
            "off",
            "--fast-boot",
            "on",
            "--fast-forward",
            "off" if realtime else "on",
            "--conout",
            "2",
            "--harddrive",
            hd_dir,
            "--auto",
            auto_prog,
        ]
        env = os.environ.copy()
        env["SDL_VIDEODRIVER"] = "dummy"
        t0 = time.monotonic()
        proc = subprocess.Popen(
            cmd,
            env=env,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
        os.set_blocking(proc.stdout.fileno(), False)
        buf = bytearray()

        def read_atari_out():
            chunk = proc.stdout.read(4096)
            if not chunk:
                return None
            buf.extend(chunk)
            return buf.decode("latin1", errors="replace").replace("\r\n", "\n").replace("\r", "\n")

        txt = poll_until(
            proc,
            read_atari_out,
            r"Failed assertions:\s*\d+\n\*{10,}",
            get_timeout("atari", suite, realtime),
            interval=0.05,
        )
        dt = time.monotonic() - t0
        results[suite] = with_elapsed(parse_counts(txt), dt)
    return results


def run_msx2(root, suites_to_run, workdir, realtime=False, target="msx2"):
    emu = find_openmsx()
    dos_dir = find_msxdos2()
    if not emu or not dos_dir:
        return {s: (None, None, [], 0.0) for s in suites_to_run}

    throttle = "on" if realtime else "off"
    env = os.environ.copy()
    env["SDL_VIDEODRIVER"] = "dummy"
    env["SDL_AUDIODRIVER"] = "dummy"
    results = {}

    for suite in suites_to_run:
        disk_dir = os.path.abspath(os.path.join(workdir, f"{target}_{suite}"))
        os.makedirs(disk_dir, exist_ok=True)
        for sysfile in ("MSXDOS2.SYS", "COMMAND2.COM"):
            shutil.copyfile(os.path.join(dos_dir, sysfile), os.path.join(disk_dir, sysfile))

        uname = suite.upper()
        com_path = os.path.join(disk_dir, f"{uname}.COM")
        if not build_suite(root, suite, workdir, target, com_path):
            results[suite] = (None, None, [], 0.0)
            continue

        run_line = f"{uname} {' '.join(PARAMS_ARGS)}" if suite == "params" else uname
        bat_lines = ["MODE 80", run_line, "ECHO ===DONE==="]
        with open(os.path.join(disk_dir, "AUTOEXEC.BAT"), "wb") as bf:
            bf.write(("\r\n".join(bat_lines) + "\r\n").encode("ascii"))

        tcl_path = os.path.join(workdir, f"{target}_{suite}.tcl")
        tcl = f"""
set renderer none
set sound_driver null
set throttle {throttle}

set seen_lines [list]
array set seen_map {{}}
set finished 0

proc read_vram_lines {{}} {{
    if {{[peek 0xFCAF] != 0}} {{ return [list] }}
    set cols [expr {{[peek 0xF3AE] > 40 ? 80 : 40}}]
    set raw [debug read_block VRAM 0 [expr {{$cols * 24}}]]
    set out [list]
    for {{set r 0}} {{$r < 24}} {{incr r}} {{
        set line ""
        for {{set c 0}} {{$c < $cols}} {{incr c}} {{
            scan [string index $raw [expr {{$r * $cols + $c}}]] %c ch
            if {{$ch < 32 || $ch > 126}} {{ set ch 32 }}
            append line [format %c $ch]
        }}
        lappend out [string trimright $line]
    }}
    return $out
}}

proc scan_vram {{}} {{
    set lines [read_vram_lines]
    set n [llength $lines]
    for {{set i 0}} {{$i < $n}} {{incr i}} {{
        set s [string trim [lindex $lines $i]]
        if {{[string match "---*---" $s]}} {{
            if {{![info exists ::seen_map($s)]}} {{
                set ::seen_map($s) 1
                lappend ::seen_lines $s
            }}
        }} elseif {{[string first "Assertion failed" $s] >= 0}} {{
            set j [expr {{$i + 1}}]
            while {{$j < $n && ![regexp {{line\\s+[0-9]+}} $s] && $j <= $i + 4}} {{
                set nxt [string trim [lindex $lines $j]]
                if {{$nxt eq ""}} {{ break }}
                append s $nxt
                incr j
            }}
            if {{![info exists ::seen_map($s)]}} {{
                set ::seen_map($s) 1
                lappend ::seen_lines $s
            }}
        }}
    }}
    return $lines
}}

proc finish_run {{}} {{
    if {{$::finished}} {{ return }}
    set ::finished 1
    set lines [scan_vram]
    foreach ln $::seen_lines {{
        puts stderr "OUT $ln"
    }}
    foreach ln $lines {{
        puts stderr "OUT $ln"
    }}
    quit
}}

debug set_bp 0x0005 {{[reg C] == 0x62 && (([peek 0xC021] == 0xC3 && [reg SP] == ([peek 0xC039]*256 + [peek 0xC038])) || ([peek 0x0100] == 0xC3 && [peek 0x0103] == 0xC3 && [reg SP] == ([peek 0x0108]*256 + [peek 0x0107])))}} {{
    finish_run
}}

proc poll_vram {{}} {{
    if {{$::finished}} {{ return }}
    set lines [scan_vram]
    foreach ln $lines {{
        if {{[string first "===DONE===" $ln] >= 0}} {{
            finish_run
            return
        }}
    }}
    after time 0.25 poll_vram
}}

after time 1.0 poll_vram
"""
        with open(tcl_path, "w", encoding="ascii") as tf:
            tf.write(tcl)

        cmd = [
            emu,
            "-machine",
            "Boosted_MSX2_EN",
            "-ext",
            "msxdos2",
            "-diska",
            disk_dir,
            "-script",
            tcl_path,
        ]
        t0 = time.monotonic()
        proc = run_with_timeout(cmd, timeout=get_timeout("msx2", suite, realtime), env=env)
        dt = time.monotonic() - t0
        if proc is None:
            results[suite] = (None, None, [], dt)
            continue
        raw_err = proc.stderr.decode("latin1", errors="replace")
        out_lines = [ln[4:] for ln in raw_err.splitlines() if ln.startswith("OUT ")]
        results[suite] = with_elapsed(parse_counts("\n".join(out_lines)), dt)
    return results


TARGET_RUNNERS = {
    "amiga": run_amiga,
    "atari": run_atari,
    "x16gs": lambda root, s, w, rt: run_x16_family(root, "x16gs", s, w, realtime=rt),
    "x16": lambda root, s, w, rt: run_x16_family(root, "x16", s, w, realtime=rt),
    "agon": run_agon,
    "c64": run_c64,
    "msx2": lambda root, s, w, rt: run_msx2(root, s, w, realtime=rt, target="msx2"),
    "msx2_24": lambda root, s, w, rt: run_msx2(root, s, w, realtime=rt, target="msx2_24"),
    "spectrum": run_spectrum,
    "zxnext": lambda root, s, w, rt: run_zxnext(root, s, w, realtime=rt, target="zxnext"),
    "zxnext_24": lambda root, s, w, rt: run_zxnext(root, s, w, realtime=rt, target="zxnext_24"),
}


def format_time_s(t):
    if t is None:
        return ""
    return f"{t:.0f}" if t >= 9.95 else f"{t:.1f}"


def run_target(root, target, realtime=False, only_suites=None):
    info = TARGET_INFO[target]
    supported = info["suites"]
    selected = [s for s, _ in SUITES if only_suites is None or s in only_suites]
    suites_list = [s for s in selected if s in supported]
    with tempfile.TemporaryDirectory(prefix=f"pasta84_{target}_", dir=os.path.join(root, "build")) as workdir:
        runner = TARGET_RUNNERS.get(target)
        if runner:
            raw_res = runner(root, suites_list, workdir, realtime)
        else:
            raw_res = {s: run_single_host_suite(root, target, s, workdir) for s in suites_list}

    suite_rows = {}
    all_failures = []
    pass_total = 0
    fail_total = 0
    expected_total = 0
    elapsed = 0.0
    missing_any = False

    for s, exp in SUITES:
        if only_suites is not None and s not in only_suites:
            continue
        if s not in supported:
            suite_rows[s] = ("n/a", None, None, None)
        else:
            expected_total += exp
            entry = raw_res.get(s)
            dt = entry[3] if entry and len(entry) > 3 and entry[3] is not None else 0.0
            elapsed += dt
            if not entry or entry[0] is None or entry[1] is None or (entry[0] + entry[1]) == 0:
                suite_rows[s] = ("???", None, None, dt)
                missing_any = True
            else:
                p, f = entry[0], entry[1]
                fails = entry[2] if len(entry) > 2 else []
                suite_rows[s] = ("ran", p, f, dt)
                pass_total += p
                fail_total += f
                all_failures.extend(fails)

    ok = (not missing_any) and (fail_total == 0) and (pass_total + fail_total == expected_total)
    return {
        "target": target,
        "label": info["label"],
        "short": info.get("short", info["label"]),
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
    width = 48 if show_time else 38
    out = [
        "=" * width,
        f"Results of PASTA/80 version {version} tests".center(width).rstrip(),
        "=" * width,
        "",
    ]
    route = f"{host_desc} ---> {res['label']}"
    pad = max(0, (width - len(route)) // 2)
    out.append(" " * pad + route)
    out.append("")
    if show_time:
        out.append(f"{'Tests':>8}  {'Cases':>8}  {'Passed':>8}  {'Failed':>8}  {'Time':>8}")
        out.append("--------  --------  --------  --------  --------")
    else:
        out.append(f"{'Tests':>8}  {'Cases':>8}  {'Passed':>8}  {'Failed':>8}")
        out.append("--------  --------  --------  --------")
    for s, _ in SUITES:
        if s not in res["rows"]:
            continue
        kind, p, f, dt = res["rows"][s]
        if kind == "n/a":
            row_s = f"{s:>8}  {'n/a':>8}  {'n/a':>8}  {'n/a':>8}"
            if show_time:
                row_s += f"  {'n/a':>8}"
        elif kind == "???":
            row_s = f"{s:>8}  {'???':>8}  {'???':>8}  {'???':>8}"
            if show_time:
                row_s += f"  {format_time_s(dt):>8}"
        else:
            row_s = f"{s:>8}  {p + f:>8}  {p:>8}  {f:>8}"
            if show_time:
                row_s += f"  {format_time_s(dt):>8}"
        out.append(row_s)
    tot = res["passed"] + res["failed"]
    if show_time:
        out.append("--------  --------  --------  --------  --------")
        out.append(
            f"{'Total':>8}  {tot:>8}  {res['passed']:>8}  {res['failed']:>8}  {format_time_s(res['elapsed']):>8}"
        )
    else:
        out.append("--------  --------  --------  --------")
        out.append(f"{'Total':>8}  {tot:>8}  {res['passed']:>8}  {res['failed']:>8}")
    out.append("")
    if not res["missing"] and tot != res["expected"]:
        out.append(f"Wrong number of tests ({res['expected']} expected)!")
        out.append("")

    if res["ok"]:
        badge = "\033[1;30;42m   PASS   \033[0m" if use_color else "[  PASS  ]"
    else:
        badge = "\033[1;37;41m   FAIL   \033[0m" if use_color else "[  FAIL  ]"
    out.append(" " * ((width - 10) // 2) + badge)
    if show_time:
        out.append("")
        out.append(f"Execution time: {res['elapsed']:.3f}s (all times in seconds).")
    if verbose and res.get("failures"):
        out.append("")
        out.append("Failed assertions:")
        for fl in res["failures"]:
            out.append(f"  {fl}")
    return "\n".join(out)


def print_report_card(version, host_desc, res, use_color=True, show_time=True, verbose=False):
    print(format_report_card(version, host_desc, res, use_color=use_color, show_time=show_time, verbose=verbose))
    print(flush=True)


def format_cell_short(row, exp, show_time=True):
    kind, p, f, dt = row
    if kind in ("n/a", "???"):
        return kind
    if p + f != exp:
        return f"*{p}/{f}"
    if f > 0:
        return f"{p}/{f}"
    return format_time_s(dt) if show_time else str(p)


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
    t_col_width = max([len("Expected")] + [len(r["label"]) for r in ordered])

    exp_cells = [str(suite_exp[s]) for s in suite_names] + [str(total_exp)]
    rows_formatted = [("    ", "Expected", exp_cells)]

    for r in ordered:
        icon = "PASS" if r["ok"] else "FAIL"
        cells = [format_cell_short(r["rows"][s], suite_exp[s], show_time=show_time) for s in suite_names]
        if show_time:
            tot_cell = format_time_s(r["elapsed"])
        else:
            tot = r["passed"] + r["failed"]
            tot_cell = str(r["passed"]) if (not r["missing"] and tot == total_exp) else f"*{r['passed']}"
        cells.append(tot_cell)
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
    if show_time:
        print("All times in seconds (execution only); failing cells show passed/failed.")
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


def format_md_cell(target, suite, row, exp):
    kind, p, f, dt = row
    if kind == "n/a":
        if target == "c64" and suite == "files":
            return "—²"
        if suite in ("files", "params"):
            return "—¹"
        return "—"
    if kind == "???":
        return "???³"
    if p + f != exp:
        return f"{p}/{f}³"
    if f > 0:
        return f"{p}/{f}"
    return format_time_s(dt)


def row_status_icon(r, suite_names, suite_exp):
    if r["ok"]:
        return "🟩"
    for s in suite_names:
        kind, p, f, _ = r["rows"][s]
        exp = suite_exp[s]
        if kind == "???":
            return "🟥"
        if kind == "ran":
            if p + f != exp:
                return "🟥"
            if f > 0 and (r["target"], s) not in EXPECTED_WIDTH_FAILS:
                return "🟥"
    return "🟦"


def read_progression_rows(out_path):
    if not os.path.exists(out_path):
        return [], []
    with open(out_path, "r", encoding="utf-8", errors="replace") as f:
        lines = f.read().splitlines()
    in_sec = False
    headers = []
    rows = []
    for ln in lines:
        s = ln.strip()
        if s == "## Timing Progression":
            in_sec = True
            continue
        if not in_sec:
            continue
        if s.startswith("## "):
            break
        if not s.startswith("|"):
            if headers:
                break
            continue
        cols = [c.strip() for c in s.strip("|").split("|")]
        if not headers:
            headers = ["ZX Spec." if c == "ZX Spectrum" else c for c in cols]
            continue
        if all(re.fullmatch(r":?-+:?", c) for c in cols):
            continue
        row = {}
        for i, h in enumerate(headers):
            cell = cols[i] if i < len(cols) else "—"
            if h not in ("Date", "Commit", "Cases"):
                cell = re.sub(r"(\d)s?\*?\s*([🟩🟦🟥])", r"\1\2", cell)
            row[h] = cell
        rows.append(row)
    return headers, rows


def format_progression_time(r, icon):
    return f"{format_time_s(r['elapsed'])}{icon}"


def write_docs_markdown(root, version, host_desc, results, skipped, is_full_run=False):
    out_path = os.path.join(root, "docs", "frontend", "pasta80", "test-results.md")
    ordered = sorted(results, key=lambda r: r["label"].lower())
    suite_names = [s for s, _ in SUITES]
    suite_exp = dict(SUITES)
    total_exp = sum(exp for _, exp in SUITES)
    hdr_cols = suite_names + ["Total"]
    exp_md = [str(suite_exp[s]) for s in suite_names] + [str(total_exp)]

    today = datetime.date.today().isoformat()
    prog_headers, prog_rows = read_progression_rows(out_path)
    if is_full_run:
        new_row = {"Date": today}
        for r in ordered:
            icon = row_status_icon(r, suite_names, suite_exp)
            new_row[r.get("short", r["label"])] = format_progression_time(r, icon)
        if prog_rows and prog_rows[-1].get("Date") == today:
            prog_rows[-1] = new_row
        else:
            prog_rows.append(new_row)

    target_labels_set = set()
    if is_full_run:
        target_labels_set.update(r.get("short", r["label"]) for r in ordered)
    for h in prog_headers:
        if h not in ("Date", "Commit", "Cases"):
            target_labels_set.add(h)
    prog_targets = sorted(target_labels_set, key=lambda s: s.lower())

    lines = [
        "# PASTA/80 Cross-Target Test Results",
        "",
        f"Automated results from running the PASTA/80 v{version} test suites across IR4(th) targets with pasta84/selftest.py. All times in seconds (execution only, excluding host compilation).",
        "",
        f"Date: {today}",
        "",
        "## Results Matrix",
        "",
        "Passing cells show execution time in seconds; failing cells show passed/failed assertions.",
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
        cells.append(format_time_s(r["elapsed"]))
        short = r.get("short", r["label"])
        lines.append(f"| {icon} | {short} | " + " | ".join(cells) + " |")

    lines.extend(
        [
            "",
            "1. No host filesystem or CLI argument vector exposed for these targets/suites.",
            "2. C64 1541 DOS is sequential-only (no fsseek or fsmode_readwrite); files.pas requires random-access Seek.",
            "3. Incomplete or mismatched suite assertion counts (including timed-out ??? suites).",
        ]
    )

    if prog_rows:
        lines.extend(
            [
                "",
                "## Timing Progression",
                "",
                "| Date | " + " | ".join(prog_targets) + " |",
                "| --- | " + " | ".join("---:" for _ in prog_targets) + " |",
            ]
        )
        for row in prog_rows:
            t_cells = [row.get(lbl, "—") for lbl in prog_targets]
            lines.append(
                f"| {row.get('Date', '')} | "
                + " | ".join(t_cells)
                + " |"
            )
        lines.extend(
            [
                "",
                "All times in seconds.",
            ]
        )

    lines.extend(
        [
            "",
            "## Reproducing",
            "",
            "```sh",
            "python3 pasta84/selftest.py                # run all available targets",
            "python3 pasta84/selftest.py -t x16gs       # run a single target",
            "python3 pasta84/selftest.py --update-docs  # refresh this page",
            "```",
        ]
    )

    failing = [r for r in ordered if r.get("failures")]
    if failing:
        lines.extend(["", "## Failures"])
        for r in failing:
            lines.extend(["", f"### {r['label']}", "", "```text"])
            lines.extend(r["failures"])
            lines.append("```")

    if skipped:
        lines.extend(["", "## Skipped Targets", ""])
        for t, reason in sorted(skipped, key=lambda x: TARGET_INFO[x[0]]["label"].lower()):
            info = TARGET_INFO[t]
            lines.append(f"- {info['label']} (-t {t}): {reason}")

    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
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
        write_docs_markdown(
            root,
            version,
            host_desc,
            results,
            skipped,
            is_full_run=(args.target == "all" and only_suites is None),
        )

    if only_suites is None and args.target in ("all", "arm64") and target_available(root, "arm64")[0]:
        if not run_ide_seam_test(root):
            return 1

    if args.target != "all" and results and not results[0]["ok"]:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
