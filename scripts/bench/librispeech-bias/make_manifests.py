#!/usr/bin/env python3
"""Write manifests/<split>.n<N>.jsonl from the fbai lists in lists/.

N=0 uses the N=100 list for ids and references, with an empty term list.
Splits or list sizes whose .tsv is missing are skipped.
"""
import json, os
H = os.path.dirname(os.path.abspath(__file__))
os.makedirs(os.path.join(H, "manifests"), exist_ok=True)
for split in ["test-clean", "test-other", "dev-clean", "dev-other"]:
    for n in [0, 100, 500, 1000]:
        src = os.path.join(H, "lists", f"{split}.biasing_{100 if n == 0 else n}.tsv")
        if not os.path.exists(src):
            continue
        dst = os.path.join(H, "manifests", f"{split}.n{n}.jsonl")
        with open(src, encoding="utf-8") as f, open(dst, "w", encoding="utf-8") as o:
            for line in f:
                c = line.rstrip("\n").split("\t")
                o.write(json.dumps({"id": c[0], "dataset": "librispeech", "lang": "en",
                                    "wav": f"../wav/{split}/{c[0]}.wav", "ref": c[1],
                                    "terms": [] if n == 0 else json.loads(c[3])}, ensure_ascii=False) + "\n")
        print(dst)
