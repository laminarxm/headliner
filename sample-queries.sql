-- =========================================================================
-- sample-queries.sql - Baseline joins + view equivalents (Sprint 3 Final)
-- =========================================================================
USE showsdb;

-- Query 1: Join Weak Entity (`Shows`), Inheritance Subclass (`UpcomingShow`),
-- Venue, Artist, and Lineup (`PlaysAt`) to display upcoming lineups sorted
-- by date and billing order.
SELECT
    s.`name` AS `show_name`,
    v.`name` AS `venue_name`,
    s.`date_time`,
    a.`name` AS `artist_name`,
    p.`set_time`,
    p.`billing_order`,
    u.`price`,
    u.`ticket_link`
FROM `Shows` s
JOIN `Venue` v
    ON v.`venue_id` = s.`venue_id`
JOIN `UpcomingShow` u
    ON u.`venue_id` = s.`venue_id` AND u.`date_time` = s.`date_time`
JOIN `PlaysAt` p
    ON p.`venue_id` = s.`venue_id` AND p.`date_time` = s.`date_time`
JOIN `Artist` a
    ON a.`artist_id` = p.`artist_id`
WHERE u.`price` <= 40.00
ORDER BY s.`date_time` ASC, p.`billing_order` ASC;

-- Query 2: Query across 4NF decomposed tables (`Artist`, `ArtistGenre`, `ArtistMember`)
-- to retrieve all members of 'Indie Rock' bands.
SELECT
    a.`artist_id`,
    a.`name` AS `artist_name`,
    ag.`genre`,
    am.`member_name`,
    a.`bandcamp`
FROM `Artist` a
JOIN `ArtistGenre` ag ON a.`artist_id` = ag.`artist_id`
JOIN `ArtistMember` am ON a.`artist_id` = am.`artist_id`
WHERE ag.`genre` = 'Indie Rock'
ORDER BY a.`name` ASC, a.`artist_id` ASC, am.`member_name` ASC;

-- Query 3: Join `Shows`, `Venue`, `Books`, and `Promoter` to find all-ages
-- shows and their co-promoters.
SELECT
    s.`name` AS `show_name`,
    v.`name` AS `venue_name`,
    v.`address`,
    v.`capacity`,
    pr.`name` AS `promoter_name`
FROM `Shows` s
JOIN `Venue` v ON v.`venue_id` = s.`venue_id`
JOIN `Books` b ON b.`venue_id` = s.`venue_id` AND b.`date_time` = s.`date_time`
JOIN `Promoter` pr ON pr.`promoter_id` = b.`promoter_id`
WHERE s.`all_ages` = TRUE
ORDER BY pr.`name` ASC;

-- Query 4: Retrieve archived footage for past shows along with headlining artist.
SELECT
    s.`name` AS `show_name`,
    v.`name` AS `venue_name`,
    s.`date_time`,
    a.`name` AS `headliner`,
    ps.`footage`
FROM `Shows` s
JOIN `Venue` v
    ON v.`venue_id` = s.`venue_id`
JOIN `PastShow` ps
    ON ps.`venue_id` = s.`venue_id` AND ps.`date_time` = s.`date_time`
JOIN `PlaysAt` pa
    ON pa.`venue_id` = s.`venue_id` AND pa.`date_time` = s.`date_time`
JOIN `Artist` a
    ON a.`artist_id` = pa.`artist_id`
WHERE pa.`billing_order` = 1;


-- =========================================================================
-- Queries 5-9: the same questions asked through the views
-- (run user-views.sql first).
-- =========================================================================

-- Query 5: public upcoming shows with lineup (replaces Query 1)
SELECT * FROM `v_public_upcoming_shows` ORDER BY `date_time`;

-- Query 6: public artist directory with members and genres in ONE row each
SELECT * FROM `v_public_artists`;

-- Query 7: past shows with footage and headliner (replaces Query 4)
SELECT * FROM `v_public_past_shows`;

-- Query 8: industry view of venues, including private columns
SELECT `venue_id`, `name`, `rate`, `tech_info`, `contact_info` FROM `v_industry_venues`;

-- Query 9: promoter roster summary view
SELECT * FROM `v_promoter_roster_summary` ORDER BY `promoter_name`, `artist_name`;
