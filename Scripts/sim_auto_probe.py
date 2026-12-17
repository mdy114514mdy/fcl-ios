#!/usr/bin/env python3
"""手动 ios27-simulator workflow 的启动取证脚本（不是产品代码）。

前置：前一步已导出 SIM_UDID，模拟器已 boot，FCL.app 已编到 build/SimDerivedData。
只做有界子进程调用，避免 simctl/日志服务偶发卡住整个 job。
"""
import os
import re
import shutil
import signal
import glob
import struct
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
UDID = os.environ.get("SIM_UDID", "").strip()
APP = os.path.join(ROOT, "build/SimDerivedData/Build/Products/Release-iphonesimulator/FCL.app")
if not UDID:
    sys.exit("SIM_UDID is empty")


def run(label, args, timeout=30, show=True, tail=5000):
    print(f"\n### {label} :: {' '.join(args)}", flush=True)
    t0 = time.time()
    try:
        p = subprocess.run(args, capture_output=True, text=True, timeout=timeout)
        print(f"{label}: rc={p.returncode} elapsed={time.time()-t0:.1f}s", flush=True)
        if show and p.stdout.strip():
            print("stdout:\n" + p.stdout[-tail:], flush=True)
        if show and p.stderr.strip():
            print("stderr:\n" + p.stderr[-tail:], flush=True)
        return p.returncode, p.stdout, p.stderr
    except subprocess.TimeoutExpired:
        print(f"{label}: TIMEOUT after {time.time()-t0:.1f}s", flush=True)
        return 124, "", "TIMEOUT"


print("SIM_APP_PROBE_START", time.strftime("%FT%TZ", time.gmtime()), "UDID", UDID, "APP_EXISTS", os.path.exists(APP), flush=True)
if not os.path.exists(APP):
    sys.exit("FCL.app missing")


def find_host_jdk():
    """找一个 arm64 macOS JDK，仅用于 Simulator 里验证 Swift/JLI_Launch 桥接。"""
    candidates = []
    for line in subprocess.run(["java", "-XshowSettings:properties", "-version"], capture_output=True, text=True, timeout=20).stderr.splitlines():
        if "java.home =" in line:
            candidates.append(line.split("=", 1)[1].strip())
    candidates += sorted(glob.glob("/Library/Java/JavaVirtualMachines/*/Contents/Home"), reverse=True)
    candidates += sorted(glob.glob("/opt/homebrew/Cellar/openjdk*/*/libexec/openjdk.jdk/Contents/Home"), reverse=True)
    for home in candidates:
        jli = os.path.join(home, "lib/libjli.dylib")
        jvm = os.path.join(home, "lib/server/libjvm.dylib")
        if os.path.isfile(jli) and os.path.isfile(jvm):
            return home
    return None


