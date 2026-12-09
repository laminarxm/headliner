-- =========================================================================
-- analytics-queries.sql - Sprint 3 Final (Surrogate keys + A2 & B3 fixes)
-- Run after build-shows.sql, seed-data.sql, and seed-large.sql
--
-- Part A: Analytical Aggregations & Grouping (GROUP BY, HAVING,
--         COUNT, AVG, MIN, MAX, SUM)
-- Part B: Complex Subqueries (NOT EXISTS, scalar, ALL + EXISTS guard),
--         Outer Joins (LEFT JOIN + NULL handling), Set Operations
-- =========================================================================
USE showsdb;

-- =========================================================================
-- PART A: ANALYTICAL AGGREGATIONS & GROUPING (6 DISTINCT QUERIES)
-- =========================================================================

-- A1. Average, minimum, and maximum upcoming ticket price per venue
--     (filtered via HAVING to venues with at least 2 upcoming shows).
SELECT
    v.`venue_id`,
    v.`name`                AS `venue_name`,
    v.`capacity`,
    COUNT(*)                AS `upcoming_shows`,
    ROUND(AVG(u.`price`),2) AS `avg_ticket_price`,
    MIN(u.`price`)          AS `min_ticket_price`,
    MAX(u.`price`)          AS `max_ticket_price`
FROM `UpcomingShow` u
JOIN `Venue` v ON v.`venue_id` = u.`venue_id`
GROUP BY v.`venue_id`, v.`name`, v.`capacity`
HAVING COUNT(*) >= 2
ORDER BY `avg_ticket_price` DESC;

-- A2. Average upcoming ticket price and total shows per music genre
--     (deduplicated per show in a CTE before aggregating so multi-artist
--     bills in the same genre are counted once per show; filtered via
--     HAVING to genres averaging at least $15.00).
WITH genre_shows AS (
    SELECT DISTINCT
        ag.`genre`,
        u.`venue_id`,
        u.`date_time`,
        u.`price`
    FROM `UpcomingShow` u
    JOIN `PlaysAt` p
        ON p.`venue_id`  = u.`venue_id`
       AND p.`date_time` = u.`date_time`
    JOIN `ArtistGenre` ag
        ON ag.`artist_id` = p.`artist_id`
)
SELECT
    `genre`,
    COUNT(*)               AS `upcoming_shows`,
    ROUND(AVG(`price`), 2) AS `avg_ticket_price`,
    MIN(`price`)           AS `min_price`,
    MAX(`price`)           AS `max_price`
FROM genre_shows
GROUP BY `genre`
HAVING AVG(`price`) >= 15.00
ORDER BY `avg_ticket_price` DESC, `upcoming_shows` DESC;

-- A3. Total shows booked and distinct venues used per promoter
--     (filtered via HAVING to active promoters with at least 3 bookings).
SELECT
    pr.`promoter_id`,
    pr.`name`                    AS `promoter_name`,
    COUNT(*)                     AS `total_shows_booked`,
    COUNT(DISTINCT b.`venue_id`) AS `distinct_venues`,
    MIN(b.`date_time`)           AS `first_booking`,
    MAX(b.`date_time`)           AS `latest_booking`
FROM `Books` b
JOIN `Promoter` pr ON pr.`promoter_id` = b.`promoter_id`
GROUP BY pr.`promoter_id`, pr.`name`
HAVING COUNT(*) >= 3
ORDER BY `total_shows_booked` DESC, pr.`name` ASC;

-- A4. Most active artists playing more than 2 shows total (past + upcoming),
--     including headliner count and active date span.
SELECT
    a.`artist_id`,
    a.`name`                                              AS `artist_name`,
    COUNT(*)                                              AS `total_shows`,
    SUM(CASE WHEN p.`billing_order` = 1 THEN 1 ELSE 0 END) AS `headliner_slots`,
    MIN(p.`date_time`)                                    AS `first_show`,
    MAX(p.`date_time`)                                    AS `last_show`
FROM `PlaysAt` p
JOIN `Artist` a ON a.`artist_id` = p.`artist_id`
GROUP BY a.`artist_id`, a.`name`
HAVING COUNT(*) > 2
ORDER BY `total_shows` DESC, `headliner_slots` DESC, a.`name` ASC;

-- A5. Venue revenue-potential summary for upcoming shows (capacity * ticket price)
--     filtered to venues with total estimated gross >= $5,000.
SELECT
    v.`venue_id`,
    v.`name`                                AS `venue_name`,
    v.`capacity`,
    COUNT(*)                                AS `upcoming_shows`,
    ROUND(AVG(u.`price`), 2)                AS `avg_price`,
    ROUND(SUM(v.`capacity` * u.`price`), 2) AS `max_gross_potential`
FROM `Venue` v
JOIN `UpcomingShow` u ON u.`venue_id` = v.`venue_id`
GROUP BY v.`venue_id`, v.`name`, v.`capacity`
HAVING SUM(v.`capacity` * u.`price`) >= 5000.00
ORDER BY `max_gross_potential` DESC;

-- A6. Pricing comparison between All-Ages and 19+ Upcoming Shows.
SELECT
    CASE WHEN s.`all_ages` = TRUE THEN 'All Ages' ELSE '19+ Restricted' END AS `age_policy`,
    COUNT(*)                AS `show_count`,
    ROUND(AVG(u.`price`),2) AS `avg_price`,
    MIN(u.`price`)          AS `min_price`,
    MAX(u.`price`)          AS `max_price`
