import pandas as pd

SEED = 42
TRAIN_CAP = 4000
EVAL_CAP = 600
JOINED_PER_CLASS = 800

GO_MAP = {
    "joy": "Excited", "excitement": "Excited", "amusement": "Excited",
    "optimism": "Excited", "admiration": "Excited", "pride": "Excited",
    "surprise": "Excited",
    "love": "Love", "caring": "Love", "gratitude": "Love", "desire": "Love",
    "relief": "Calm", "neutral": "Calm",
    "sadness": "Sad", "grief": "Sad", "disappointment": "Sad", "remorse": "Sad",
    "anger": "Angry", "annoyance": "Angry", "disgust": "Angry",
    "disapproval": "Angry",
    "fear": "Anxious", "nervousness": "Anxious", "embarrassment": "Anxious",
}

EMOTION_MAP = {
    "joy": "Excited", "surprise": "Excited", "love": "Love",
    "sadness": "Sad", "anger": "Angry", "fear": "Anxious",
}

SPLITS = {"train": "train", "val": "validation", "test": "test"}


def load(split):
    go = pd.read_json(f"data/go_{split}.jsonl", lines=True)
    go = go[go["labels"].str.len() == 1]
    go = pd.DataFrame({
        "text": go["text"],
        "label": go["labels"].str[0].map(GO_MAP),
        "source": go["labels"].str[0],
    })
    em = pd.read_csv(f"data/emotion_{split}.csv")
    em = pd.DataFrame({
        "text": em["text"],
        "label": em["label"].map(EMOTION_MAP),
        "source": "dair_" + em["label"],
    })
    df = pd.concat([go, em]).dropna(subset=["label"])
    df["text"] = df["text"].str.strip()
    return df.drop_duplicates("text")


def cap(df, n):
    # keep every relief row; neutral and the rest fill up to the cap
    parts = []
    for label, g in df.groupby("label"):
        keep = g[g["source"] == "relief"]
        rest = g[g["source"] != "relief"].sample(
            n=min(len(g[g["source"] != "relief"]), max(n - len(keep), 0)),
            random_state=SEED,
        )
        parts.append(pd.concat([keep, rest]))
    return pd.concat(parts)


def joined(df):
    # diary entries are longer than comments: join 2-4 same-mood texts
    rows = []
    for label, g in df.groupby("label"):
        pool = g["text"].tolist()
        s = pd.Series(pool).sample(frac=1, random_state=SEED).tolist()
        rng = pd.Series(range(JOINED_PER_CLASS))
        for i in rng:
            k = 2 + i % 3
            picks = pd.Series(pool).sample(k, random_state=SEED + i).tolist()
            rows.append({"text": " ".join(picks), "label": label})
    return pd.DataFrame(rows)


data = {name: load(split) for name, split in SPLITS.items()}

# no text may appear in more than one split
seen = set()
for name in ["test", "val", "train"]:
    data[name] = data[name][~data[name]["text"].isin(seen)]
    seen |= set(data[name]["text"])

train = cap(data["train"], TRAIN_CAP)
train = pd.concat([train[["text", "label"]], joined(train)])
val = cap(data["val"], EVAL_CAP)[["text", "label"]]
test = cap(data["test"], EVAL_CAP)[["text", "label"]]

for name, df in [("train", train), ("val", val), ("test", test)]:
    df = df.sample(frac=1, random_state=SEED)
    df.to_csv(f"{name}.csv", index=False)
    print(name, len(df))
    print(df["label"].value_counts().to_string(), "\n")
