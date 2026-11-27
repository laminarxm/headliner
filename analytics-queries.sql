-- =========================================================================
-- analytics-queries.sql - Sprint 2 Goals 1 & 2 (Advanced SQL Analytics)
-- Run after build-shows.sql, seed-data.sql, and seed-large.sql
--
-- Part A (Goal 1): Analytical Aggregations & Grouping (GROUP BY, HAVING,
--                  COUNT, AVG, MIN, MAX, SUM)
-- Part B (Goal 2): Complex Subqueries (NOT EXISTS, scalar, ALL/ANY),
--                  Outer Joins (LEFT JOIN + NULL handling), Set Operations
-- =========================================================================
USE showsdb;

-- =========================================================================
-- PART A: ANALYTICAL AGGREGATIONS & GROUPING (6 DISTINCT QUERIES)
-- =========================================================================

-- A1. Average, minimum, and maximum upcoming ticket price per venue
--     (filtered via HAVING to venues with at least 2 upcoming shows).
SELECT
    u.`venue_name`,
    v.`capacity`,
    COUNT(*)                AS `upcoming_shows`,
    ROUND(AVG(u.`price`),2) AS `avg_ticket_price`,
    MIN(u.`price`)          AS `min_ticket_price`,
    MAX(u.`price`)          AS `max_ticket_price`
FROM `UpcomingShow` u
JOIN `Venue` v ON v.`name` = u.`venue_name`
GROUP BY u.`venue_name`, v.`capacity`
HAVING COUNT(*) >= 2
ORDER BY `avg_ticket_price` DESC;

-- A2. Average upcoming ticket price and total bookings per music genre
--     (filtered via HAVING to genres averaging at least $15.00).
SELECT
    ag.`genre`,
    COUNT(DISTINCT CONCAT(u.`venue_name`, '|', u.`date_time`)) AS `upcoming_shows`,
    ROUND(AVG(u.`price`), 2)                                   AS `avg_ticket_price`,
    MIN(u.`price`)                                             AS `min_price`,
    MAX(u.`price`)                                             AS `max_price`
FROM `UpcomingShow` u
JOIN `PlaysAt` p
    ON p.`venue_name` = u.`venue_name` AND p.`date_time` = u.`date_time`
JOIN `ArtistGenre` ag
    ON ag.`artist_name` = p.`artist_name`
GROUP BY ag.`genre`
HAVING AVG(u.`price`) >= 15.00
ORDER BY `avg_ticket_price` DESC, `upcoming_shows` DESC;

-- A3. Total shows booked, distinct venues used, and co-promoted shows per promoter
--     (filtered via HAVING to active promoters with at least 3 bookings).
SELECT
    b.`promoter_name`,
    COUNT(*)                       AS `total_shows_booked`,
    COUNT(DISTINCT b.`venue_name`) AS `distinct_venues`,
    MIN(b.`date_time`)             AS `first_booking`,
    MAX(b.`date_time`)             AS `latest_booking`
FROM `Books` b
GROUP BY b.`promoter_name`
HAVING COUNT(*) >= 3
ORDER BY `total_shows_booked` DESC, b.`promoter_name` ASC;

-- A4. Most active artists playing more than 2 shows total (past + upcoming),
--     including headliner count and active date span.
SELECT
    p.`artist_name`,
    COUNT(*)                                           AS `total_shows`,
    SUM(CASE WHEN p.`billing_order` = 1 THEN 1 ELSE 0 END) AS `headliner_slots`,
    MIN(p.`date_time`)                                 AS `first_show`,
    MAX(p.`date_time`)                                 AS `last_show`
FROM `PlaysAt` p
GROUP BY p.`artist_name`
HAVING COUNT(*) > 2
ORDER BY `total_shows` DESC, `headliner_slots` DESC, p.`artist_name` ASC;

-- A5. Venue revenue-potential summary for upcoming shows (capacity * ticket price)
--     filtered to venues with total estimated gross >= $5,000.
SELECT
    v.`name`                                            AS `venue_name`,
    v.`capacity`,
    COUNT(*)                                            AS `upcoming_shows`,
    ROUND(AVG(u.`price`), 2)                            AS `avg_price`,
    ROUND(SUM(v.`capacity` * u.`price`), 2)             AS `max_gross_potential`
FROM `Venue` v
JOIN `UpcomingShow` u ON u.`venue_name` = v.`name`
GROUP BY v.`name`, v.`capacity`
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
    ON u.`venue_name` = s.`venue_name` AND u.`date_time` = s.`date_time`
GROUP BY s.`all_ages`
HAVING COUNT(*) >= 1;


