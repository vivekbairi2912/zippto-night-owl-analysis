# Zippto Night Owl

Project analysis of midnight-to-4 AM grocery delivery: 12 SQL answers, unit economics, an experiment readout, a CFO memo, and an interactive dashboard.

- **Live dashboard:** [open the dashboard](https://vivekbairi2912.github.io/zippto-night-owl-analysis/)
- **Public report with CFO memo:** [view the combined report](https://vivekbairi2912.github.io/zippto-night-owl-analysis/report.html)
- **Analysis report sources:** report.md and report.docx
- **CFO memo:** cfo_memo.md
- **Twelve answer queries:** answers.sql
- **Reproducible analysis:** analyze.py
- **Aggregated dashboard data:** dashboard_data.js and dashboard_orders.csv
- **Complete project archive:** Complete_Project_Bundle.zip

The public project archive contains cleaned tables and a cleaning manifest, not the original raw orders.csv. During validation, raw duplicate, UTC, city-normalization, and test-order counts were independently recomputed from the original Round 2 Dataset.zip supplied in the workspace and reconciled with CLEANING_NOTES.md. The raw source is not included in the public repository. Review the data source's redistribution terms before reusing the data elsewhere.

To rerun analyze.py, extract Complete_Project_Bundle.zip and run the script from its zippto-night-owl directory with Python 3. The dashboard uses dashboard_data.js and does not require a server.