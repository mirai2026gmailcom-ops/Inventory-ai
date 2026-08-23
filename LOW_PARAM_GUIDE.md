# LOW_PARAM_GUIDE.md

Cheat sheet for getting reliable analysis out of a **low‑parameter LLM**
(≤ 3B params, e.g. TinyLlama 1.1B, Qwen2.5‑1.5B, Phi‑2, Gemma‑2B, Llama‑3.2‑3B).

A 30‑row CSV is the maximum complexity a 1‑2B model handles cleanly. Larger
data → either (a) feed the model a pre‑computed summary, or (b) use a 7‑13B
model. Below are the formulas, the short prompts, and the rules of thumb.

---

## 1. What a low‑param model can / cannot do

| Task                                | Tiny (1‑2B) | Small (3‑7B) |
|-------------------------------------|:-----------:|:------------:|
| Describe a pattern in plain words   | ✅          | ✅           |
| Compute mean / median of 5 numbers  | ⚠️ (drifts) | ✅           |
| Compute Pearson correlation by hand | ❌          | ⚠️           |
| Predict 7 future rows from a CSV    | ❌          | ⚠️           |
| Read pre‑computed numbers and write a paragraph | ✅ | ✅ |
| Distinguish correlation vs causation | ⚠️ | ✅ |
| Avoid hallucinating numbers         | ❌ (often)  | ⚠️           |

**Key rule:** Never ask a tiny model to *compute*. Always give it the
numbers and ask it to *narrate*.

---

## 2. The golden workflow (4 steps)

1. **Compute the numbers yourself** (Python, Excel, or a calculator).
2. **Paste the numbers as a small table** into the prompt.
3. **Ask the LLM to describe, not calculate.**
4. **Verify the LLM's words** against the numbers you computed.

---

## 3. Formulas (one line each)

All of these are O(n) and run in < 1 second on any CSV ≤ 100k rows.

| Concept | Formula | Python one‑liner |
|---------|---------|------------------|
| Mean | Σxᵢ / n | `df[col].mean()` |
| Grouped mean | mean per group | `df.groupby(g)[col].mean()` |
| Lift % | (weekend_avg / weekday_avg − 1) × 100 | `(wa/da - 1)*100` |
| Pearson r | cov(x,y) / (σₓ σᵧ) | `df[x].corr(df[y])` |
| Marginal effect (slope) | dy/dx from linear fit | `np.polyfit(x, y, 1)[0]` |
| R² | 1 − SS_res/SS_tot | `model.score(X, y)` |
| Diminishing returns | slope above $150 vs slope ≤ $150 | `np.polyfit` on each subset |

---

## 4. Standard CSV analysis pattern (paste‑ready)

For **any** sales‑shaped CSV with these columns:
`date, weekday, ads_spend, is_holiday, is_weekend, units_sold`

### 4.1 Compute the numbers (run this first)

```python
import pandas as pd, numpy as np
from sklearn.ensemble import RandomForestRegressor

df = pd.read_csv("FILE.csv", parse_dates=["date"])
if "is_weekend" not in df.columns:
    df["is_weekend"] = df["weekday"].isin(["Saturday","Sunday"]).astype(int)

weekday_avg = df.loc[df.is_weekend==0,"units_sold"].mean()
weekend_avg = df.loc[df.is_weekend==1,"units_sold"].mean()
wm = df.loc[df.is_weekend==0].groupby("weekday")["units_sold"].mean()
corr = df["ads_spend"].corr(df["units_sold"])
slope = np.polyfit(df["ads_spend"], df["units_sold"], 1)[0]

# Train a tiny model for R²
X = df[["ads_spend","is_holiday","is_weekend"]]
y = df["units_sold"]
model = RandomForestRegressor(n_estimators=20, max_depth=6, random_state=42, n_jobs=-1).fit(X, y)
r2 = model.score(X, y)

# Forecast next 7 days
future = pd.date_range(df["date"].max()+pd.Timedelta(days=1), periods=7, freq="D")
rows = []
for d in future:
    wk = d.day_name()
    we = int(wk in ("Saturday","Sunday"))
    rows.append({"date":d.date(),"weekday":wk,"ads_spend":165 if we else 130,"is_holiday":we,"is_weekend":we})
fd = pd.DataFrame(rows)
fd["predicted_units"] = model.predict(fd[X.columns]).round(1)

# Print a 12-number scorecard you can paste
print(f"weekday_avg={weekday_avg:.2f}")
print(f"weekend_avg={weekend_avg:.2f}")
print(f"weekend_lift={(weekend_avg/weekday_avg-1)*100:.1f}%")
print(f"best_weekday={wm.idxmax()}({wm.max():.2f})")
print(f"worst_weekday={wm.idxmin()}({wm.min():.2f})")
print(f"corr={corr:.3f}")
print(f"marginal_per_100={slope*100:.2f}")
print(f"r2={r2:.4f}")
print(fd[["date","ads_spend","is_holiday","predicted_units"]].to_string(index=False))
```

