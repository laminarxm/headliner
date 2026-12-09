-- =========================================================================
-- user-views.sql (Sprint 3 surrogate keys)
-- 1. v_public_*   : for everyone (hides private rates, tech_info, contact_info)
-- 2. v_industry_* : for artists, promoters, venues (requires login)
-- 3. v_personal_* : for logged-in account (row-level security via current_app_user())
-- 4. v_promoter_roster_summary : promoter roster summary view
-- run order: after build-shows.sql and seed-data.sql
-- =========================================================================
USE showsdb;

DROP FUNCTION IF EXISTS `current_app_user`;
DELIMITER $$
CREATE FUNCTION `current_app_user`() RETURNS VARCHAR(32)
    NOT DETERMINISTIC NO SQL SQL SECURITY DEFINER
BEGIN
    RETURN SUBSTRING_INDEX(USER(), '@', 1);
END$$
DELIMITER ;


-- =========================================================================
-- PUBLIC VIEWS
-- =========================================================================
CREATE OR REPLACE VIEW `v_public_artists` AS
SELECT a.`artist_id`, a.`name`, a.`since`, a.`bio`, a.`bandcamp`,
       (SELECT GROUP_CONCAT(g.`genre` ORDER BY g.`genre` SEPARATOR ', ')
          FROM `ArtistGenre` g WHERE g.`artist_id` = a.`artist_id`)    AS `genres`,
       (SELECT GROUP_CONCAT(m.`member_name` ORDER BY m.`member_name` SEPARATOR ', ')
          FROM `ArtistMember` m WHERE m.`artist_id` = a.`artist_id`)   AS `members`
FROM `Artist` a;

CREATE OR REPLACE VIEW `v_public_venues` AS
SELECT `venue_id`, `name`, `address`, `hours`, `capacity`, `liquor_19_plus`
FROM `Venue`;

-- Implements the PublicShowCalendar view (joins Shows, UpcomingShow, Venue,
-- and PlaysAt while hiding private Venue.rate, Venue.tech_info, and
-- Artist.contact_info).
CREATE OR REPLACE VIEW `v_public_upcoming_shows` AS
SELECT s.`venue_id`, s.`name` AS `show_name`, v.`name` AS `venue_name`,
       v.`address`, s.`date_time`, s.`all_ages`, u.`price`, u.`ticket_link`,
       (SELECT GROUP_CONCAT(a.`name` ORDER BY p.`billing_order` SEPARATOR ', ')
          FROM `PlaysAt` p
          JOIN `Artist` a ON a.`artist_id` = p.`artist_id`
         WHERE p.`venue_id`  = s.`venue_id`
           AND p.`date_time` = s.`date_time`)                          AS `lineup`
FROM `Shows` s
JOIN `UpcomingShow` u ON u.`venue_id` = s.`venue_id` AND u.`date_time` = s.`date_time`
JOIN `Venue` v        ON v.`venue_id` = s.`venue_id`;

CREATE OR REPLACE VIEW `v_public_past_shows` AS
SELECT s.`venue_id`, s.`name` AS `show_name`, v.`name` AS `venue_name`, s.`date_time`,
       (SELECT a.`name`
          FROM `PlaysAt` p
          JOIN `Artist` a ON a.`artist_id` = p.`artist_id`
         WHERE p.`venue_id`      = s.`venue_id`
           AND p.`date_time`     = s.`date_time`
           AND p.`billing_order` = 1)                                  AS `headliner`,
       ps.`footage`
FROM `Shows` s
JOIN `PastShow` ps ON ps.`venue_id` = s.`venue_id` AND ps.`date_time` = s.`date_time`
JOIN `Venue` v     ON v.`venue_id`  = s.`venue_id`;


-- =========================================================================
-- INDUSTRY VIEWS
-- =========================================================================
CREATE OR REPLACE VIEW `v_industry_artists` AS
SELECT a.`artist_id`, a.`name`, a.`since`, a.`bio`, a.`bandcamp`, a.`contact_info`,
       (SELECT GROUP_CONCAT(g.`genre` ORDER BY g.`genre` SEPARATOR ', ')
          FROM `ArtistGenre` g WHERE g.`artist_id` = a.`artist_id`)    AS `genres`,
       (SELECT GROUP_CONCAT(m.`member_name` ORDER BY m.`member_name` SEPARATOR ', ')
          FROM `ArtistMember` m WHERE m.`artist_id` = a.`artist_id`)   AS `members`
FROM `Artist` a;

