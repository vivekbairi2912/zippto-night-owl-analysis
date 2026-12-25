# Zippto Night Owl

Project analysis of midnight-to-4 AM grocery delivery: 12 SQL answers, unit economics, an experiment readout, a CFO memo, and an interactive dashboard.

- **Live dashboard:** [Open the interactive dashboard](https://vivekbairi2912.github.io/zippto-night-owl-analysis/)
- **Analysis report:** `report.md` and `report.docx`
- **CFO memo:** `cfo_memo.md`
- **Twelve numbered answer queries:** `answers.sql`
- **Reproducible analysis:** `analyze.py`
- **Aggregated dashboard data:** `dashboard_data.js` and `dashboard_orders.csv`
- **Complete project archive:** `Complete_Project_Bundle.zip` (includes the supplied cleaned tables and analysis outputs)

The supplied archive contained cleaned tables and a cleaning manifest, but no original raw `orders.csv` or `questions.md`. Therefore the reported raw duplicate and UTC counts are taken from its `CLEANING_NOTES.md`; they could not be recomputed from raw rows. The complete archive preserves the supplied cleaned CSVs for this project. Review the data source's redistribution terms before reusing the data elsewhere.

To rerun `analyze.py`, extract `Complete_Project_Bundle.zip` and run the script from its `zippto-night-owl` directory with Python 3. The dashboard uses the aggregated data in `dashboard_data.js` and does not require a server.