if os.environ.get("SIM_BUNDLE_HOST_JDK") == "1":
    print("\n=== EXPERIMENT: bundle host macOS JDK into simulator app ===", flush=True)
    jdk = find_host_jdk()
    print("HOST_JDK", jdk, flush=True)
    if not jdk:
        sys.exit("no host macOS JDK with libjli/libjvm found")
    run("host-java-version", [os.path.join(jdk, "bin/java"), "-version"], 20)
    run("host-libjvm-file", ["file", os.path.join(jdk, "lib/server/libjvm.dylib")], 15)
    target = os.path.join(APP, "runtime/java_runtimes/java-17-openjdk")
    os.makedirs(os.path.dirname(target), exist_ok=True)
    if os.path.exists(target):
        shutil.rmtree(target)
    tcopy = time.time()
    shutil.copytree(jdk, target, symlinks=False)
    print(f"copied host JDK -> {target} in {time.time()-tcopy:.1f}s", flush=True)
    # 实验：把复制出来的 JDK 内所有 thin Mach-O 的 LC_BUILD_VERSION.platform
    # 从 MACOS(1) 改为 IOSSIMULATOR(7)，重新 ad-hoc 签名后再交给 Simulator dyld。
    # 只改副本、不改 runner 的原 JDK；这是可行性探针，不是可发布的真机 runtime。
    patched_files = []
    for dirpath, _, files in os.walk(target):
        for fn in files:
            path = os.path.join(dirpath, fn)
            if os.path.islink(path) or not os.path.isfile(path):
                continue
            try:
                data = bytearray(open(path, "rb").read())
                if len(data) < 32 or data[:4] != b"\xcf\xfa\xed\xfe":
                    continue
                ncmds = struct.unpack_from("<I", data, 16)[0]
                off = 32
                changed = 0
                for _ in range(ncmds):
                    if off + 24 > len(data):
                        break
                    cmd, sz = struct.unpack_from("<II", data, off)
                    if sz < 8:
                        break
                    if cmd == 0x32 and off + 12 <= len(data):
                        platform = struct.unpack_from("<I", data, off + 8)[0]
                        if platform == 1:
                            struct.pack_into("<I", data, off + 8, 7)
                            changed += 1
                    off += sz
                if changed:
                    open(path, "wb").write(data)
                    patched_files.append(path)
            except (OSError, struct.error):
                continue
    print(f"Mach-O platform MACOS->IOSSIMULATOR patched count={len(patched_files)}", flush=True)
    for path in patched_files[:8]:
        print("  patched", os.path.relpath(path, target), flush=True)
    sign_fail = 0
    for path in patched_files:
        rc = subprocess.run(["codesign", "--force", "--sign", "-", path], capture_output=True, text=True, timeout=30).returncode
        if rc != 0:
            sign_fail += 1
    print(f"re-signed patched Mach-O count={len(patched_files)-sign_fail} failures={sign_fail}", flush=True)
    run("bundled-jli", ["ls", "-l", os.path.join(target, "lib/libjli.dylib")], 10)
    run("re-sign-with-host-jdk", ["codesign", "--force", "--deep", "--sign", "-", APP], 90)

run("bootstatus", ["xcrun", "simctl", "bootstatus", UDID, "-b"], 60, True, 800)
run("plutil", ["plutil", "-lint", os.path.join(APP, "Info.plist")], 15)
run("codesign-verify", ["codesign", "--verify", "--deep", "--strict", "--verbose=2", APP], 20)
rc, _, _ = run("install", ["xcrun", "simctl", "install", UDID, APP], 120)
if rc != 0:
    sys.exit(1)
time.sleep(3)

# 对照实验：先启动系统自带 Settings。若它也无法保持运行，问题在模拟器/VM 而非 FCL。
run("control-launch-settings", ["xcrun", "simctl", "launch", UDID, "com.apple.Preferences"], 25)
time.sleep(5)
run("control-pgrep-settings", ["pgrep", "-fl", "Preferences.app/Preferences"], 15)
run("control-terminate-settings", ["xcrun", "simctl", "terminate", UDID, "com.apple.Preferences"], 15)

# 用文件接 console 输出，避免 xcrun 的辅助进程继承管道导致 communicate 永不返回。
out_path = os.path.join(ROOT, "console-pty.txt")
env = os.environ.copy()
env["SIMCTL_CHILD_NSUnbufferedIO"] = "YES"
t0 = time.time()
with open(out_path, "wb") as fh:
    proc = subprocess.Popen(
        ["xcrun", "simctl", "launch", "--console-pty", "--terminate-running-process", UDID, "com.fcl.ios"],
        stdout=fh, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
        start_new_session=True, env=env,
    )
    timed_out = False
    while proc.poll() is None and time.time() - t0 < 30:
        time.sleep(1)
        if int(time.time() - t0) % 5 == 0:
            pgrep = subprocess.run(["pgrep", "-fl", "FCL.app/FCL"], capture_output=True, text=True).stdout.strip()
            print(f"t+{time.time()-t0:.1f}s console_poll={proc.poll()} pgrep={pgrep[:300]}", flush=True)
    if proc.poll() is None:
        timed_out = True
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            pass
print(f"console_pty finished={not timed_out} rc={proc.returncode} elapsed={time.time()-t0:.1f}s", flush=True)
try:
    print("CONSOLE_PTY_OUTPUT_BEGIN\n" + open(out_path, encoding="utf-8", errors="replace").read()[-20000:] + "\nCONSOLE_PTY_OUTPUT_END", flush=True)
except OSError as exc:
    print("read console output failed:", exc, flush=True)
run("pgrep-after", ["pgrep", "-fl", "FCL.app/FCL"], 15)