-- =========================================================================
-- PART B: COMPLEX SUBQUERIES, OUTER JOINS & SET OPERATIONS (5 QUERIES)
-- =========================================================================

-- B1. Correlated NOT EXISTS Subquery:
--     Find roster artists in `Represents` who are NOT yet booked in `PlaysAt`
--     for any `UpcomingShow`.
SELECT
    r.`promoter_name`,
    r.`artist_name`,
    a.`contact_info`
FROM `Represents` r
JOIN `Artist` a ON a.`name` = r.`artist_name`
WHERE NOT EXISTS (
    SELECT 1
    FROM `PlaysAt` p
    JOIN `UpcomingShow` u
        ON u.`venue_name` = p.`venue_name`
       AND u.`date_time`  = p.`date_time`
    WHERE p.`artist_name` = r.`artist_name`
)
ORDER BY r.`promoter_name`, r.`artist_name`;

-- B2. Uncorrelated Scalar Subquery + Correlated NOT EXISTS:
--     Find venues with capacity strictly above the city-wide average that have
--     NO upcoming shows scheduled in December 2026.
SELECT
    v.`name` AS `venue_name`,
    v.`address`,
    v.`capacity`,
    v.`rate`
FROM `Venue` v
WHERE v.`capacity` > (SELECT AVG(`capacity`) FROM `Venue`)
  AND NOT EXISTS (
      SELECT 1
      FROM `UpcomingShow` u
      WHERE u.`venue_name` = v.`name`
        AND u.`date_time` >= '2026-12-01 00:00:00'
        AND u.`date_time` <  '2027-01-01 00:00:00'
  )
ORDER BY v.`capacity` DESC;

-- B3. Quantified Subquery (ALL):
--     Find upcoming shows whose ticket price is strictly higher than ALL
--     upcoming shows at 'Quadratic Sound'.
SELECT
    s.`name` AS `show_name`,
    u.`venue_name`,
    u.`date_time`,
    u.`price`
FROM `UpcomingShow` u
JOIN `Shows` s
    ON s.`venue_name` = u.`venue_name` AND s.`date_time` = u.`date_time`
WHERE u.`price` > ALL (
    SELECT `price`
    FROM `UpcomingShow`
    WHERE `venue_name` = 'Quadratic Sound'
)
ORDER BY u.`price` DESC, u.`date_time` ASC;

-- B4. LEFT JOIN with NULL-handling:
--     Complete artist booking report showing every artist (including those
--     with zero past or upcoming shows) using LEFT JOIN and COALESCE.
SELECT
    a.`name`                                                   AS `artist_name`,
    COALESCE(COUNT(DISTINCT CONCAT(ps.`venue_name`, ps.`date_time`)), 0) AS `past_shows`,
    COALESCE(COUNT(DISTINCT CONCAT(us.`venue_name`, us.`date_time`)), 0) AS `upcoming_shows`,
    COALESCE(DATE_FORMAT(MAX(p.`date_time`), '%Y-%m-%d'), 'Never Booked') AS `latest_scheduled_date`
FROM `Artist` a
LEFT JOIN `PlaysAt` p       ON p.`artist_name` = a.`name`
LEFT JOIN `PastShow` ps     ON ps.`venue_name` = p.`venue_name` AND ps.`date_time` = p.`date_time`
LEFT JOIN `UpcomingShow` us ON us.`venue_name` = p.`venue_name` AND us.`date_time` = p.`date_time`
GROUP BY a.`name`
ORDER BY `upcoming_shows` ASC, `past_shows` ASC, a.`name` ASC;

-- B5. Set Operation (UNION ALL):
--     Unified chronological ledger of both Upcoming and Past shows with
--     normalized status and detail columns (ticket price vs. archive footage).
SELECT
    s.`date_time`,
    s.`venue_name`,
    s.`name` AS `show_name`,
    'UPCOMING' AS `lifecycle_state`,
    CONCAT('$', FORMAT(u.`price`, 2)) AS `state_detail`
FROM `Shows` s
JOIN `UpcomingShow` u
    ON u.`venue_name` = s.`venue_name` AND u.`date_time` = s.`date_time`
UNION ALL
SELECT
    s.`date_time`,
    s.`venue_name`,
    s.`name` AS `show_name`,
    'PAST' AS `lifecycle_state`,
    COALESCE(ps.`footage`, 'No archive footage') AS `state_detail`
FROM `Shows` s
JOIN `PastShow` ps
    ON ps.`venue_name` = s.`venue_name` AND ps.`date_time` = s.`date_time`
ORDER BY `date_time` DESC;
