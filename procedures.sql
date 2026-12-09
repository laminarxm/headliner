-- -------------------------------------------------------------------------
-- procedures.sql - controlled write paths, business-rule triggers, and
-- scheduled archival (Sprint 3 Final)
-- run order: after build-shows.sql, seed-data.sql, and user-views.sql
-- -------------------------------------------------------------------------
USE `showsdb`;

DROP TRIGGER IF EXISTS `trg_shows_age_check_insert`;
DROP TRIGGER IF EXISTS `trg_shows_age_check_update`;
DROP TRIGGER IF EXISTS `trg_venue_age_check_update`;
DROP TRIGGER IF EXISTS `trg_upcoming_no_past_overlap`;
DROP PROCEDURE IF EXISTS `add_show`;
DROP PROCEDURE IF EXISTS `add_artist_to_lineup`;
DROP PROCEDURE IF EXISTS `archive_past_shows`;
DROP EVENT IF EXISTS `ev_archive_past_shows`;

DELIMITER $$

-- -------------------------------------------------------------------------
-- TRIGGERS: Cross-table business rules that SQL CHECK constraints cannot express
-- -------------------------------------------------------------------------

-- Enforce age-restriction consistency between Venue.liquor_19_plus and Shows.all_ages:
-- A 19+ liquor-licensed venue cannot host an all-ages show.
CREATE TRIGGER `trg_shows_age_check_insert`
BEFORE INSERT ON `Shows`
FOR EACH ROW
BEGIN
    DECLARE v_liquor BOOLEAN DEFAULT FALSE;
    SELECT `liquor_19_plus` INTO v_liquor
      FROM `Venue`
     WHERE `venue_id` = NEW.`venue_id`;

    IF v_liquor = TRUE AND NEW.`all_ages` = TRUE THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Age restriction conflict: a 19+ liquor-licensed venue cannot host an all-ages show';
    END IF;
END$$

CREATE TRIGGER `trg_shows_age_check_update`
BEFORE UPDATE ON `Shows`
FOR EACH ROW
BEGIN
    DECLARE v_liquor BOOLEAN DEFAULT FALSE;
    SELECT `liquor_19_plus` INTO v_liquor
      FROM `Venue`
     WHERE `venue_id` = NEW.`venue_id`;

    IF v_liquor = TRUE AND NEW.`all_ages` = TRUE THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Age restriction conflict: a 19+ liquor-licensed venue cannot host an all-ages show';
    END IF;
END$$