CREATE OR REPLACE VIEW `v_industry_promoters` AS
SELECT p.`promoter_id`, p.`name`, p.`since`, p.`bio`, p.`contact_info`,
       (SELECT GROUP_CONCAT(g.`genre` ORDER BY g.`genre` SEPARATOR ', ')
          FROM `PromoterGenre` g WHERE g.`promoter_id` = p.`promoter_id`) AS `genres`
FROM `Promoter` p;

CREATE OR REPLACE VIEW `v_industry_venues` AS
SELECT `venue_id`, `name`, `address`, `capacity`, `hours`, `liquor_19_plus`,
       `rate`, `tech_info`, `contact_info`, `note`
FROM `Venue`;

-- Aggregates represented artists' genres, members, past show counts, and
-- upcoming show counts per promoter.
CREATE OR REPLACE VIEW `v_promoter_roster_summary` AS
SELECT pr.`promoter_id`,
       pr.`name` AS `promoter_name`,
       a.`artist_id`,
       a.`name`  AS `artist_name`,
       a.`since`,
       a.`bandcamp`,
       (SELECT GROUP_CONCAT(g.`genre` ORDER BY g.`genre` SEPARATOR ', ')
          FROM `ArtistGenre` g
         WHERE g.`artist_id` = a.`artist_id`)                          AS `genres`,
       (SELECT GROUP_CONCAT(m.`member_name` ORDER BY m.`member_name` SEPARATOR ', ')
          FROM `ArtistMember` m
         WHERE m.`artist_id` = a.`artist_id`)                          AS `members`,
       (SELECT COUNT(*)
          FROM `PlaysAt` pa
          JOIN `PastShow` ps
            ON ps.`venue_id`  = pa.`venue_id`
           AND ps.`date_time` = pa.`date_time`
         WHERE pa.`artist_id` = a.`artist_id`)                         AS `past_show_count`,
       (SELECT COUNT(*)
          FROM `PlaysAt` pa
          JOIN `UpcomingShow` us
            ON us.`venue_id`  = pa.`venue_id`
           AND us.`date_time` = pa.`date_time`
         WHERE pa.`artist_id` = a.`artist_id`)                         AS `upcoming_show_count`
FROM `Represents` r
JOIN `Promoter` pr ON pr.`promoter_id` = r.`promoter_id`
JOIN `Artist` a    ON a.`artist_id`    = r.`artist_id`;


-- =========================================================================
-- PERSONAL VIEWS (Row-Level Security via current_app_user())
-- =========================================================================

-- ARTIST -------------------------------------------------------------------
CREATE OR REPLACE VIEW `v_personal_artist_profile` AS
SELECT `artist_id`, `name`, `since`, `bio`, `bandcamp`, `contact_info`
FROM `Artist`
WHERE `artist_id` IN (SELECT `artist_id` FROM `UserArtist`
                       WHERE `username` = `current_app_user`())
WITH CHECK OPTION;

CREATE OR REPLACE VIEW `v_personal_artist_shows` AS
SELECT p.`artist_id`, a.`name` AS `artist_name`, s.`name` AS `show_name`,
       s.`venue_id`, v.`name` AS `venue_name`, s.`date_time`,
       p.`set_time`, p.`billing_order`,
       u.`price`, u.`ticket_link`, ps.`footage`,
       CASE WHEN u.`venue_id`  IS NOT NULL THEN 'upcoming'
            WHEN ps.`venue_id` IS NOT NULL THEN 'past'
            ELSE 'unclassified' END                                    AS `status`
FROM `PlaysAt` p
JOIN `Artist` a             ON a.`artist_id`  = p.`artist_id`
JOIN `Shows` s              ON s.`venue_id`   = p.`venue_id` AND s.`date_time`  = p.`date_time`
JOIN `Venue` v              ON v.`venue_id`   = s.`venue_id`
LEFT JOIN `UpcomingShow` u  ON u.`venue_id`   = s.`venue_id` AND u.`date_time`  = s.`date_time`
LEFT JOIN `PastShow`     ps ON ps.`venue_id`  = s.`venue_id` AND ps.`date_time` = s.`date_time`
WHERE p.`artist_id` IN (SELECT `artist_id` FROM `UserArtist`
                         WHERE `username` = `current_app_user`());

-- PROMOTER -----------------------------------------------------------------
CREATE OR REPLACE VIEW `v_personal_promoter_profile` AS
SELECT `promoter_id`, `name`, `since`, `bio`, `contact_info`
FROM `Promoter`
WHERE `promoter_id` IN (SELECT `promoter_id` FROM `UserPromoter`
                         WHERE `username` = `current_app_user`())
