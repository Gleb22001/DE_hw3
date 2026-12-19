"""Генератор небольшого синтетического входа для ДЗ3 (формат строки = таблица "all").

Запуск из папки hw3:  python sample/make_sample.py
Результат: sample/df_sample.csv (детерминированный, seed=42, ~600 строк).
Данные выдуманные, персональных данных нет.
"""
from datetime import time
from pathlib import Path

import numpy as np
import pandas as pd

rng = np.random.default_rng(42)
N = 600

categories = ["travel", "grocery_pos", "misc_net", "shopping_net", "shopping_pos",
              "food_dining", "gas_transport", "misc_pos", "home", "entertainment",
              "kids_pets", "grocery_net", "personal_care", "health_fitness"]
cat_scale = dict(zip(categories, [110, 108, 95, 88, 78, 64, 63, 62, 60, 58, 55, 54, 54, 53]))

first = ["Anna", "Ivan", "Olga", "Petr", "Maria", "Sergey", "Elena", "Dmitry", "Nina", "Pavel"]
last = ["Ivanov", "Petrov", "Sidorov", "Smirnov", "Volkov", "Orlov", "Egorov", "Popov", "Lebedev", "Kozlov"]
jobs = ["Engineer", "Teacher", "Nurse", "Accountant", "Designer", "Driver", "Analyst", "Chef"]
cities = [("Springfield", "IL", 116250), ("Riverton", "WY", 10995), ("Fairview", "TX", 7840),
          ("Madison", "WI", 269840), ("Clinton", "MS", 25216), ("Salem", "OR", 175535),
          ("Georgetown", "KY", 34000), ("Franklin", "TN", 83454)]
streets = ["12 Oak St", "7 Pine Ave", "99 Maple Rd", "5 Cedar Ln", "301 Elm Dr", "48 Lake Blvd"]

# 30 владельцев карт, у каждого одна карта
holders = []
for i in range(30):
    c = cities[i % len(cities)]
    holders.append(dict(
        cc_num=str(4000000000000000 + i * 7919),
        first=first[i % 10], last=last[(i * 3) % 10], gender="M" if i % 2 else "F",
        street=streets[i % len(streets)], city=c[0], state=c[1], zip=10000 + i * 37,
        lat=round(30 + rng.random() * 15, 4), long=round(-120 + rng.random() * 40, 4),
        city_pop=c[2], job=jobs[i % len(jobs)],
        dob=f"{1950 + (i * 2) % 45}-{1 + i % 12:02d}-{1 + (i * 3) % 28:02d}",
    ))

merchants = [f"fraud_Shop{i:02d} {rng.choice(['Group','LLC','Inc'])}" for i in range(40)]

rows = []
ts = pd.to_datetime("2020-01-01") + pd.to_timedelta(rng.integers(0, 182 * 24 * 3600, N), unit="s")
for k in range(N):
    h = holders[int(rng.integers(0, len(holders)))]
    cat = categories[int(rng.integers(0, len(categories)))]
    t = ts[k]
    amt = round(float(rng.lognormal(mean=np.log(cat_scale[cat] * 0.55), sigma=0.9)), 2) + 0.01
    rows.append(dict(
        cc_num=h["cc_num"], merchant=merchants[int(rng.integers(0, len(merchants)))],
        category=cat, amt=amt, first=h["first"], last=h["last"], gender=h["gender"],
        street=h["street"], city=h["city"], state=h["state"], zip=h["zip"],
        lat=h["lat"], long=h["long"], city_pop=h["city_pop"], job=h["job"], dob=h["dob"],
        trans_num=rng.bytes(16).hex(), unix_time=int(t.timestamp()),
        merch_lat=round(h["lat"] + rng.normal(0, 0.5), 6),
        merch_long=round(h["long"] + rng.normal(0, 0.5), 6),
        is_fraud=int(rng.random() < 0.03), merch_zipcode=float(10000 + int(rng.integers(0, 900))),
        age=2026 - int(h["dob"][:4]),
        trans_year=t.year, trans_month=t.month, trans_day=t.day, trans_time=t.time(),
    ))

df = pd.DataFrame(rows)


def part_day(x: time) -> str:  # те же границы, что в notebooks/etl.ipynb
    if time(6) <= x <= time(12):
        return "morning"
    if time(12) < x <= time(18):
        return "midday"
    if time(18) < x <= time(23, 59, 59):
        return "evening"
    return "night"


df["part_day"] = df["trans_time"].map(part_day)
out = Path(__file__).with_name("df_sample.csv")
df.to_csv(out, index=False)
print(f"{out}: {len(df)} строк, {df.trans_num.nunique()} уникальных trans_num")
