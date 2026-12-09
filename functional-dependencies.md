# Functional Dependencies, Minimal Basis & 4NF Verification (`showsdb` — Sprint 3)

This document formally specifies the relational schemas, candidate keys, functional dependencies (FDs), multivalued dependencies (MVDs), and normal form proofs for all 17 tables in `showsdb` (13 core domain tables + 4 user account/ownership tables).

## 1. Relational Schemas & Candidate Keys

Primary keys are **bolded**; alternate keys are noted explicitly.

1. `Venue`(**`venue_id`**, `name`, `address`, `tech_info`, `rate`, `hours`, `contact_info`, `capacity`, `liquor_19_plus`, `note`)
2. `Artist`(**`artist_id`**, `name`, `since`, `bio`, `bandcamp`, `contact_info`)
3. `Promoter`(**`promoter_id`**, `name`, `since`, `bio`, `contact_info`)
4. `ArtistMember`(**`artist_id`**, **`member_name`**)
5. `ArtistGenre`(**`artist_id`**, **`genre`**)
6. `PromoterGenre`(**`promoter_id`**, **`genre`**)
7. `Shows`(**`venue_id`**, **`date_time`**, `name`, `all_ages`)
8. `UpcomingShow`(**`venue_id`**, **`date_time`**, `ticket_link`, `price`)
9. `PastShow`(**`venue_id`**, **`date_time`**, `footage`)
10. `PlaysAt`(**`artist_id`**, **`venue_id`**, **`date_time`**, `set_time`, `billing_order`)
    - Alternate key (when `billing_order IS NOT NULL`): `{venue_id, date_time, billing_order}` enforced via `UNIQUE KEY uq_plays_billing`
11. `Books`(**`promoter_id`**, **`venue_id`**, **`date_time`**)
12. `Represents`(**`artist_id`**, **`promoter_id`**)
13. `Contact`(**`promoter_id`**, **`venue_id`**)
14. `AppUser`(**`username`**, `display_name`, `email`)
15. `UserArtist`(**`username`**, **`artist_id`**)
16. `UserPromoter`(**`username`**, **`promoter_id`**)
17. `UserVenue`(**`username`**, **`venue_id`**)

---

## 2. Non-Trivial Functional Dependencies (Minimal Basis)

Every FD below is in minimal basis form (singleton right-hand side, no extraneous left-hand attributes, and no redundant dependencies):

### Strong Entity Relations
- **`Venue`**: `venue_id -> name`, `venue_id -> address`, `venue_id -> tech_info`, `venue_id -> rate`, `venue_id -> hours`, `venue_id -> contact_info`, `venue_id -> capacity`, `venue_id -> liquor_19_plus`, `venue_id -> note`
- **`Artist`**: `artist_id -> name`, `artist_id -> since`, `artist_id -> bio`, `artist_id -> bandcamp`, `artist_id -> contact_info`
- **`Promoter`**: `promoter_id -> name`, `promoter_id -> since`, `promoter_id -> bio`, `promoter_id -> contact_info`
- **`AppUser`**: `username -> display_name`, `username -> email`

### Weak Entity & Inheritance Subclass Relations
- **`Shows`**: `venue_id, date_time -> name`, `venue_id, date_time -> all_ages`
  - *Minimality check:* Neither `venue_id` alone (one venue hosts many shows across time) nor `date_time` alone (two venues can host shows simultaneously) determines `name` or `all_ages`.
- **`UpcomingShow`**: `venue_id, date_time -> ticket_link`, `venue_id, date_time -> price`
- **`PastShow`**: `venue_id, date_time -> footage`

### Relationship Relations
- **`PlaysAt`**:
  - `artist_id, venue_id, date_time -> set_time`
  - `artist_id, venue_id, date_time -> billing_order`
  - `venue_id, date_time, billing_order -> artist_id` *(for non-NULL `billing_order`)*
  - *(Note: `venue_id, date_time, billing_order -> set_time` is transitively implied by the above and therefore omitted from the minimal basis.)*

### All-Key Relations (Trivial FDs Only)
- `ArtistMember(artist_id, member_name)`
- `ArtistGenre(artist_id, genre)`
- `PromoterGenre(promoter_id, genre)`
- `Books(promoter_id, venue_id, date_time)`
- `Represents(artist_id, promoter_id)`
- `Contact(promoter_id, venue_id)`
- `UserArtist(username, artist_id)`
- `UserPromoter(username, promoter_id)`
- `UserVenue(username, venue_id)`

---

## 3. BCNF, 3NF & 4NF Proof

### BCNF & Dependency-Preserving 3NF
A relation is in Boyce-Codd Normal Form (BCNF) if every non-trivial FD $X 	o A$ has a superkey $X$ on the left-hand side:
- In `Venue`, `Artist`, `Promoter`, and `AppUser`, every non-trivial FD is determined solely by the single-column primary key.
- In `Shows`, `UpcomingShow`, and `PastShow`, every non-trivial FD is determined by `{venue_id, date_time}`. Separating `Venue` attributes into `Venue` prevents partial dependencies like `venue_id -> address, capacity`.
- In `PlaysAt`, both `{artist_id, venue_id, date_time}` and `{venue_id, date_time, billing_order}` are candidate keys, so every determinant is a superkey.
- All remaining 9 tables are all-key relations with no non-trivial FDs.

Because every FD is preserved directly within its own relation, the schema is both **BCNF** and **dependency-preserving** (and thus satisfies 3NF).

### 4NF (Multivalued Dependencies)
Before decomposition, storing members and genres directly on `Artist` introduced two independent non-trivial multivalued dependencies where `artist_id` is not a superkey:
- `artist_id ->> member_name`
- `artist_id ->> genre`

Keeping both in one relation would require Cartesian-product rows ($|	ext{members}| 	imes |	ext{genres}|$) and cause insertion, update, and deletion anomalies. Separating them into `ArtistMember(artist_id, member_name)`, `ArtistGenre(artist_id, genre)`, and `PromoterGenre(promoter_id, genre)` removes all non-trivial MVDs whose left-hand side is not a superkey, bringing every table into **4NF**.