WITH CHECK OPTION;

CREATE OR REPLACE VIEW `v_personal_promoter_roster` AS
SELECT *
FROM `v_promoter_roster_summary`
WHERE `promoter_id` IN (SELECT `promoter_id` FROM `UserPromoter`
                         WHERE `username` = `current_app_user`());

CREATE OR REPLACE VIEW `v_personal_bookings` AS
SELECT b.`promoter_id`, pr.`name` AS `promoter_name`, s.`name` AS `show_name`,
       s.`venue_id`, v.`name` AS `venue_name`, s.`date_time`,
       s.`all_ages`, u.`price`, u.`ticket_link`, ps.`footage`,
       CASE WHEN u.`venue_id`  IS NOT NULL THEN 'upcoming'
            WHEN ps.`venue_id` IS NOT NULL THEN 'past'
            ELSE 'unclassified' END                                    AS `status`,
       (SELECT GROUP_CONCAT(a.`name` ORDER BY p.`billing_order` SEPARATOR ', ')
          FROM `PlaysAt` p
          JOIN `Artist` a ON a.`artist_id` = p.`artist_id`
         WHERE p.`venue_id`  = s.`venue_id`
           AND p.`date_time` = s.`date_time`)                          AS `lineup`
FROM `Books` b
JOIN `Promoter` pr          ON pr.`promoter_id` = b.`promoter_id`
JOIN `Shows` s              ON s.`venue_id`     = b.`venue_id` AND s.`date_time`  = b.`date_time`
JOIN `Venue` v              ON v.`venue_id`     = s.`venue_id`
LEFT JOIN `UpcomingShow` u  ON u.`venue_id`     = s.`venue_id` AND u.`date_time`  = s.`date_time`
LEFT JOIN `PastShow`     ps ON ps.`venue_id`    = s.`venue_id` AND ps.`date_time` = s.`date_time`
WHERE b.`promoter_id` IN (SELECT `promoter_id` FROM `UserPromoter`
                           WHERE `username` = `current_app_user`());

-- VENUE MANAGER ------------------------------------------------------------
CREATE OR REPLACE VIEW `v_personal_venue_profile` AS
SELECT `venue_id`, `name`, `address`, `tech_info`, `rate`, `hours`, `contact_info`,
       `capacity`, `liquor_19_plus`, `note`
FROM `Venue`
WHERE `venue_id` IN (SELECT `venue_id` FROM `UserVenue`
                      WHERE `username` = `current_app_user`())
WITH CHECK OPTION;

CREATE OR REPLACE VIEW `v_personal_venue_shows` AS
SELECT s.`venue_id`, v.`name` AS `venue_name`, v.`rate`, s.`name` AS `show_name`,
       s.`date_time`, s.`all_ages`, u.`price`, u.`ticket_link`, ps.`footage`,
       CASE WHEN u.`venue_id`  IS NOT NULL THEN 'upcoming'
            WHEN ps.`venue_id` IS NOT NULL THEN 'past'
            ELSE 'unclassified' END                                    AS `status`,
       (SELECT GROUP_CONCAT(pr.`name` ORDER BY pr.`name` SEPARATOR ', ')
          FROM `Books` b
          JOIN `Promoter` pr ON pr.`promoter_id` = b.`promoter_id`
         WHERE b.`venue_id`  = s.`venue_id`
           AND b.`date_time` = s.`date_time`)                          AS `promoters`,
       (SELECT GROUP_CONCAT(a.`name` ORDER BY p.`billing_order` SEPARATOR ', ')
          FROM `PlaysAt` p
          JOIN `Artist` a ON a.`artist_id` = p.`artist_id`
         WHERE p.`venue_id`  = s.`venue_id`
           AND p.`date_time` = s.`date_time`)                          AS `lineup`
FROM `Shows` s
JOIN `Venue` v              ON v.`venue_id`  = s.`venue_id`
LEFT JOIN `UpcomingShow` u  ON u.`venue_id`  = s.`venue_id` AND u.`date_time`  = s.`date_time`
LEFT JOIN `PastShow`     ps ON ps.`venue_id` = s.`venue_id` AND ps.`date_time` = s.`date_time`
WHERE s.`venue_id` IN (SELECT `venue_id` FROM `UserVenue`
                        WHERE `username` = `current_app_user`());
