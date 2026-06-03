import pandas as pd
import numpy as np

# 1. Load the data
df = pd.read_csv('investor_transactions.csv')

# 2. Fix date formats (handles mixed formats, sets invalid dates to NaT)
df['transaction_date'] = pd.to_datetime(df['transaction_date'], errors='coerce')
df = df.dropna(subset=['transaction_date'])  # Drop rows with unparseable dates

# 3. Standardise transaction_type values
# Mapping string variations to strict standard categories: SIP, Lumpsum, or Redemption
type_mapping = {
    'sip': 'SIP', 'systematic investment plan': 'SIP',
    'lumpsum': 'Lumpsum', 'one-time': 'Lumpsum', 'purchase': 'Lumpsum',
    'redemption': 'Redemption', 'redeem': 'Redemption', 'sell': 'Redemption'
}
# Normalize strings (lowercase, stripped whitespace) before mapping
df['transaction_type'] = df['transaction_type'].astype(str).str.lower().str.strip()
df['transaction_type'] = df['transaction_type'].map(type_mapping).fillna('Other')

# 4. Validate amount > 0
df = df[df['amount'] > 0]

# 5. Check KYC status enum values
# Valid regulatory KYC statuses
valid_kyc_statuses = {'Verified', 'Registered', 'Pending', 'Failed'}

# Clean up string formatting for KYC column
df['kyc_status'] = df['kyc_status'].astype(str).str.strip().str.capitalize()

# Flag non-compliant KYC records as 'Invalid' instead of dropping them
df.loc[~df['kyc_status'].isin(valid_kyc_statuses), 'kyc_status'] = 'Invalid'

# 6. Final Sort by Investor ID and Date
# Assumed 'investor_id' is present; change to matching identifier if needed
if 'investor_id' in df.columns:
    df = df.sort_values(by=['investor_id', 'transaction_date'])

# 7. Save the cleaned dataset
df.to_csv('investor_transactions_cleaned.csv', index=False)
print("Data cleaning complete. Saved to 'investor_transactions_cleaned.csv'.")
