# Local Music & Shows Information System (`showsdb`) — Sprint 3 Final

This repository implements the MySQL backend for the Local Music & Shows Information System (`showsdb`). Sprint 3 addresses every item from Sprint 2 feedback—migrating `Artist`, `Promoter`, and `Venue` to surrogate primary keys, fixing multi-artist price double-counting in Query A2, closing the `Venue` 19+ age-restriction update loophole, guarding Query B3 against vacuous `> ALL` truth on an empty set, and documenting all functional dependencies and 4NF proofs.

## Sprint 3 Changes Summary

1. **Surrogate Primary Keys (`build-shows.sql` and all dependent scripts):** Added `venue_id`, `artist_id`, and `promoter_id` (`INT UNSIGNED AUTO_INCREMENT`) so distinct bands, promoters, or venues can share the same name (demonstrated with two bands named `'The Static'` in `seed-data.sql`) and entities can update their own `name` via personal views without mutating keys.
2. **Query A2 Deduplication (`analytics-queries.sql`):** Deduplicated `(genre, venue_id, date_time, price)` in a `genre_shows` CTE prior to `AVG`/`MIN`/`MAX`/`COUNT` so shows featuring multiple artists in the same genre are counted once per show instead of once per artist.
3. **Venue 19+ Update Trigger (`procedures.sql`):** Added `trg_venue_age_check_update` (`BEFORE UPDATE ON Venue`) to reject flipping `liquor_19_plus` from `FALSE` to `TRUE` whenever upcoming all-ages shows exist, while preserving historical `PastShow` records.
4. **Query B3 Empty-Set Guard (`analytics-queries.sql`):** Added an `EXISTS` guard alongside `u.price > ALL (...)` so Query B3 returns 0 rows (rather than vacuously returning all shows) if `'Quadratic Sound'` has no upcoming shows.
5. **Formal FD & 4NF Documentation (`functional-dependencies.md`):** Documents all 17 tables, candidate keys, minimal basis FDs, MVDs, and BCNF/4NF proofs.

## File Overview

| File | Purpose |
| :--- | :--- |
| `build-shows.sql` | 17-table MySQL DDL (13 core BCNF/4NF tables + 4 multi-role user tables), surrogate PKs, `UNIQUE` billing-order key, and `CHECK` constraints. |
| `seed-data.sql` | Deterministic Victoria, BC demo dataset (including two distinct bands named `'The Static'`) + 6 demo `AppUser` accounts. |
| `seed-large.sql` | Companion stress-test dataset appending 780+ rows across core tables using surrogate ID lookups. |
| `user-views.sql` | `current_app_user()` helper + 15 views across Public, Industry, and Personal (row-level security + `WITH CHECK OPTION`) tiers. |
| `procedures.sql` | `Shows` and `Venue` age-restriction triggers, subclass disjointness trigger, transactional stored procedures (`add_show`, `add_artist_to_lineup`, `archive_past_shows`), and daily archival event (`ev_archive_past_shows`). |
| `permissions.sql` | 4 least-privilege MySQL roles (`fan_role`, `artist_role`, `promoter_role`, `venue_role`), 7 demo accounts, zero base-table access, and column-level `UPDATE` grants (now permitting `name` edits while protecting surrogate PKs). |
| `similar-artists.sql` | CTEs, Jaccard genre similarity, co-billing self-joins, ID-safe `WITH RECURSIVE` degrees of separation, `RANK()`/`LEAD()` window functions, and `v_public_similar_artists`. |
| `sample-queries.sql` | Baseline join queries alongside their view equivalents. |
| `analytics-queries.sql` | 6 `GROUP BY`/`HAVING` aggregation queries (with deduplicated A2) + 5 subquery (`NOT EXISTS`, scalar, `EXISTS`-guarded `ALL`), `LEFT JOIN`, and `UNION ALL` queries. |
| `verify-sprint3.sql` | Automated root-level verification script proving duplicate artist names, Query A2 deduplication, Query B3 empty-set behavior, and `trg_venue_age_check_update` historical preservation. |
| `test-permissions.sh` | Automated bash suite testing all 4 roles, artist renaming, PK protection, `CHECK` constraints, and both `Shows` and `Venue` age-restriction triggers. |
| `functional-dependencies.md` | Complete candidate keys, minimal basis FDs, MVDs, and BCNF/4NF proofs. |

## Execution Order

### Mode 1: Clean RBAC, Trigger & Sprint 3 Fix Demo
```bash
sudo mysql < build-shows.sql
sudo mysql < seed-data.sql
sudo mysql < user-views.sql
sudo mysql < procedures.sql
sudo mysql < permissions.sql
sudo mysql < similar-artists.sql
sudo mysql < verify-sprint3.sql
bash test-permissions.sh
```

### Mode 2: Full 800+ Row Analytics Stress Test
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
