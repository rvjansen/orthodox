"""Build and smoke-test a relocatable editor kit from a clean checkout."""
import os
import platform
import shutil
import subprocess
from pathlib import Path

root = Path.cwd()
sdk = Path(os.getenv("CREXX_BUILD_DIR", root / "sdk"))
src = Path(os.getenv("CREXX_SOURCE_DIR", root / "sdk-src"))
runtime = sdk / "bin"
win = os.name == "nt"
mac = platform.system() == "Darwin"
arch = "arm64" if platform.machine() == "arm64" else "x64"
system = "windows" if win else "macos" if mac else "linux"
name = f"editors-0.1.0-{system}-{arch}"
kit = root / "stage" / name
out = kit / "build"
out.mkdir(parents=True)
os.environ.update(CREXX_SOURCE_DIR=str(src), CREXX_BUILD_DIR=str(sdk),
                  DSLSH="", PATH=str(runtime) + os.pathsep + os.environ["PATH"])


def run(*args, **kwargs):
    subprocess.run(args, check=True, **kwargs)


def copy(path, dest):
    path = Path(path)
    dest.parent.mkdir(parents=True, exist_ok=True)
    if path.is_dir():
        shutil.copytree(path, dest, ignore=shutil.ignore_patterns("__pycache__", "*~"))
    else:
        shutil.copy2(path, dest)


def launcher(path, command):
    path.write_text('#!/bin/sh\nset -eu\nbin=$(cd "$(dirname "$0")" && pwd)\n'
                    'export PATH="$bin:$PATH"\nexec ' + command + ' "$@"\n')
    path.chmod(0o755)


assets = ["keywords", "macros", "xmacros", "nepm.pro", "eos2.pro",
          "gui/commands.txt", "gui/palettes.json", "src/terminal/help.txt",
          "src/terminal/xmacros", "nx2.pro.example"]
for item in assets + ["README.md"]:
    copy(item, kit / item)
for editor in ("nx2", "nepm", "t2"):
    copy(f"doc/{editor}/manual.pdf", kit / f"{editor}.pdf")
copy(src / "LICENSE", kit / "cREXX-LICENSE")
suffix = ".exe" if win else ""
for tool in ("rxc", "rxc-b", "rxc-c", "rxc-g", "rxas", "rxvm", "rxvme"):
    copy(runtime / (tool + suffix), out / (tool + suffix))
for pattern in ("*.rxbin", "*.rxvmplugin", "*.dll", "*.dylib", "*.so*",
                "*.rxplugin",
                "providers/*.rxplugin",
                "providers/*.json"):
    for path in runtime.glob(pattern):
        if "jit_orc" in path.name:
            continue
        copy(path, out / path.relative_to(runtime))

if not mac:
    run("cmake", "-S", "gui", "-B", "build/syntax", f"-DCMAKE_INSTALL_PREFIX={root}/build",
        *(["-A", "x64"] if win else []))
    run("cmake", "--build", "build/syntax", "--config", "Release", "--target", "install")
if win:
    copy("windows/nx2.pro", kit / "windows/nx2.pro")
    run("cmd", "/c", "windows\\build-t2.cmd")
    for module in ("nepm", "xhost"):
        shutil.copy2(module + ".rexx", "build")
        run("rxc", module + ".rexx", cwd="build")
        run("rxas", module + ".rxas", cwd="build")
    run("cmake", "-S", "tools/windows", "-B", "build-win", "-G", "Ninja",
        "-DCMAKE_C_COMPILER=gcc", "-DCMAKE_CXX_COMPILER=g++", "-DCMAKE_BUILD_TYPE=Release",
        f"-DCREXX_SOURCE_DIR={src}", f"-DCREXX_BUILD_DIR={sdk}",
        f"-DCRXCURSES_SOURCE_DIR={root}/build/crxcurses-work")
    run("cmake", "--build", "build-win")
    run("ctest", "--test-dir", "build-win", "--output-on-failure")
    for pattern in ("nx*.exe", "*.rxplugin", "*.dll", "*.rxbin"):
        for path in Path("build-win").glob(pattern):
            if path.name != "nx2-smoke.exe":
                copy(path, out / path.name)
    run("msbuild", "windows/Nepm.csproj", "-restore", "-m", "-p:Configuration=Release", "-p:Platform=x64")
    exe = next(Path("windows/bin").rglob("Nepm.exe"))
    copy(exe.parent, kit / "WinUI")
    (out / "nepm.cmd").write_text('@echo off\nsetlocal\nset "PATH=%~dp0;%PATH%"\n"%~dp0..\\WinUI\\Nepm.exe" %*\n')
    (out / "t2.cmd").write_text('@echo off\n"%~dp0rxvm.exe" "%~dp0t2.rxbin" -a %*\n')
