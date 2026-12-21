#!/usr/bin/env -S uv run --script
# /// script
# requires-python = "==3.12.*"
# dependencies = [
#   "coremltools==9.0",
#   "numpy==2.5.5",
#   "onnx==1.24.0",
#   "onnx2torch==1.5.15",
#   "onnxruntime==1.32.0",
#   "pillow==12.1.0",
#   "torch==2.15.0",
# ]
# ///
import hashlib
import re
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

import coremltools as ct
import numpy as np
import onnx
import onnxruntime as ort
import torch
from onnx2torch import convert
from PIL import Image

SOURCE_URL = "https://huggingface.co/opencv/face_recognition_sface/resolve/main/face_recognition_sface_2021dec.onnx"
SOURCE_SHA256 = "0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79"
MIN_COSINE = 0.999

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "dist" / "FaceModel.mlpackage.zip"
STORE = ROOT / "Sources" / "Stillhands" / "FaceModelStore.swift"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def cosine(a: np.ndarray, b: np.ndarray) -> float:
    a, b = a.ravel(), b.ravel()
    return float(a @ b / (np.linalg.norm(a) * np.linalg.norm(b)))


def download(target: Path) -> None:
    urllib.request.urlretrieve(SOURCE_URL, target)
    if sha256(target) != SOURCE_SHA256:
        sys.exit(f"error: {target.name} does not match the expected SHA-256")


def convert_model(source: Path) -> ct.models.MLModel:
    traced = torch.jit.trace(convert(onnx.load(source)).eval(), torch.rand(1, 3, 112, 112) * 255)
    model = ct.convert(
        traced,
        inputs=[ct.ImageType(name="face", shape=(1, 3, 112, 112), color_layout=ct.colorlayout.RGB, scale=1.0)],
        outputs=[ct.TensorType(name="embedding")],
        minimum_deployment_target=ct.target.macOS13,
        compute_precision=ct.precision.FLOAT16,
    )
    model.author = "SFace by Yaoyao Zhong, from OpenCV Zoo; converted to Core ML for Stillhands"
    model.license = "Apache-2.0"
    model.short_description = "Aligned 112x112 RGB face to a 128-value face embedding"
    model.input_description["face"] = "Face aligned to the SFace five-point template, RGB, 0 to 255"
    model.output_description["embedding"] = "128-value embedding, compare with cosine similarity"
    return model


def check(source: Path, model: ct.models.MLModel) -> float:
    pixels = np.random.default_rng(0).integers(0, 256, size=(112, 112, 3), dtype=np.uint8)
    session = ort.InferenceSession(source)
    expected = session.run(None, {session.get_inputs()[0].name: pixels.transpose(2, 0, 1)[None].astype(np.float32)})[0]
    actual = model.predict({"face": Image.fromarray(pixels, "RGB")})["embedding"]
    return cosine(expected, actual)


def pinned_sha256() -> str | None:
    match = re.search(r'sha256 = "([0-9a-f]{64})"', STORE.read_text()) if STORE.exists() else None
    return match.group(1) if match else None


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        source = work / "sface.onnx"
        download(source)
        model = convert_model(source)
        similarity = check(source, model)
        if similarity < MIN_COSINE:
            sys.exit(f"error: Core ML output differs from ONNX (cosine {similarity:.6f} < {MIN_COSINE})")
        package = work / "FaceModel.mlpackage"
        model.save(str(package))
        OUTPUT.parent.mkdir(exist_ok=True)
        OUTPUT.unlink(missing_ok=True)
        subprocess.run(["ditto", "-c", "-k", "--keepParent", str(package), str(OUTPUT)], check=True)

    digest = sha256(OUTPUT)
    print(f"cosine vs ONNX: {similarity:.6f}")
    print(f"wrote {OUTPUT.relative_to(ROOT)} ({OUTPUT.stat().st_size:,} bytes)")
    print(f"sha256 {digest}")
    if pinned_sha256() == digest:
        print("matches FaceModelStore.sha256")
    else:
        print("note: set FaceModelStore.sha256 to this value, then upload this exact file")


if __name__ == "__main__":
    main()
