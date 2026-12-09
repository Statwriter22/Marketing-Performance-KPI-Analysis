![Marketing Performance & KPI Analysis](assets/banner.jpeg)
# Marketing Performance & KPI Analysis

End-to-end business analyst project for a medium-size insurance company in Kenya: which marketing channels win and keep customers at an acceptable cost, and where should the budget go next?

**Period:** October 2025 – September 2026 (12 months, 5 channels)
**Tools:** Lucidchart · MySQL · Excel · Power BI · Jira · Word
**Data note:** the data is simulated to demonstrate method. Findings are illustrative, not real company results.

## Headline results

| Metric | Value |
|---|---|
| Total ad spend | KES 40.9M |
| New customers | 7,578 |
| Blended CAC | KES 5,400 |
| Blended ROAS | 1.60 |

- **Best channel:** Bancassurance & Partners (ROAS 3.30, CAC KES 2,901). SMS, WhatsApp & Email has the lowest CAC (KES 2,503).
- **Weakest channel:** Meta Ads (ROAS 0.55, CAC KES 10,812).
- **Misallocated spend:** Bancassurance and SMS/WhatsApp/Email took 27% of spend for 53% of customers. Agents & Brokers and Google Ads took 58% of spend for 40%.
- **Funnel leak:** paid digital leads cost about the same as Bancassurance leads, but only 7–12% become customers against about 30%.
- **Retention:** 3,644 customers churned, equal to 48% of the 7,578 won. The base grew only about 1.9%.
- **Market context:** only the insurance quote search index is significantly linked to new customers (r = 0.62, n = 12).
- **Budget what-if:** moving KES 1M from Meta Ads to Bancassurance adds about 252 customers, assuming constant CAC.

## Workflow

1. **Requirements:** Business Requirements Document with objectives, stakeholders, KPIs, requirements and acceptance criteria.
2. **Process mapping (Lucidchart):** customer funnel, data flow, ERD, current vs future state.
3. **Data validation and analysis (MySQL):** quality checks, channel KPIs, funnel, trends, churn, correlations, budget what-if, reusable views.
4. **KPI tables (Excel):** channel-by-month KPIs and a correlation workbook.
5. **Dashboard (Power BI):** five pages built on the MySQL views.
6. **Agile documentation (Jira):** epics, ten user stories with acceptance criteria, sprints, Definition of Done.
7. **Report and presentation:** findings, recommendations and limitations.

## Repository structure

```
├── README.md
├── sql/            Marketing_Analysis_SQL_QUERY.sql
├── excel/          Market_Analysis_kpi_Table.xlsx, market_context_correlation_analysis.xlsx
├── diagrams/       funnel, data flow, ERD, current vs future state (PNG)
├── dashboard/      Power BI file and page screenshots
├── docs/           BRD, project report, Gantt chart, user stories
└── presentation/   Marketing_KPI_Analysis_Stakeholder_Deck.pptx
```

## How to reproduce

1. Create three MySQL tables: `monthly_channels`, `monthly_customers`, `market_context`, keyed on `month_start`.
2. Load the monthly data.
3. Run `sql/Marketing_Analysis_SQL_QUERY.sql` from the top. The data quality checks come first, then the analysis queries, then the views `vw_channel_kpis` and `vw_monthly_summary`.
4. Connect Power BI to the two views.
5. Channel-level measures must use `new_customers` from `monthly_channels`.

## Recommendations

1. Shift budget in stages from Meta Ads towards Bancassurance and SMS/WhatsApp/Email, and monitor CAC.
2. Review the cost structure of Agents & Brokers.
3. Fix lead quality and follow-up in Google Ads and Meta Ads.
4. Plan targets around demand seasonality (January peak, February dip).
5. Treat retention as a growth lever and track churn by channel.
6. Build the data foundation: automated loads, enforced keys and customer-level data.

## Limitations

Simulated data; 12 monthly points; correlation is not causation; ROAS uses attributed revenue, not profit; the budget what-if assumes constant CAC.

## Author

**Daivin Njoroge**, Statistician and Business Analyst, Nairobi, Kenya
