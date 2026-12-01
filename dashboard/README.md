# Power BI dashboard

Four-page dashboard on top of the MySQL database `olist`. It is saved as a Power BI Project (`.pbip`), which stores the model and the report as text files, so it works with Git.

## How to open it

1. Start the MySQL container (`docker ps` should show it running).
2. In Power BI Desktop, turn on **File > Options > Preview features**:
   * Power BI Project (.pbip) save option
   * Store reports using enhanced metadata format (PBIR)

   Restart Power BI Desktop after changing them.
3. Open `olist_dashboard.pbip`.
4. Click **Refresh**. The first time, Power BI asks for credentials: choose the **Database** tab and use the `olist_user` and password from `.env`. Credentials are not stored in the project.
5. If a prompt asks about unencrypted connections, accept it (local database).

MySQL Connector/NET must be installed for the MySQL connector to appear.

## Structure

| Table | Source (view) | Used for |
|---|---|---|
| `Orders` | `v_order_analysis` | revenue, delivery, reviews, state |
| `OrderLines` | `v_order_lines` | categories |
| `Sellers` | `v_seller_performance` | seller ranking |
| `CustomerSummary` | `v_customer_summary` | repeat rate, segments |
| `CustomerPurchases` | `v_customer_orders` | cohorts |
| `Dates` | built in Power Query | date table (Sep-2016 to Oct-2018) |

Relationships: `Orders[order_date]` and `CustomerPurchases[order_date]` to `Dates[Date]`; `OrderLines[order_id]` to `Orders[order_id]`.

The views come from `database/queries/` (scripts 01 to 07). Run them before opening the report.

Pages (dark theme, KPI cards on top and a "Key takeaways" box at the bottom of each one):

1. **Executive Overview:** revenue, orders, average order value, review score and late rate; monthly revenue by year; payment types; review scores; month-over-month growth; revenue by state.
2. **Customer Analytics:** customers, repeat rate, revenue per customer; segments; share of customers vs share of revenue; customers per month; cohort heatmap.
3. **Product & Seller Performance:** categories, items sold, average price, top 10 sellers share; treemap and ranking of the top 10 categories; their monthly trend; top 10 sellers table.
4. **Logistics & Operations:** delivery days, late rate, late orders, freight; states by delivery days and review score; delay buckets with their review score and order count.

## Numbers to check after the first refresh

With no filters:

| Measure | Expected |
|---|---|
| Revenue (Executive Overview) | 13,220,249 |
| Orders | 96,470 |
| Late delivery rate | 8.1% |
| Customers / repeat rate | 93,358 / about 3% |

If they match the SQL and notebook results, the model is right.

## Notes

* Orders are the delivered ones that have a delivery date, the same filter as the notebook. Eight order lines belong to delivered orders without a delivery date and show up as a blank group in the category charts.
* `Customer Analytics` has no year slicer: `CustomerSummary` has one row per customer, so it does not depend on a date.
* The text in the "Key takeaways" boxes is fixed text with the figures from `database/queries/` and `notebooks/statistical_analysis.ipynb`. It does not change with the filters.
* The files were generated from a script and have not been opened in Power BI Desktop yet. If Desktop reports an error when opening, the message tells which file and line it is.
