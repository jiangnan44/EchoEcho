"""Prepare EchoEcho's pinned, local-only British voice before running ohpm install."""

import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ENTRY = ROOT / "entry"
CACHE = Path(os.environ.get("ECHO_VOICE_CACHE", ROOT / ".hvigor" / "voice-downloads"))
RELEASE = "https://github.com/k2-fsa/sherpa-onnx/releases/download"
HAR = "sherpa_onnx-v1.13.8.har"
MODEL = "vits-piper-en_GB-cori-medium-int8"
RAW = ENTRY / "src/main/resources/rawfile/cori"
LICENSES = {
    "ORT": ("https://raw.githubusercontent.com/microsoft/onnxruntime/v1.16.3/LICENSE",
            "2f07c72751aed99790b8a4869cf2311df85a860b22ded05fa22803587a48922c"),
    "piper-phonemize": ("https://raw.githubusercontent.com/csukuangfj/piper-phonemize/"
                        "f3ff95afc03640bc1399e113e83361192a2fafb4/LICENSE.md",
                        "13746d509d74e55ea2265fbef204bb7cdbf84a8315b0207e988326cb54387028"),
    "eSpeak-NG": ("https://raw.githubusercontent.com/csukuangfj/espeak-ng/"
                  "7251208ee427ef87e94f39d0e99b15d287224ed6/COPYING",
                  "8ceb4b9ee5adedde47b31e975c1d90c73ad27b6b165a1dcd80c7c545eb65b903")
}


def fetch(name, url, digest):
    CACHE.mkdir(parents=True, exist_ok=True)
    dest = CACHE / name
    if dest.exists() and hashlib.sha256(dest.read_bytes()).hexdigest() == digest:
        return dest
    with tempfile.TemporaryDirectory(dir=CACHE) as directory:
        pending = Path(directory) / name
        subprocess.run(["curl", "--fail", "--location", "--retry", "3", "--connect-timeout", "15",
                        "--max-time", "300", "--output", str(pending), url], check=True)
        if hashlib.sha256(pending.read_bytes()).hexdigest() != digest:
            raise ValueError(f"SHA-256 mismatch for {name}")
        pending.replace(dest)
    return dest


def main():
    engine = fetch(HAR, f"{RELEASE}/v1.13.8/{HAR}",
                   "3ac965bf79bef8dfa8858fdbe3794e78ec6c66e8668e489fde58e17fee29fc46")
    model = fetch(f"{MODEL}.tar.bz2", f"{RELEASE}/tts-models/{MODEL}.tar.bz2",
                  "169ca8aff3adb271f009a4924c99928a811dbf2b52eaca2dbb460e8c34478c93")
    licenses = {name: fetch(name + ".txt", *source) for name, source in LICENSES.items()}
    libs = ENTRY / "libs"
    libs.mkdir(exist_ok=True)
    shutil.copyfile(engine, libs / HAR)
    RAW.mkdir(parents=True, exist_ok=True)
    # Only the trained British model and its English phonemizer data are needed.
    files = ["en_GB-cori-medium.onnx", "tokens.txt", "MODEL_CARD"]
    files += ["espeak-ng-data/" + name for name in
              ("en_dict", "intonations", "phondata", "phonindex", "phontab", "lang/gmw/en")]
    with tarfile.open(model) as bundle:
        for name in files:
            target = RAW / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(bundle.extractfile(f"{MODEL}/{name}").read())
    with tarfile.open(engine) as bundle:
        (RAW / "sherpa-onnx.txt").write_bytes(bundle.extractfile("package/LICENSE").read())
    for name, source in licenses.items():
        shutil.copyfile(source, RAW / (name + ".txt"))
    print(f"Prepared {HAR} and {MODEL}")


if __name__ == "__main__":
    main()
