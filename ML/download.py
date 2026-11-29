from datasets import load_dataset
import os

os.makedirs("data", exist_ok=True)

go = load_dataset("google-research-datasets/go_emotions", "simplified")
names = go["train"].features["labels"].feature.names
for split in go:
    df = go[split].to_pandas()
    df["labels"] = df["labels"].apply(lambda ids: [names[i] for i in ids])
    df[["text", "labels"]].to_json(f"data/go_{split}.jsonl", orient="records", lines=True)
    print("go", split, len(df))

em = load_dataset("dair-ai/emotion", "split")
names = em["train"].features["label"].names
for split in em:
    df = em[split].to_pandas()
    df["label"] = df["label"].apply(lambda i: names[i])
    df.to_csv(f"data/emotion_{split}.csv", index=False)
    print("emotion", split, len(df))