else:
    run("make", *(["all"] if mac else ["nx2", "t2", "nepm-helper"]))
    run("cc", "-O2", "-DNX_BUNDLED", "-I", src / "interpreter", "src/terminal/nxhost.c",
        "-L", runtime, "-lcrexxsaa", "-Wl,-rpath," + ("@loader_path" if mac else "$ORIGIN"),
        "-o", out / "nxhost")
    copy("src/terminal/nxfilter.sh", kit / "src/terminal/nxfilter.sh")
    for file in ("nxdriver.rxbin", "nx2", "t2"):
        copy("build/" + file, out / file)
    for file in (["t2"] if mac else ["nx2", "t2"]):
        script = out / file
        location = "$bin/nepm.app/Contents/MacOS" if mac else "$bin"
        lines = script.read_text().splitlines(keepends=True)
        index = next(i for i, line in enumerate(lines) if line.startswith("bin="))
        lines.insert(index + 1, f'export PATH="{location}:$PATH"\n')
        script.write_text("".join(lines))
    if mac:
        app = out / "nepm.app"
        copy("build/nepm.app", app)
        res = app / "Contents/Resources"
        for file in ("toolpath", "projectpath"):
            (res / file).unlink()
        for item in assets:
            copy(item, res / item)
        for file in list(out.iterdir()):
            if file.name not in ("nepm.app", "nx2", "t2"):
                if file.name == "nxdriver.rxbin":
                    continue
                target = app / "Contents/MacOS" / file.name
                file.replace(target)
                if file.name == "nxhost":
                    file.symlink_to(target.relative_to(out))
        run("codesign", "--force", "--deep", "--sign", "-", app)
        run("codesign", "--verify", "--deep", app)
        run(app / "Contents/MacOS/nepm", "--test", cwd=kit, timeout=100)
    else:
        for item in ("nx2b.rxbin", "rxnxnative.rxplugin", "curses-build/rxcurses.rxplugin",
                     "nepm-helper", "nepm.rxbin", "xhost.rxbin", "libnepm_syntax.so"):
            copy("build/" + item, out / item)
        copy("linux", kit / "linux")
        launcher(out / "nepm", '/usr/bin/python3 "$bin/../linux/nepm.py"')

copy("build/t2.rxbin", out / "t2.rxbin")
os.environ["PATH"] = str(out) + os.pathsep + os.environ["PATH"].split(os.pathsep, 1)[1]
if win:
    run(root / "build-win/nx2-smoke.exe", cwd=out, timeout=120)
    run(kit / "WinUI/Nepm.exe", "--smoke", cwd=kit, timeout=120)
else:
    if not mac:
        run("xvfb-run", "-a", "/usr/bin/python3", "-B", "linux/smoke.py", cwd=kit, timeout=90)
    run(out / "nx2", "--help", cwd=kit)
    run(out / "t2", "--help", cwd=kit)
    (kit / "tools").symlink_to(root / "tools", target_is_directory=True)
    try:
        run("expect", "tools/test-t2.exp", cwd=kit, timeout=180)
        run("expect", "tools/test-nx2b.exp", "nx2", cwd=kit, timeout=600)
    finally:
        (kit / "tools").unlink()
shutil.make_archive(str(root / "dist" / name), "zip" if win else "gztar", kit.parent, name)
