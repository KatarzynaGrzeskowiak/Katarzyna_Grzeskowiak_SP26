"""
Step 1: Convert car_prices.parquet to car_prices.csv and compare file sizes.
"""

import os

import pandas as pd

parquet_path = "./data/car_prices.parquet"
csv_path = "./data/car_prices.csv"

df = pd.read_parquet(parquet_path)
df.to_csv(csv_path, index=False)

parquet_size = os.path.getsize(parquet_path)
csv_size = os.path.getsize(csv_path)

print(f"Parquet size: {parquet_size:,} bytes ({parquet_size/1024/1024:.2f} MB)")
print(f"CSV size:     {csv_size:,} bytes ({csv_size/1024/1024:.2f} MB)")
print(f"CSV is {csv_size/parquet_size:.2f}x larger than Parquet")
