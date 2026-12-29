"""Discover local tools and build the optional DSLSH dependency for Ninja."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

out = Path("build/ninja")
config = out / "config"


def write_if_changed(path, value):
    if not path.exists() or path.read_text() != value:
        path.write_text(value)


def configure():
    out.mkdir(parents=True, exist_ok=True)
    tools = {}
    for name in ("rxc", "rxas", "rxvm", "python3"):
        path = shutil.which(name)
        if not path:
            sys.exit(f"Missing {name} on PATH")
        tools[name] = str(Path(path).absolute())
    checkout = os.environ.get("DSLSH", "~/apps/DSL-Syntax-Highlighter")
    source = Path(checkout).expanduser().resolve() / "codebuffer"
    if checkout and not (source / "dslsyntax_editor.h").is_file():
        if "DSLSH" in os.environ:
            sys.exit(f"DSLSH checkout not found at {checkout}")
        checkout = ""
    write_if_changed(config, json.dumps([tools["rxc"], str(source) if checkout else ""]))
    write_if_changed(Path("build/toolpath"), str(Path(tools["rxvm"]).parent) + "/")
    write_if_changed(Path("build/pythonpath"), tools["python3"] + "\n")
    write_if_changed(Path("build/projectpath"), str(Path.cwd()))


def native():
    compiler, directory = json.loads(config.read_text())
    flags = []
    objects = [out / "keywords.o"]
    deps = []
    if directory:
        source = Path(directory)
        cmake = out / ("dslsh-" + hashlib.sha256(directory.encode()).hexdigest()[:12])
        flags = ["-DHAVE_DSLSH", "-DNEPM_RXC=" + json.dumps(compiler)]
        subprocess.run(["cmake", "-S", source, "-B", cmake, "-G", "Ninja",
                        "-DDSLSH_BUILD_TESTS=OFF", "-DDSLSH_INSTALL=OFF",
                        "-DCMAKE_BUILD_TYPE=Release"], check=True)
        subprocess.run(["cmake", "--build", cmake, "--target", "dslsyntax_editor",
                        "--parallel", "4"], check=True)
        subprocess.run(["/usr/bin/clang", "-O2", "-Wall", "-isystem", source,
                        "-c", "dsl.c", "-o", out / "dsl.o"], check=True)
        objects += [out / "dsl.o", cmake / "libdslsyntax_editor.a"]
        deps = [source / "CMakeLists.txt", *source.glob("*.[ch]")]
    subprocess.run(["/usr/bin/clang++", "-std=c++17", "-Wall", "-O2", *flags,
                    "-c", "keywords.cpp", "-o", objects[0]], check=True)
    archive = out / "syntax.a"
    subprocess.run(["/usr/bin/libtool", "-static", "-o", archive, *objects], check=True)
    inputs = " ".join(str(p).replace(" ", "\\ ") for p in deps)
    (out / "syntax.a.d").write_text(f"{archive}: {inputs}\n")


if __name__ == "__main__":
    native() if sys.argv[1:] == ["native"] else configure()