-- Close the Venue-side loophole: block switching a venue to 19+ while
-- upcoming all-ages shows remain scheduled (historical PastShow records are preserved).
CREATE TRIGGER `trg_venue_age_check_update`
BEFORE UPDATE ON `Venue`
FOR EACH ROW
BEGIN
    IF OLD.`liquor_19_plus` = FALSE AND NEW.`liquor_19_plus` = TRUE THEN
        IF EXISTS (
            SELECT 1
              FROM `Shows` s
              JOIN `UpcomingShow` u
                ON u.`venue_id`  = s.`venue_id`
               AND u.`date_time` = s.`date_time`
             WHERE s.`venue_id` = NEW.`venue_id`
               AND s.`all_ages` = TRUE
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Age restriction conflict: cannot set venue to 19+ while upcoming all-ages shows are scheduled';
        END IF;
    END IF;
END$$

-- Enforce disjointness: a show already archived in PastShow cannot be re-added
-- as an UpcomingShow.
CREATE TRIGGER `trg_upcoming_no_past_overlap`
BEFORE INSERT ON `UpcomingShow`
FOR EACH ROW
BEGIN
    IF EXISTS (SELECT 1 FROM `PastShow`
                WHERE `venue_id`  = NEW.`venue_id`
                  AND `date_time` = NEW.`date_time`) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Disjoint subclass violation: show already exists in PastShow';
    END IF;
END$$

-- -------------------------------------------------------------------------
-- add_show: create a new UPCOMING show atomically (Shows + UpcomingShow +
-- optionally Books). Pass p_promoter_id to book it as that promoter (caller
-- must manage that promoter), or NULL to add it as manager of the venue.
-- -------------------------------------------------------------------------
CREATE PROCEDURE `add_show`(
    IN p_venue_id    INT UNSIGNED,
    IN p_when        DATETIME,
    IN p_name        VARCHAR(150),
    IN p_all_ages    BOOLEAN,
    IN p_price       DECIMAL(8,2),
    IN p_ticket_link VARCHAR(255),
    IN p_promoter_id INT UNSIGNED
)
SQL SECURITY DEFINER
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF NOT EXISTS (SELECT 1 FROM `Venue` WHERE `venue_id` = p_venue_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'add_show: no such venue';
    END IF;

    IF p_when <= NOW() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'add_show: date_time must be in the future';
    END IF;

    IF p_promoter_id IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM `UserPromoter`
                        WHERE `username`    = `current_app_user`()
                          AND `promoter_id` = p_promoter_id) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'add_show: you do not manage that promoter';
        END IF;
    ELSEIF NOT EXISTS (SELECT 1 FROM `UserVenue`
                        WHERE `username` = `current_app_user`()
                          AND `venue_id` = p_venue_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'add_show: you do not manage that venue';
    END IF;

    START TRANSACTION;
        INSERT INTO `Shows` (`venue_id`, `date_time`, `name`, `all_ages`)
        VALUES (p_venue_id, p_when, p_name, p_all_ages);

        INSERT INTO `UpcomingShow` (`venue_id`, `date_time`, `ticket_link`, `price`)
        VALUES (p_venue_id, p_when, p_ticket_link, IFNULL(p_price, 0.00));

        IF p_promoter_id IS NOT NULL THEN
            INSERT INTO `Books` (`promoter_id`, `venue_id`, `date_time`)
            VALUES (p_promoter_id, p_venue_id, p_when);
        END IF;
    COMMIT;
END$$

-- -------------------------------------------------------------------------
-- add_artist_to_lineup: put an artist on an UPCOMING show. Allowed for the
-- manager of the venue, or a promoter who is booking that show.
-- -------------------------------------------------------------------------
CREATE PROCEDURE `add_artist_to_lineup`(
    IN p_venue_id      INT UNSIGNED,
    IN p_when          DATETIME,
    IN p_artist_id     INT UNSIGNED,
    IN p_set_time      TIME,
    IN p_billing_order INT UNSIGNED
)
SQL SECURITY DEFINER
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF NOT EXISTS (SELECT 1 FROM `Artist` WHERE `artist_id` = p_artist_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'add_artist_to_lineup: no such artist';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `UpcomingShow`
                    WHERE `venue_id` = p_venue_id AND `date_time` = p_when) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'add_artist_to_lineup: no such upcoming show';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `UserVenue`
                    WHERE `username` = `current_app_user`() AND `venue_id` = p_venue_id)
       AND NOT EXISTS (SELECT 1
                         FROM `Books` b
                         JOIN `UserPromoter` up ON up.`promoter_id` = b.`promoter_id`
                        WHERE up.`username` = `current_app_user`()
                          AND b.`venue_id`  = p_venue_id
                          AND b.`date_time` = p_when) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'add_artist_to_lineup: you do not manage this venue or book this show';
    END IF;

    START TRANSACTION;
        INSERT INTO `PlaysAt` (`artist_id`, `venue_id`, `date_time`, `set_time`, `billing_order`)
        VALUES (p_artist_id, p_venue_id, p_when, p_set_time, p_billing_order);
    COMMIT;
END$$

-- -------------------------------------------------------------------------
-- archive_past_shows: replaces the "becomes" diamond in the ER diagram.
-- Moves every show whose date has passed from UpcomingShow to PastShow.
-- Admin-only (no role is granted EXECUTE); also run daily by the event below.
-- -------------------------------------------------------------------------
CREATE PROCEDURE `archive_past_shows`()
BEGIN
    DECLARE v_moved INT DEFAULT 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        INSERT INTO `PastShow` (`venue_id`, `date_time`)
        SELECT `venue_id`, `date_time` FROM `UpcomingShow` WHERE `date_time` < NOW();
        SET v_moved = ROW_COUNT();

        DELETE FROM `UpcomingShow` WHERE `date_time` < NOW();
    COMMIT;

    SELECT v_moved AS `shows_archived`;
END$$

DELIMITER ;

-- Runs the archive once a day. Needs:  SET GLOBAL event_scheduler = ON;
CREATE EVENT `ev_archive_past_shows`
    ON SCHEDULE EVERY 1 DAY
    DO CALL `archive_past_shows`();
