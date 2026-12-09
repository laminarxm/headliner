#!/usr/bin/env bash
# test-permissions.sh -- Sprint 3 RBAC, surrogate-key, constraint & trigger verification
# Usage (after running build-shows.sql, seed-data.sql, user-views.sql, procedures.sql,
# permissions.sql, similar-artists.sql as root):
#   bash test-permissions.sh
# Demo passwords are '<user>pw' (see permissions.sql).

run() {   # run <user> "<sql>"
  local user="$1"; shift
  echo; echo ">>> [$user] $*"
  mysql -t -u"$user" -p"${user}pw" showsdb -e "$*" 2>&1 | grep -v 'Using a password'
}

echo "################ 1. FAN (basic user + duplicate band name proof) ################"
run fan1 "SELECT artist_id, name, genres, members FROM v_public_artists;"
run fan1 "SELECT artist_id, name, since, genres, members FROM v_public_artists WHERE name = 'The Static';"  # 2 distinct bands
run fan1 "SELECT show_name, venue_name, date_time, price, lineup FROM v_public_upcoming_shows;"
run fan1 "SELECT * FROM v_public_past_shows;"
run fan1 "SELECT * FROM Artist;"                            # DENIED: no base-table access
run fan1 "SELECT contact_info FROM v_industry_artists;"     # DENIED: contact info is industry-only
run fan1 "SELECT * FROM v_promoter_roster_summary;"         # DENIED: industry-only view
run fan1 "SELECT * FROM v_personal_artist_profile;"         # DENIED: not an artist

echo; echo "################ 2. ARTIST (alice manages artist_id = 1, The Beths) ################"
run alice "SELECT * FROM v_personal_artist_profile;"        # only The Beths
run alice "UPDATE v_personal_artist_profile SET bio='Four-piece indie rock band from Auckland.' WHERE artist_id=1; SELECT ROW_COUNT() AS rows_changed;"
run alice "UPDATE v_personal_artist_profile SET name='The Beths (NZ)' WHERE artist_id=1; SELECT ROW_COUNT() AS rows_changed;"  # ALLOWED: name is no longer PK
run alice "UPDATE v_personal_artist_profile SET name='The Beths' WHERE artist_id=1; SELECT ROW_COUNT() AS rows_changed;"       # restore original name
run alice "UPDATE v_personal_artist_profile SET artist_id=99 WHERE artist_id=1;"                                               # DENIED: no column grant on PK
run alice "UPDATE v_personal_artist_profile SET bio='hijacked' WHERE artist_id=2; SELECT ROW_COUNT() AS rows_changed;"         # 0 rows changed
run alice "SELECT * FROM v_personal_artist_shows;"
run alice "SELECT promoter_id, name, contact_info FROM v_industry_promoters;"
run alice "SELECT * FROM v_personal_bookings;"              # DENIED: not a promoter

echo; echo "################ 3. PROMOTER (pat = 1 Atomique, gina = 2 Gigtoria) ################"
run pat  "SELECT promoter_name, artist_name, genres, past_show_count, upcoming_show_count FROM v_personal_promoter_roster;"
run gina "SELECT promoter_name, artist_name, genres, past_show_count, upcoming_show_count FROM v_personal_promoter_roster;"
run pat  "SELECT promoter_name, show_name, date_time, status, lineup FROM v_personal_bookings ORDER BY date_time;"
run gina "SELECT promoter_name, show_name, date_time, status, lineup FROM v_personal_bookings ORDER BY date_time;"
run pat  "CALL add_show(2, '2027-02-01 19:00:00', 'Winter Showcase', TRUE, 12.00, 'https://tickets.example.com/winter', 1);"
run pat  "CALL add_artist_to_lineup(2, '2027-02-01 19:00:00', 3, '20:00:00', 1);"
run pat  "SELECT show_name, status, lineup FROM v_personal_bookings ORDER BY date_time;"
run pat  "CALL add_show(2, '2027-03-01 19:00:00', 'Not Mine', TRUE, 5, NULL, 2);"          # rejected: not their promoter
run pat  "CALL add_show(2, '2020-01-01 19:00:00', 'In The Past', TRUE, 5, NULL, 1);"       # rejected: past date
run pat  "CALL add_show(2, '2027-03-10 19:00:00', 'Negative Price', TRUE, -5.00, NULL, 1);" # rejected: CHECK price >= 0
run pat  "CALL add_show(1, '2027-03-15 20:00:00', 'Illegal All Ages', TRUE, 20.00, NULL, 1);" # rejected: 19+ venue trigger
run gina "CALL add_artist_to_lineup(2, '2027-02-01 19:00:00', 2, '19:00:00', 2);"          # rejected: gina doesn't book it
run pat  "INSERT INTO Shows VALUES (2,'2027-05-05 19:00:00','Sneaky',TRUE);"                # DENIED: no base-table INSERT

echo; echo "################ 4. VENUE MANAGER (vera = 1 Capital Ballroom, quinn = 2 Quadratic Sound) ################"
run vera  "SELECT * FROM v_personal_venue_profile;"
run vera  "SELECT venue_name, show_name, date_time, status, promoters, lineup FROM v_personal_venue_shows ORDER BY date_time;"
run vera  "UPDATE v_personal_venue_profile SET rate=1600.00 WHERE venue_id=1; SELECT ROW_COUNT() AS rows_changed;"
run vera  "UPDATE v_personal_venue_profile SET rate=-50.00 WHERE venue_id=1;"              # rejected: CHECK rate >= 0
run vera  "UPDATE v_personal_venue_profile SET capacity=0 WHERE venue_id=1;"               # rejected: CHECK capacity > 0
run vera  "UPDATE v_personal_venue_profile SET rate=1.00 WHERE venue_id=2; SELECT ROW_COUNT() AS rows_changed;" # 0 rows changed
run quinn "UPDATE v_personal_venue_profile SET liquor_19_plus=TRUE WHERE venue_id=2;"      # rejected: trg_venue_age_check_update (upcoming all-ages shows exist)
run vera  "CALL add_show(2, '2027-04-01 19:00:00', 'Wrong Venue', TRUE, 5, NULL, NULL);"   # rejected
run vera  "CALL add_show(1, '2027-04-01 20:00:00', 'Spring Fling', FALSE, 25, NULL, NULL);"
run vera  "SELECT show_name, date_time, status, promoters FROM v_personal_venue_shows ORDER BY date_time;"
