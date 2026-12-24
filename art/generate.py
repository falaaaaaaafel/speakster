"""Makes the pictures in jobs.json with a local open model (FLUX.2 klein 4B, Apache-2.0).

Usage: generate.py <model folder> <output folder> jobs.json
Needs diffusers 0.43, torch and about 14 GB of memory; one to three minutes per picture without
a GPU. Text encoder first, then the image model, so both never sit in memory together. Encoded
prompts are kept in <output folder>/prompts, and finished pictures are skipped, so a run can stop.
"""

import gc
import hashlib
import json
import pathlib
import sys
import time

import torch
from diffusers import Flux2KleinPipeline
from PIL import Image

DTYPE = torch.bfloat16


def main() -> None:
    model, out = sys.argv[1], pathlib.Path(sys.argv[2])
    jobs = [j for j in json.loads(pathlib.Path(sys.argv[3]).read_text()) if not (out / j["file"]).exists()]
    (out / "prompts").mkdir(parents=True, exist_ok=True)
    for job in jobs:
        job["key"] = out / "prompts" / f"{hashlib.sha256(job['prompt'].encode()).hexdigest()[:24]}.pt"
    missing = [j for j in jobs if not j["key"].exists()]
    if missing:
        encoder = Flux2KleinPipeline.from_pretrained(model, transformer=None, vae=None, torch_dtype=DTYPE)
        with torch.inference_mode():
            for job in missing:
                torch.save(encoder.encode_prompt(prompt=job["prompt"], device="cpu")[0].clone(), job["key"])
        del encoder
        gc.collect()
        print(f"encoded {len(missing)} prompts", flush=True)
    painter = Flux2KleinPipeline.from_pretrained(model, text_encoder=None, torch_dtype=DTYPE)
    for job in jobs:
        began = time.time()
        # An expression is an edit of the first portrait, so the face stays the same.
        reference = [Image.open(out / r).convert("RGB") for r in job.get("ref", [])] or None
        with torch.inference_mode():
            result = painter(
                image=reference, prompt=None, prompt_embeds=torch.load(job["key"]), width=job["w"], height=job["h"],
                num_inference_steps=4, guidance_scale=1.0, generator=torch.Generator().manual_seed(job.get("seed", 7)),
            )
        result.images[0].save(out / job["file"])
        print(f"{job['file']} {time.time() - began:.0f}s", flush=True)


if __name__ == "__main__":
    main()
