#!/usr/bin/env python3
"""Score an Ionian Flow run on the LibriSpeech biasing benchmark.

python3 -I score_run.py --split test-clean --n 100 --hyp out.jsonl [--label X]
Input JSONL: {"id":..., "text":...} per line (extra fields ignored).
Writes <hyp>.tsv next to the hyp file, runs the unmodified fbai score.py, appends to results.md.
N=0 is scored against the N=100 list (B-WER on the rare words; the list only defines which words count).
"""
import argparse, json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SCORE_PY = os.path.join(HERE, "src/fbai-speech/is21_deep_bias/score.py")

# ---- number words (built-in converter, deliberately no num2words: output must not
# depend on which machine has the package installed) ----
ONES = ("zero one two three four five six seven eight nine ten eleven twelve thirteen "
        "fourteen fifteen sixteen seventeen eighteen nineteen").split()
TENS = "_ _ twenty thirty forty fifty sixty seventy eighty ninety".split()
SCALES = [(10**12, "trillion"), (10**9, "billion"), (10**6, "million"), (10**3, "thousand")]
ORD_IRREG = {"one": "first", "two": "second", "three": "third", "five": "fifth", "eight": "eighth",
             "nine": "ninth", "twelve": "twelfth"}


def _below_1000(n):
    out = []
    if n >= 100:
        out += [ONES[n // 100], "hundred"]
        n %= 100
        if n == 0:
            return out
    if n < 20:
        out.append(ONES[n])
    else:
        out.append(TENS[n // 10])
        if n % 10:
            out.append(ONES[n % 10])
    return out


def int_to_words(n):
    if n == 0:
        return ["zero"]
    out = []
    for val, name in SCALES:
        if n >= val:
            out += _below_1000(n // val) + [name]
            n %= val
    if n:
        out += _below_1000(n)
    return out


def year_to_words(n):
    """1100-1999 and 2010-2099 read as pairs (nineteen ninety nine); else cardinal."""
    if 1100 <= n <= 1999 or 2010 <= n <= 2099:
        a, b = divmod(n, 100)
        if b == 0:
            return int_to_words(a) + ["hundred"]
        return int_to_words(a) + (["oh"] + int_to_words(b) if b < 10 else int_to_words(b))
    return int_to_words(n)


def ordinal_words(n):
    w = int_to_words(n)
    last = w[-1]
    if last in ORD_IRREG:
        w[-1] = ORD_IRREG[last]
    elif last.endswith("y"):
        w[-1] = last[:-1] + "ieth"
    else:
        w[-1] = last + "th"
    return w


def _num_sub(m):
    s = m.group(0)
    return " " + " ".join(_convert_num(s)) + " "


def _convert_num(s):
    s = s.replace(",", "")
    if "." in s:
        a, b = s.split(".", 1)
        return int_to_words(int(a or 0)) + ["point"] + [ONES[int(d)] for d in b]
    return int_to_words(int(s))


def normalize(text):
    t = text.replace("’", "'").replace("‘", "'").replace("–", " ").replace("—", " ")
    # currency: $5 / $5.50 -> "5 dollars" (cents ignored beyond decimal reading)
    t = re.sub(r"\$\s?(\d[\d,]*(?:\.\d+)?)", lambda m: m.group(1) + " dollars", t)
    t = re.sub(r"€\s?(\d[\d,]*(?:\.\d+)?)", lambda m: m.group(1) + " euros", t)
    t = re.sub(r"£\s?(\d[\d,]*(?:\.\d+)?)", lambda m: m.group(1) + " pounds", t)
    t = t.replace("%", " percent ").replace("&", " and ")
    t = t.lower()
    # titles (LibriSpeech spells them out)
    for abbr, full in (("mr", "mister"), ("mrs", "missus"), ("dr", "doctor")):
        t = re.sub(rf"\b{abbr}\.?(?=\s)", full, t)
    # ordinals 1st 2nd 3rd 4th
    t = re.sub(r"\b(\d[\d,]*)(?:st|nd|rd|th)\b", lambda m: " " + " ".join(ordinal_words(int(m.group(1).replace(",", "")))) + " ", t)
    # years: standalone 4-digit
    t = re.sub(r"(?<![\d.])(?<!\d,)(1[1-9]\d\d|20[1-9]\d)(?!\d|,\d|\.\d)", lambda m: " " + " ".join(year_to_words(int(m.group(1)))) + " ", t)
    # remaining numbers (thousands separators, decimals)
    t = re.sub(r"\d{1,3}(?:,\d{3})+(?:\.\d+)?|\d+(?:\.\d+)?", _num_sub, t)
    # hyphens and everything else except letters/apostrophes -> space
    t = re.sub(r"[^a-z' ]", " ", t)
    # keep only in-word apostrophes
    t = re.sub(r"(?<![a-z])'|'(?![a-z])", " ", t)
    return re.sub(r"\s+", " ", t).strip()


def parse_result(out):
    res = {}
    for line in out.splitlines():
        m = re.match(r"(U-WER|B-WER|WER): error_rate=([\d.]+)", line)
        if m:
            res[m.group(1)] = float(m.group(2))
    return res


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--split", required=True, choices=["test-clean", "test-other", "dev-clean", "dev-other"])
    ap.add_argument("--n", type=int, required=True, choices=[0, 100, 500, 1000])
    ap.add_argument("--hyp", required=True)
    ap.add_argument("--label", default="")
    ap.add_argument("--no-normalize", action="store_true", help="skip normalization (self-check of already-normalized hyps)")
    a = ap.parse_args()
    a.hyp = os.path.abspath(a.hyp)  # score.py runs with cwd=/, so relative paths break

    hyps = {}
    with open(a.hyp, encoding="utf-8") as fh:
        for line in fh:
            line = line.strip()
            if line:
                d = json.loads(line)
                hyps[str(d["id"])] = str(d.get("text", "")) if a.no_normalize else normalize(str(d.get("text", "")))
    tsv = os.path.splitext(a.hyp)[0] + ".tsv"
    with open(tsv, "w", encoding="utf-8") as fh:
        for uid, txt in hyps.items():
            fh.write(f"{uid}\t{txt}\n")

    list_n = 100 if a.n == 0 else a.n
    refs = os.path.join(HERE, "lists", f"{a.split}.biasing_{list_n}.tsv")
    p = subprocess.run([sys.executable, "-I", SCORE_PY, "--refs", refs, "--hyps", tsv],
                       capture_output=True, text=True, cwd="/")
    if p.returncode != 0:
        sys.exit(p.stderr)
    print(p.stdout, end="")
    r = parse_result(p.stdout)
    m = re.search(r"Loaded (\d+) reference", p.stderr)
    nutt = len(hyps)
    row = f"| {a.label} | {a.split} | {a.n} | {r['WER']:.2f} | {r['U-WER']:.2f} | {r['B-WER']:.2f} | {nutt} |\n"
    rp = os.path.join(HERE, "results.md")
    new = not os.path.exists(rp)
    with open(rp, "a", encoding="utf-8") as fh:
        if new:
            fh.write("| label | split | N | WER | U-WER | B-WER | utts |\n|---|---|---|---|---|---|---|\n")
        fh.write(row)
    print(row, end="")


if __name__ == "__main__":
    main()
