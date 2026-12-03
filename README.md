# Grain Store – Mini Project

Python + SQL (MySQL) + FastAPI + Streamlit.

```
grain_mini_project/
├── .env                # your settings (copy .env.example)
├── schema.sql          # 4 tables + starter data
├── backend/main.py     # FastAPI: login, products, bills, analytics
├── frontend/app.py     # Streamlit: login, billing, dashboard, products, bills
└── requirements.txt
```

## Settings (.env)
Put the `.env` file in the project folder (next to `schema.sql`). Both the backend and the frontend read it.

| Setting | Used by | Meaning |
|---|---|---|
| `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_NAME` | backend | MySQL connection |
| `API_HOST`, `API_PORT` | backend | where the API listens (default 0.0.0.0:5000) |
| `TOKEN_HOURS` | backend | how long a login stays valid |
| `API_URL` | frontend | address of the backend, e.g. `http://localhost:5000/api` |
| `SHOP_NAME`, `SHOP_ADDRESS`, `SHOP_PHONE` | frontend | shown on the screen, receipt preview and PDF bill |

(`SECRET_KEY` is not needed in this version and is ignored.)

## Run it
1. `mysql -u root -p < schema.sql`
2. `pip install -r requirements.txt`
3. Backend (terminal 1): `cd backend` then `python main.py`
   (test page: http://localhost:5000/api/docs)
4. Frontend (terminal 2): `cd frontend` then `streamlit run app.py`

Logins: **owner / admin123** (everything) and **cashier / cash123** (billing only).

On a shop network: run the backend on the main PC, and on each cashier PC set `API_URL=http://<main-pc-ip>:5000/api`.

## Database (4 tables)
`users` → `bills` (cashier_id) → `bill_items` ← `products`

## Owner features
Dashboard with a period filter (today, 7/30 days, this/last month, this year, pick a month or year, custom dates, all time), top products, category share, busiest hours and weekdays; edit product prices (cashiers see the change within seconds); restock; add products; all bills.

## Roles and logs
The backend checks the role on every request, so a cashier cannot open owner features even by calling the API directly.
Every login, bill, price and stock change is written to `backend/app.log`.
