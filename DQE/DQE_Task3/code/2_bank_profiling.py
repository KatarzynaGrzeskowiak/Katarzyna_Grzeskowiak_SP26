"""
Step 2: Data profiling of bank.csv using ydata-profiling.
pip install ydata-profiling
"""
import pandas as pd
from ydata_profiling import ProfileReport

df = pd.read_csv("./data/bank.csv")
profile = ProfileReport(df, title="Bank Dataset Profiling Report")
profile.to_file("bank_profiling_report.html")