# 容器可能由 launchd 创建；App 哪怕只跑到 didFinish 第一行也会留下 boot-trace.log。
rc, out, _ = run("app-container", ["xcrun", "simctl", "get_app_container", UDID, "com.fcl.ios", "data"], 20)
data = next((line.strip() for line in out.splitlines() if line.strip().startswith("/")), "")
print("APP_DATA", data, flush=True)
if data:
    docs = os.path.join(data, "Documents")
    print("DOCUMENTS_EXISTS", os.path.isdir(docs), flush=True)
    if os.path.isdir(docs):
        for fn in ["boot-trace.log", "jvm-probe-result.txt", "jvm-smoke.log", "jvm-running.flag"]:
            fp = os.path.join(docs, fn)
            print(f"\n### FILE {fn} exists={os.path.exists(fp)}", flush=True)
            if os.path.exists(fp):
                print(open(fp, encoding="utf-8", errors="replace").read()[-12000:], flush=True)
    # 留一份 marker，方便直接再启一次确认 JVM 探针是否被触发。
    os.makedirs(docs, exist_ok=True)
    if not os.path.exists(os.path.join(docs, ".run-jvm-probe")):
        open(os.path.join(docs, ".run-jvm-probe"), "w").write("1")
    trace_path = os.path.join(docs, "boot-trace.log")
    trace_text = open(trace_path, encoding="utf-8", errors="replace").read() if os.path.exists(trace_path) else ""
    if "SceneDelegate window made key and visible" in trace_text:
        print("\n=== 场景窗口已建立，重启并触发内置 JVM 探针 ===", flush=True)
        run("terminate-for-probe", ["xcrun", "simctl", "terminate", UDID, "com.fcl.ios"], 20)
        time.sleep(1)
        run("relaunch-for-probe", ["xcrun", "simctl", "launch", UDID, "com.fcl.ios"], 25)
        time.sleep(10)
        run("pgrep-after-marker", ["pgrep", "-fl", "FCL.app/FCL"], 15)
        for fn in ["boot-trace.log", "jvm-probe-result.txt", "jvm-smoke.log", "jvm-running.flag"]:
            fp = os.path.join(docs, fn)
            print(f"\n### AFTER MARKER {fn} exists={os.path.exists(fp)}", flush=True)
            if os.path.exists(fp):
                print(open(fp, encoding="utf-8", errors="replace").read()[-12000:], flush=True)

print("\n=== recent DiagnosticReports / simulated crash files ===", flush=True)
for root in [os.path.expanduser("~/Library/Logs/DiagnosticReports"), os.path.expanduser(f"~/Library/Developer/CoreSimulator/Devices/{UDID}/data/Library/Logs")]:
    if not os.path.isdir(root):
        continue
    for dirpath, _, files in os.walk(root):
        for fn in files:
            fp = os.path.join(dirpath, fn)
            try:
                if os.path.getmtime(fp) >= t0 - 600 and os.path.getsize(fp) > 0:
                    print("FILE", os.path.getsize(fp), fp, flush=True)
                    if fn.endswith((".ips", ".crash")) and ("FCL" in fp or "FCL" in fn):
                        print(open(fp, encoding="utf-8", errors="replace").read()[:16000], flush=True)
            except OSError:
                pass
device_log = os.path.expanduser(f"~/Library/Developer/CoreSimulator/Devices/{UDID}/data/Library/Logs/system.log")
if os.path.exists(device_log):
    text = open(device_log, encoding="utf-8", errors="replace").read()
    print("\n=== simulator data/Library/Logs/system.log ===\n" + text[-16000:], flush=True)
    try:
        open(os.path.join(ROOT, "sim-device-system.log"), "w", encoding="utf-8").write(text)
    except OSError:
        pass
root_reports = "/Library/Logs/DiagnosticReports"
if os.path.isdir(root_reports):
    for dirpath, _, files in os.walk(root_reports):
        for fn in files:
            fp = os.path.join(dirpath, fn)
            try:
                if os.path.getmtime(fp) >= t0 - 600 and ("FCL" in fn or "fcl" in fn.lower()):
                    print("ROOT_REPORT", fp, flush=True)
                    print(open(fp, encoding="utf-8", errors="replace").read()[:16000], flush=True)
            except OSError:
                pass
print("SIM_APP_PROBE_DONE", flush=True)
