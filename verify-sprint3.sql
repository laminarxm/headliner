-- =========================================================================
-- verify-sprint3.sql - Targeted verification for all Sprint 2 feedback fixes
-- Run as root AFTER build-shows.sql, seed-data.sql, user-views.sql,
-- procedures.sql, permissions.sql, and similar-artists.sql.
-- =========================================================================
USE showsdb;

-- 1. Surrogate Keys: confirm two distinct bands named 'The Static' coexist
SELECT `artist_id`, `name`, `since`, `genres`, `members`
FROM `v_public_artists`
WHERE `name` = 'The Static'
ORDER BY `artist_id`;

-- 2. Query A2 Fix: verify Indie Rock does NOT double-count the 2026-11-15
--    Capital Ballroom show ($35.00, featuring both The Beths and Frog Eyes).
--    Expected on seed-data.sql alone: upcoming_shows = 2, avg_ticket_price = 25.00
--    (NOT 28.33, which was (35 + 35 + 15) / 3).
WITH genre_shows AS (
    SELECT DISTINCT ag.`genre`, u.`venue_id`, u.`date_time`, u.`price`
    FROM `UpcomingShow` u
    JOIN `PlaysAt` p      ON p.`venue_id`  = u.`venue_id` AND p.`date_time` = u.`date_time`
    JOIN `ArtistGenre` ag ON ag.`artist_id` = p.`artist_id`
)
SELECT `genre`,
       COUNT(*)               AS `upcoming_shows`,
       ROUND(AVG(`price`), 2) AS `avg_ticket_price`,
       MIN(`price`)           AS `min_price`,
       MAX(`price`)           AS `max_price`
FROM genre_shows
WHERE `genre` = 'Indie Rock'
GROUP BY `genre`;

-- 3. Query B3 Empty-Set Guard: verify 0 rows are returned when 'Quadratic Sound'
--    has no upcoming shows (rolled back cleanly so seed state is preserved).
START TRANSACTION;
    DELETE FROM `UpcomingShow` WHERE `venue_id` = 2;

    SELECT s.`name` AS `show_name`, v.`name` AS `venue_name`, u.`date_time`, u.`price`
    FROM `UpcomingShow` u
    JOIN `Shows` s ON s.`venue_id` = u.`venue_id` AND s.`date_time` = u.`date_time`
    JOIN `Venue` v ON v.`venue_id` = u.`venue_id`
    WHERE EXISTS (
        SELECT 1
        FROM `UpcomingShow` q
        JOIN `Venue` qv ON qv.`venue_id` = q.`venue_id`
        WHERE qv.`name` = 'Quadratic Sound'
    )
      AND u.`price` > ALL (
        SELECT q.`price`
        FROM `UpcomingShow` q
        JOIN `Venue` qv ON qv.`venue_id` = q.`venue_id`
        WHERE qv.`name` = 'Quadratic Sound'
    );
ROLLBACK;

-- 4. Venue 19+ Update Trigger: verify that switching a venue to 19+ SUCCEEDS
--    once its all-ages shows are archived (no upcoming all-ages shows remain),
--    preserving historical PastShow records (rolled back cleanly).
START TRANSACTION;
    INSERT INTO `PastShow` (`venue_id`, `date_time`, `footage`)
    SELECT `venue_id`, `date_time`, NULL
    FROM `UpcomingShow`
    WHERE `venue_id` = 2;

    DELETE FROM `UpcomingShow` WHERE `venue_id` = 2;

    UPDATE `Venue` SET `liquor_19_plus` = TRUE WHERE `venue_id` = 2;
    SELECT `venue_id`, `name`, `liquor_19_plus` FROM `Venue` WHERE `venue_id` = 2;
ROLLBACK;
