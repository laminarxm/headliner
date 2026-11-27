# Local Music & Shows Information System (`showsdb`) — Sprint 2

This repository implements the MySQL backend for the Local Music & Shows Information System, extending the Sprint 1 BCNF/4NF schema with Advanced SQL features: `CHECK` constraints, business-rule triggers, transactional stored procedures, scheduled archival events, 3-tier role-based views, least-privilege RBAC, analytical aggregations/subqueries, graph traversal, window functions, and a 600+ row stress-test dataset.

## File Overview

| File | Purpose |
| :--- | :--- |
| `build-shows.sql` | 16-table MySQL DDL (12 core BCNF/4NF tables + 4 multi-role user-mapping tables), `UNIQUE` billing-order constraint, and `CHECK` constraints (`price >= 0`, `capacity > 0`, `rate >= 0`, `billing_order >= 1`). |
| `seed-data.sql` | Baseline Victoria, BC demo dataset + 6 demo `AppUser` accounts (kept deterministic for `test-permissions.sh`). |
| `seed-large.sql` | Companion dataset appending 600+ realistic rows across all 12 core tables (including unbooked roster artists and a high-capacity venue with no Dec 2026 shows for edge-case query testing). |
| `user-views.sql` | `current_app_user()` helper + 15 views across Public, Industry (including `v_promoter_roster_summary`), and Personal (row-level security + `WITH CHECK OPTION`) tiers. |
| `procedures.sql` | Cross-table age-restriction triggers (`liquor_19_plus` vs. `all_ages`), subclass disjointness trigger, transactional stored procedures (`add_show`, `add_artist_to_lineup`, `archive_past_shows`), and daily archival event (`ev_archive_past_shows`). |
| `permissions.sql` | 4 least-privilege MySQL roles (`fan_role`, `artist_role`, `promoter_role`, `venue_role`), 7 demo accounts, zero base-table access, and column-level `UPDATE` grants. |
| `similar-artists.sql` | CTEs, Jaccard genre similarity, co-billing self-joins, `WITH RECURSIVE` degrees of separation, `RANK()`/`LEAD()` window functions, and `v_public_similar_artists`. |
| `sample-queries.sql` | Original Sprint 1 baseline join queries alongside their Sprint 2 view equivalents. |
| `analytics-queries.sql` | 6 `GROUP BY`/`HAVING` analytical aggregation queries + 5 subquery (`NOT EXISTS`, scalar, `ALL`), `LEFT JOIN`, and `UNION ALL` queries. |
| `test-permissions.sh` | Automated bash verification script testing all 4 roles, `CHECK` constraints, and the 19+ age-restriction trigger. |

## Execution Order

### Mode 1: Clean RBAC & Constraint Demo
```bash
sudo mysql < build-shows.sql
sudo mysql < seed-data.sql
sudo mysql < user-views.sql
sudo mysql < procedures.sql
sudo mysql < permissions.sql
sudo mysql < similar-artists.sql
bash test-permissions.sh
```

### Mode 2: Full 600+ Row Analytics Stress Test
```bash
sudo mysql < build-shows.sql
sudo mysql < seed-data.sql
sudo mysql < user-views.sql
sudo mysql < procedures.sql
sudo mysql < permissions.sql
sudo mysql < similar-artists.sql
sudo mysql < seed-large.sql
sudo mysql < analytics-queries.sql
sudo mysql < similar-artists.sql
```

*(Note: Running `seed-large.sql` after `procedures.sql` also proves that all 600+ generated rows pass the `BEFORE INSERT` age-restriction and disjointness triggers as well as all `CHECK` and `FOREIGN KEY` constraints.)*
