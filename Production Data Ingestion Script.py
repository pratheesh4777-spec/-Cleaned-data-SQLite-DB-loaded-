import os
import pandas as pd
from sqlalchemy import create_engine, text

def load_and_verify_data():
    # 1. Establish database connection engine using SQLAlchemy
    # This creates the database file locally if it does not already exist
    engine = create_engine('sqlite:///mutual_funds_warehouse.db', echo=False)
    
    # 2. Define data pipeline mapping (CSV File Path -> Target SQLite Table)
    # Note: Ensure you populate your dimension tables first to avoid breaking Foreign Key Integrity!
    data_pipeline = {
        'dim_fund': 'dim_fund_cleaned.csv',          # Metadata Dimensions
        'dim_date': 'dim_date_cleaned.csv',          
        'fact_nav': 'nav_history_cleaned.csv',        # Core Financial Facts
        'fact_transactions': 'investor_transactions_cleaned.csv',
        'fact_performance': 'scheme_performance_cleaned.csv',
        'fact_aum': 'fact_aum_cleaned.csv'           # Optional: Include if file exists
    }
    
    # Track metrics for the final verification dashboard
    verification_log = []

    print("🚀 Initializing data warehouse ingestion pipeline...\n")

    # Disable constraints globally during high-speed batch transfers if needed, 
    # but using 'append' preserves structural checking out-of-the-box.
    with engine.begin() as connection:
        for table_name, csv_filename in data_pipeline.items():
            # Check if file exists before initiating pipeline step
            if not os.path.exists(csv_filename):
                print(f"⚠️ Skipping optional/missing source file: {csv_filename}")
                continue
                
            print(f"📦 Processing payload for table: '{table_name}'...")
            
            # Read source dataframe
            df = pd.read_csv(csv_filename)
            csv_row_count = len(df)
            
            # Contextual Date-to-String formatting for SQLite ISO8601 storage compatibility
            # Loops through common time series headers and flattens to YYYY-MM-DD strings
            date_cols = [col for col in df.columns if 'date' in col.lower() or 'key' in col.lower()]
            for col in date_cols:
                if pd.api.types.is_datetime64_any_dtype(df[col]) or df[col].dtype == 'object':
                    df[col] = pd.to_datetime(df[col], errors='coerce').dt.strftime('%Y-%m-%d')

            # 3. High-speed batch insert using df.to_sql()
            # method='multi' stacks values inside a single INSERT string for massive speedups
            df.to_sql(
                name=table_name,
                con=connection,
                if_exists='append',  # Appends to the DDL structure built in your last step
                index=False,         # Discards pandas DataFrame index row numbers
                chunksize=10000,     # Optimizes database memory utilization limits
                method='multi'       
            )
            
            # 4. Programmatic row-count verification using SQL query execution
            query = text(f"SELECT COUNT(*) FROM {table_name};")
            db_row_count = connection.execute(query).scalar()
            
            # Calculate match status
            status = "✅ MATCH" if csv_row_count == db_row_count else "❌ MISMATCH"
            
            verification_log.append({
                'Table Name': table_name,
                'Source CSV Count': csv_row_count,
                'Target DB Count': db_row_count,
                'Status': status
            })

    # 5. Display Analytical Verification Summary
    print("\n🏁 Pipeline complete. Ingestion Verification Dashboard:")
    print("=" * 70)
    print(f"{'TABLE NAME':<20} | {'CSV ROWS':<12} | {'DB ROWS':<12} | {'STATUS':<10}")
    print("-" * 70)
    for log in verification_log:
        print(f"{log['Table Name']:<20} | {log['Source CSV Count']:<12} | {log['Target DB Count']:<12} | {log['Status']:<10}")
    print("=" * 70)

if __name__ == '__main__':
    load_and_verify_data()
