# Vocabulary on a public benchmark

Does the vocabulary fix the words you give it, and does it break the others? I measured Flow on the standard public test for this question, scored with the benchmark's own unchanged scorer.

## Result

LibriSpeech test-clean, 2,620 utterances, Apple M5 Pro, December 2026.

| Vocabulary per utterance | WER, all words | U-WER, words not in the list | B-WER, words in the list |
|---|---|---|---|
| none | 2.02 % | 1.11 % | 9.41 % |
| 100 words | 1.48 % | 1.17 % | 4.01 % |
| 500 words | 1.62 % | 1.31 % | 4.18 % |

- Words in the list: errors fall from 9.41 % to 4.01 % with a 100-word list. That is 57 % fewer errors on exactly the words you listed.
- Words not in the list: 1.11 % becomes 1.17 %. The cost is small, and it grows with the list: 1.31 % at 500 words.
- All words: errors fall by a quarter, from 2.02 % to 1.48 %.

## What the benchmark is

The LibriSpeech biasing lists by Le et al., ["Contextualized Streaming End-to-End Speech Recognition with Trie-Based Deep Biasing and Shallow Fusion"](https://arxiv.org/abs/2104.02194) (Interspeech 2021), from [facebookresearch/fbai-speech](https://github.com/facebookresearch/fbai-speech/tree/main/is21_deep_bias). It is the usual public test for contextual biasing, and papers report on it.

- Every utterance gets its own list: its rare words (words outside the 5,000 most common), plus N rare words from other utterances as distractors. N is 100, 500, 1,000 or 2,000.
- B-WER is the error rate on words in the list. U-WER is the error rate on all other words. WER covers both.
- A list of 100 to 500 words is the size of a real Flow vocabulary.

## What ran

The same final pass the app runs when you release the key:
1. Parakeet Ultra, a post-training of NVIDIA's Parakeet TDT 0.6B v3, transcribes the utterance.
2. The CTC 110M model rescores the result against the utterance's list.
3. The common-word guard and the vocabulary normalizer run as in the app.

The only difference from the app: the terms come from the benchmark list, not from `Vocabulary.md`. "None" is the same pass with an empty list.

## Read it with care

- Parakeet was probably trained on LibriSpeech, so the absolute numbers are optimistic. The difference between "none" and a list is the fair part.
- These are read audiobooks, in English. Your voice, your microphone and German terms are not covered.
- Part of the remaining errors is a bug I found with this run: a listed possessive can come out doubled ("warrenton's's"). It happens 35 times at 100 words.
- Research systems report in the same range, for example 1.27 % WER and 3.67 % B-WER on test-clean in [arXiv 2411.06437](https://arxiv.org/abs/2411.06437). They use other base models, so this is a sanity check, not a ranking.

## Run it yourself

You need LibriSpeech test-clean ([openslr.org/12](https://www.openslr.org/12)), `ffmpeg`, Python 3 and Flow built from this repo. The scripts are in [scripts/bench/librispeech-bias/](../../scripts/bench/librispeech-bias/).

```sh
B=~/flow-bench                          # any folder
mkdir -p "$B" && cp scripts/bench/librispeech-bias/* "$B" && cd "$B"
# 1. audio: LibriSpeech flac in raw/test-clean/, converted to 16 kHz mono wav
./convert_wav.sh test-clean
# 2. lists: the benchmark repo goes in src/, its reference lists in lists/
git clone https://github.com/facebookresearch/fbai-speech src/fbai-speech
mkdir -p lists && cp src/fbai-speech/is21_deep_bias/ref/test-clean.biasing_*.tsv lists/
python3 make_manifests.py
# 3. run Flow's final pass, once per list size
IonianFlow --enginetest-dictation biaslist manifests/test-clean.n100.jsonl runs/n100
# 4. score with the benchmark's own score.py
python3 score_run.py --split test-clean --n 100 --hyp runs/n100/hyp-biaslist.jsonl
```

`score_run.py` lowercases Flow's text, writes numbers as words and strips punctuation, because the LibriSpeech references have no case, digits or punctuation. Then it calls `score.py` unchanged. A run without a list (`n0`) is scored against the 100-word list, so its B-WER counts the same words.
