-- =========================================================================
-- similar-artists.sql - "who is like whom" queries (Sprint 3 surrogate keys)
-- run order: after permissions.sql (it grants the view to the existing roles)
-- A. shared genres, with a size-adjusted score   (self-join + CTE + GROUP BY)
-- B. co-billing: who has played shows with whom  (self-join on the weak key)
-- C. degrees of separation                       (recursive CTE + window fn)
-- D. rank / next-show                            (window functions)
-- E. v_public_similar_artists                    (A as a view for everyone)
-- =========================================================================
USE showsdb;

-- A. Genre similarity. Jaccard score = shared genres / genres in either artist.
--    a.artist_id < b.artist_id lists each pair once.
WITH genre_counts AS (
    SELECT `artist_id`, COUNT(*) AS n FROM `ArtistGenre` GROUP BY `artist_id`
), shared AS (
    SELECT a.`artist_id` AS artist_a_id, b.`artist_id` AS artist_b_id, COUNT(*) AS shared_genres,
           GROUP_CONCAT(a.`genre` ORDER BY a.`genre` SEPARATOR ', ') AS genres
    FROM `ArtistGenre` a
    JOIN `ArtistGenre` b ON a.`genre` = b.`genre` AND a.`artist_id` < b.`artist_id`
    GROUP BY a.`artist_id`, b.`artist_id`
)
SELECT s.artist_a_id, aa.`name` AS artist_a,
       s.artist_b_id, ab.`name` AS artist_b,
       s.shared_genres, s.genres,
       ROUND(s.shared_genres / (ga.n + gb.n - s.shared_genres), 2) AS similarity
FROM shared s
JOIN genre_counts ga ON ga.`artist_id` = s.artist_a_id
JOIN genre_counts gb ON gb.`artist_id` = s.artist_b_id
JOIN `Artist` aa     ON aa.`artist_id` = s.artist_a_id
JOIN `Artist` ab     ON ab.`artist_id` = s.artist_b_id
ORDER BY similarity DESC, artist_a, artist_b;

-- B. Co-billing: pairs that have shared a show.
SELECT a.`artist_id` AS artist_id, aa.`name` AS artist,
       b.`artist_id` AS played_with_id, ab.`name` AS played_with,
       COUNT(*) AS shows_together, MAX(a.`date_time`) AS most_recent
FROM `PlaysAt` a
JOIN `PlaysAt` b ON  b.`venue_id`  = a.`venue_id`
                 AND b.`date_time` = a.`date_time`
                 AND b.`artist_id` <> a.`artist_id`
JOIN `Artist` aa ON aa.`artist_id` = a.`artist_id`
JOIN `Artist` ab ON ab.`artist_id` = b.`artist_id`
GROUP BY a.`artist_id`, aa.`name`, b.`artist_id`, ab.`name`
ORDER BY aa.`name`, shows_together DESC, ab.`name`;

-- C. Degrees of separation through shared bills, starting from artist_id = 1 ('The Beths').
--    Cycle checks use artist_id (`id_path`) so bands sharing a name never false-trigger.
WITH RECURSIVE cobill AS (
    SELECT DISTINCT a.`artist_id` AS x, b.`artist_id` AS y
    FROM `PlaysAt` a
    JOIN `PlaysAt` b ON  b.`venue_id`  = a.`venue_id`
                     AND b.`date_time` = a.`date_time`
                     AND b.`artist_id` <> a.`artist_id`
), reach AS (
    SELECT c.y AS artist_id,
           1 AS hops,
           CAST(CONCAT(',', 1, ',', c.y, ',') AS CHAR(500)) AS id_path,
           CAST(CONCAT(a0.`name`, ' > ', ay.`name`) AS CHAR(500)) AS path
    FROM cobill c
    JOIN `Artist` a0 ON a0.`artist_id` = 1
    JOIN `Artist` ay ON ay.`artist_id` = c.y
    WHERE c.x = 1
    UNION ALL
    SELECT c.y,
           r.hops + 1,
           CAST(CONCAT(r.id_path, c.y, ',') AS CHAR(500)),
           CAST(CONCAT(r.path, ' > ', ay.`name`) AS CHAR(500))
    FROM reach r
    JOIN cobill c    ON c.x = r.artist_id
    JOIN `Artist` ay ON ay.`artist_id` = c.y
    WHERE r.hops < 4
      AND LOCATE(CONCAT(',', c.y, ','), r.id_path) = 0
)
SELECT a.`artist_id`, a.`name` AS artist, t.hops AS degrees_of_separation, t.path
FROM (
    SELECT artist_id, hops, path,
           ROW_NUMBER() OVER (PARTITION BY artist_id ORDER BY hops, path) AS rn
    FROM reach
) t
JOIN `Artist` a ON a.`artist_id` = t.artist_id
WHERE t.rn = 1
ORDER BY t.hops, a.`name`;

-- D1. Rank artists by shows played at each venue.
SELECT v.`venue_id`, v.`name` AS `venue_name`,
       a.`artist_id`, a.`name` AS `artist_name`,
       COUNT(*) AS shows_played,
       RANK() OVER (PARTITION BY p.`venue_id` ORDER BY COUNT(*) DESC) AS venue_rank
FROM `PlaysAt` p
JOIN `Venue` v  ON v.`venue_id`  = p.`venue_id`
JOIN `Artist` a ON a.`artist_id` = p.`artist_id`
GROUP BY v.`venue_id`, v.`name`, a.`artist_id`, a.`name`
ORDER BY v.`name`, venue_rank, a.`name`;

-- D2. Each artist's show and the one after it.
SELECT a.`artist_id`, a.`name` AS `artist_name`, v.`name` AS `venue_name`, p.`date_time`,
       LEAD(p.`date_time`) OVER w AS next_show,
       DATEDIFF(LEAD(p.`date_time`) OVER w, p.`date_time`) AS days_until_next
FROM `PlaysAt` p
JOIN `Artist` a ON a.`artist_id` = p.`artist_id`
JOIN `Venue` v  ON v.`venue_id`  = p.`venue_id`
WINDOW w AS (PARTITION BY p.`artist_id` ORDER BY p.`date_time`)
ORDER BY a.`name`, a.`artist_id`, p.`date_time`;

-- E. Public "similar artists" view: every artist, who is similar, and how much.
CREATE OR REPLACE VIEW `v_public_similar_artists` AS
SELECT x.`artist_id` AS artist_id, ax.`name` AS artist,
       y.`artist_id` AS similar_artist_id, ay.`name` AS similar_artist,
       COUNT(*) AS shared_genres,
       GROUP_CONCAT(x.`genre` ORDER BY x.`genre` SEPARATOR ', ') AS genres
FROM `ArtistGenre` x
JOIN `ArtistGenre` y ON x.`genre` = y.`genre` AND x.`artist_id` <> y.`artist_id`
JOIN `Artist` ax     ON ax.`artist_id` = x.`artist_id`
JOIN `Artist` ay     ON ay.`artist_id` = y.`artist_id`
GROUP BY x.`artist_id`, ax.`name`, y.`artist_id`, ay.`name`;

GRANT SELECT ON `showsdb`.`v_public_similar_artists`
    TO 'fan_role','artist_role','promoter_role','venue_role';
