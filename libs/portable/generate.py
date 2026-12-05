#!/usr/bin/env python3

import os
import optparse
import subprocess
from hashlib import md5
import brotli
import datetime
from concurrent.futures import ProcessPoolExecutor

# 4GB maximum
length_count = 4
# encoding
encoding = 'utf-8'

# output: {path: (compressed_data, file_md5)}


def normalize(path: str) -> str:
    path = path.replace('\\', '/')
    while path.startswith('./'):
        path = path[2:]
    return path.lower()


# SKY: every file is compressed in its own process (all cores instead of one), and with SKY_BROTLI_CACHE set
# the result is kept there by md5 + level, so the second pack of the same files (the Store exe) is instant.
# The output is byte for byte the same as before: same order, same brotli settings.
def _compress(job):
    full_path, level, cache_dir = job
    with open(full_path, "rb") as f:
        content = f.read()
    md5_code = md5(content).hexdigest()
    cached = os.path.join(cache_dir, f"{md5_code}-{level}.br") if cache_dir else None
    if cached and os.path.isfile(cached):
        with open(cached, "rb") as f:
            return f.read(), md5_code.encode(encoding=encoding)
    content_compressed = brotli.compress(content, quality=level)
    if cached:
        tmp = f"{cached}.{os.getpid()}.tmp"
        with open(tmp, "wb") as f:
            f.write(content_compressed)
        os.replace(tmp, cached)
    return content_compressed, md5_code.encode(encoding=encoding)


def generate_md5_table(folder: str, level, exclude: str = None) -> dict:
    res: dict = dict()
    skip = normalize(exclude) if exclude else None
    excluded = False
    cache_dir = os.environ.get("SKY_BROTLI_CACHE") or None
    if cache_dir:
        os.makedirs(cache_dir, exist_ok=True)
    # os.curdir is the literal ".", so restoring it left us inside `folder`.
    curdir = os.getcwd()
    os.chdir(folder)
    try:
        paths = []
        for root, _, files in os.walk('.'):
            # remove ./
            for f in files:
                full_path = os.path.join(root, f)
                if skip and normalize(full_path) == skip:
                    print(f"Excluding {full_path}...")
                    excluded = True
                    continue
                print(f"Processing {full_path}...")
                paths.append(full_path)
        with ProcessPoolExecutor() as pool:
            done = pool.map(_compress, [(p, level, cache_dir) for p in paths])
            for full_path, item in zip(paths, done):
                res[full_path] = item
    finally:
        os.chdir(curdir)
    if skip and not excluded:
        raise ValueError(f"excluded file was not found in {folder}: {exclude}")
    return res


def write_package_metadata(md5_table: dict, output_folder: str, exe: str):
    write_blob(md5_table, os.path.join(output_folder, "data.bin"), exe)


def write_blob(md5_table: dict, output_path: str, exe: str):
    with open(output_path, "wb") as f:
        f.write("rustdesk".encode(encoding=encoding))
        for path in md5_table.keys():
            (compressed_data, md5_code) = md5_table[path]
            data_length = len(compressed_data)
            path = path.encode(encoding=encoding)
            # path length & path
            f.write((len(path)).to_bytes(length=length_count, byteorder='big'))
            f.write(path)
            # data length & compressed data
            f.write(data_length.to_bytes(
                length=length_count, byteorder='big'))
            f.write(compressed_data)
            # md5 code
            f.write(md5_code)
        # end
        f.write("rustdesk".encode(encoding=encoding))
        # executable
        f.write(exe.encode(encoding='utf-8'))
    print(f"Metadata has been written to {output_path}")

def write_app_metadata(output_folder: str):
    output_path = os.path.join(output_folder, "app_metadata.toml")
    with open(output_path, "w") as f:
        f.write(f"timestamp = {int(datetime.datetime.now().timestamp() * 1000)}\n")
    print(f"App metadata has been written to {output_path}")

def build_portable(output_folder: str, target: str):
    current_dir = os.getcwd()
    try:
        os.chdir(output_folder)
        cmd = ["cargo", "build", "--locked", "--release"]
        if target:
            cmd.extend(["--target", target])
        subprocess.run(cmd, check=True)
    finally:
        os.chdir(current_dir)

# Linux: python3 generate.py -f ../rustdesk-portable-packer/test -o . -e ./test/main.py
# Windows: python3 .\generate.py -f ..\rustdesk\flutter\build\windows\runner\Debug\ -o . -e ..\rustdesk\flutter\build\windows\runner\Debug\rustdesk.exe


if __name__ == '__main__':
    parser = optparse.OptionParser()
    parser.add_option("-f", "--folder", dest="folder",
                      help="folder to compress")
    parser.add_option("-o", "--output", dest="output_folder",
                      help="the root of portable packer project, default is './'")
    parser.add_option("-e", "--executable", dest="executable",
                      help="specify startup file in --folder, default is rustdesk.exe")
    parser.add_option("-t", "--target", dest="target",
                      help="the target used by cargo")
    parser.add_option("-l", "--level", dest="level", type="int",
                      help="compression level, default is 11, highest", default=11)
    parser.add_option("--package", dest="package",
                      help="write the per-customer blob to this path instead of "
                           "data.bin, and skip the cargo build. Injected into the "
                           "template's RDPKG resource so customizing needs no rebuild")
    parser.add_option("--exclude-exe", dest="exclude_exe", action="store_true",
                      default=False,
                      help="omit the executable from the blob, for a template whose "
                           "executable ships in the package instead")
    (options, args) = parser.parse_args()
    folder = options.folder or './rustdesk'
    output_folder = os.path.abspath(options.output_folder or './')

    if not options.executable:
        options.executable = 'rustdesk.exe'
    if not options.executable.startswith(folder):
        options.executable = folder + '/' + options.executable
    # Note: the simple check `options.executable.startswith(folder)` is incorrect.
    # `python generate.py -f rustdesk -e rustdesk.exe` or `python generate.py -f rustdesk`
    # will result the print "Executable path: ..exe".
    # So we need to check if the executable is in the folder, and if so, concat again.
    if os.path.exists(os.path.join(folder, options.executable)):
        options.executable = os.path.join(folder, options.executable)
    folder_path = os.path.abspath(folder)
    exe: str = os.path.abspath(options.executable)
    try:
        in_source_folder = os.path.commonpath([folder_path, exe]) == folder_path
    except ValueError:
        in_source_folder = False
    if not in_source_folder:
        print("The executable must locate in source folder")
        exit(-1)
    exe = '.' + exe[len(folder_path):]
    print("Executable path: " + exe)
    print("Compression level: " + str(options.level))
    md5_table = generate_md5_table(
        folder, options.level, exe if options.exclude_exe else None)
    if options.package:
        write_blob(md5_table, os.path.abspath(options.package), exe)
    else:
        write_package_metadata(md5_table, output_folder, exe)
        write_app_metadata(output_folder)
        build_portable(output_folder, options.target)
