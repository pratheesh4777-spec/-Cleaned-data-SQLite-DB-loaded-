import pandas as pd

# 1. Load the data
df = pd.read_csv('nav_history.csv')

# 2. Parse dates to datetime format
df['date'] = pd.to_datetime(df['date'])

# 3. Validate NAV > 0 (remove zero or negative values)
df = df[df['nav'] > 0]

# 4. Remove duplicate entries for the same amfi_code and date
df = df.drop_duplicates(subset=['amfi_code', 'date'])

# 5. Forward-fill missing dates (weekends/holidays) per amfi_code
def fill_missing_dates(group):
    # Set date as index to allow time-series reindexing
    group = group.set_index('date')
    # Create a continuous daily date range from minimum to maximum date for this specific fund
    full_range = pd.date_range(start=group.index.min(), end=group.index.max(), freq='D')
    # Reindex to insert missing dates, forward fill the NAV values, and restore the columns
    return group.reindex(full_range).ffill().reset_index().rename(columns={'index': 'date'})

# Apply the filling function to each AMFI code group independently
df_cleaned = df.groupby('amfi_code', include_groups=False).apply(fill_missing_dates).reset_index()

# 6. Final sort by amfi_code and date
df_cleaned = df_cleaned.sort_values(by=['amfi_code', 'date']).reset_index(drop=True)

# 7. Save the cleaned dataset
df_cleaned.to_csv('nav_history_cleaned.csv', index=False)
print("Data cleaning complete. Saved to 'nav_history_cleaned.csv'.")