That script prints ~15 lines you can paste into the prompt below.

### 4.2 The prompt (paste into any tiny model)

```
You are a precise data analyst. Use ONLY the numbers below — do not
recalculate, do not invent.

SCORECARD (already computed):
- weekday_avg      : 38.29
- weekend_avg      : 56.97
- weekend_lift     : +48.8%
- best_weekday     : Tuesday (38.38)
- worst_weekday    : Monday (38.22)
- corr_ads_sales   : 0.900
- marginal_per_100 : +37.43 units per $100 ads
- r2               : 0.9480
- forecast (7 rows):
  date       ads  holiday  predicted
  2051-05-19 130   0       39.5
  2051-05-20 165   1       57.9
  2051-05-21 165   1       57.9
  2051-05-22 130   0       39.5
  2051-05-23 130   0       39.5
  2051-05-24 130   0       39.5
  2051-05-25 130   0       39.5

TASK: write 4 short bullets summarising (a) weekend effect,
(b) ad-spend effect, (c) best/worst weekday, (d) 7-day outlook.

RULES:
- Use the exact numbers above.
- One sentence per bullet.
- No tables, no preamble.
```

For a 1‑2B model, **shorten** to:

```
Numbers:
weekday=38.29 weekend=56.97 lift=+48.8%
best=Tue worst=Mon corr=0.90 r2=0.95
forecast: 39.5,57.9,57.9,39.5,39.5,39.5,39.5

Reply with 3 bullets only:
1. Weekend effect (1 sentence)
2. Ad spend effect (1 sentence)
3. 7-day outlook (1 sentence)
```

---

## 5. Things that go wrong on tiny models (and the fix)

| Symptom                                | Likely cause                | Fix                                  |
|----------------------------------------|-----------------------------|--------------------------------------|
| Model invents a "0.42 correlation"     | It can't compute, so it guesses | Pre-compute, paste the number |
| Model says "the dataset shows…"        | It thinks it's a generic question | Force the question into the prompt |
| Output is 500+ words                   | No length cap                | Add "Reply in < 120 words" |
| Numbers are off by a factor of 10      | It mixed units (e.g. units vs hundreds) | Add "round to 2 dp; use the units shown" |
| Model rambles about methods it didn't use | Open-ended prompt | Use the rigid template above |
| Model refuses / says it can't analyse  | Safety filters                | Switch to a local model (Ollama) |

---

## 6. Model‑size recommendations

| CSV size   | Recommended model                     |
|------------|---------------------------------------|
| 30 rows    | Any tiny model (1‑2B is fine)         |
| 1k rows    | 3‑7B model **or** tiny + pre-computed |
| 10k rows   | 7B+ model **or** tiny + pre-computed  |
| 100k rows  | 13B+ model **or** tiny + pre-computed |

For anything > 1k rows, **always** pre-compute and paste the scorecard.

---

## 7. One‑command workflow

```bash
# 1. Compute the scorecard
python verify_universal.py --dataset medium > scorecard.txt

# 2. Paste scorecard.txt into the prompt above
# 3. Ask your local 30B model (or tiny model) to narrate
```

That's the full loop. Tiny model never sees raw data, only ~15 numbers,
so hallucination drops to almost zero.