FROM `Shows` s
JOIN `UpcomingShow` u
    ON u.`venue_id` = s.`venue_id` AND u.`date_time` = s.`date_time`
GROUP BY s.`all_ages`
HAVING COUNT(*) >= 1;


-- =========================================================================
-- PART B: COMPLEX SUBQUERIES, OUTER JOINS & SET OPERATIONS (5 QUERIES)
-- =========================================================================

-- B1. Correlated NOT EXISTS Subquery:
--     Find roster artists in `Represents` who are NOT yet booked in `PlaysAt`
--     for any `UpcomingShow`.
SELECT
    pr.`promoter_id`,
    pr.`name` AS `promoter_name`,
    a.`artist_id`,
    a.`name`  AS `artist_name`,
    a.`contact_info`
FROM `Represents` r
JOIN `Promoter` pr ON pr.`promoter_id` = r.`promoter_id`
JOIN `Artist` a    ON a.`artist_id`    = r.`artist_id`
WHERE NOT EXISTS (
    SELECT 1
    FROM `PlaysAt` p
    JOIN `UpcomingShow` u
        ON u.`venue_id`  = p.`venue_id`
       AND u.`date_time` = p.`date_time`
    WHERE p.`artist_id` = r.`artist_id`
)
ORDER BY pr.`name`, a.`name`;

-- B2. Uncorrelated Scalar Subquery + Correlated NOT EXISTS:
--     Find venues with capacity strictly above the city-wide average that have
--     NO upcoming shows scheduled in December 2026.
SELECT
    v.`venue_id`,
    v.`name` AS `venue_name`,
    v.`address`,
    v.`capacity`,
    v.`rate`
FROM `Venue` v
WHERE v.`capacity` > (SELECT AVG(`capacity`) FROM `Venue`)
  AND NOT EXISTS (
      SELECT 1
      FROM `UpcomingShow` u
      WHERE u.`venue_id`   = v.`venue_id`
        AND u.`date_time` >= '2026-12-01 00:00:00'
        AND u.`date_time` <  '2027-01-01 00:00:00'
  )
ORDER BY v.`capacity` DESC;

-- B3. Quantified Subquery (ALL) guarded with EXISTS:
--     Find upcoming shows whose ticket price is strictly higher than ALL
--     upcoming shows at 'Quadratic Sound'. The EXISTS guard prevents > ALL (empty set)
--     from vacuously returning every show when 'Quadratic Sound' has 0 upcoming shows.
SELECT
    s.`name` AS `show_name`,
    v.`name` AS `venue_name`,
    u.`date_time`,
    u.`price`
FROM `UpcomingShow` u
JOIN `Shows` s
    ON s.`venue_id` = u.`venue_id` AND s.`date_time` = u.`date_time`
JOIN `Venue` v
    ON v.`venue_id` = u.`venue_id`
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
)
ORDER BY u.`price` DESC, u.`date_time` ASC;

-- B4. LEFT JOIN with NULL-handling:
--     Complete artist booking report showing every artist (including those
--     with zero past or upcoming shows) using LEFT JOIN and COALESCE.
SELECT
    a.`artist_id`,
    a.`name`                                                              AS `artist_name`,
    COUNT(DISTINCT ps.`venue_id`, ps.`date_time`)                          AS `past_shows`,
    COUNT(DISTINCT us.`venue_id`, us.`date_time`)                          AS `upcoming_shows`,
    COALESCE(DATE_FORMAT(MAX(p.`date_time`), '%Y-%m-%d'), 'Never Booked') AS `latest_scheduled_date`
FROM `Artist` a
LEFT JOIN `PlaysAt` p       ON p.`artist_id` = a.`artist_id`
LEFT JOIN `PastShow` ps     ON ps.`venue_id` = p.`venue_id` AND ps.`date_time` = p.`date_time`
LEFT JOIN `UpcomingShow` us ON us.`venue_id` = p.`venue_id` AND us.`date_time` = p.`date_time`
GROUP BY a.`artist_id`, a.`name`
ORDER BY `upcoming_shows` ASC, `past_shows` ASC, a.`name` ASC, a.`artist_id` ASC;

-- B5. Set Operation (UNION ALL):
--     Unified chronological ledger of both Upcoming and Past shows with
--     normalized status and detail columns (ticket price vs. archive footage).
SELECT
    s.`date_time`,
    v.`name` AS `venue_name`,
    s.`name` AS `show_name`,
    'UPCOMING' AS `lifecycle_state`,
    CONCAT('$', FORMAT(u.`price`, 2)) AS `state_detail`
FROM `Shows` s
JOIN `Venue` v
    ON v.`venue_id` = s.`venue_id`
JOIN `UpcomingShow` u
    ON u.`venue_id` = s.`venue_id` AND u.`date_time` = s.`date_time`
UNION ALL
SELECT
    s.`date_time`,
    v.`name` AS `venue_name`,
    s.`name` AS `show_name`,
    'PAST' AS `lifecycle_state`,
    COALESCE(ps.`footage`, 'No archive footage') AS `state_detail`
FROM `Shows` s
JOIN `Venue` v
    ON v.`venue_id` = s.`venue_id`
JOIN `PastShow` ps
    ON ps.`venue_id` = s.`venue_id` AND ps.`date_time` = s.`date_time`
ORDER BY `date_time` DESC;
