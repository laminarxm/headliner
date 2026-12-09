-- =========================================================================
-- seed-data.sql - baseline demo dataset (Sprint 3 surrogate keys)
-- notes:
--   - Deterministic IDs keep test-permissions.sh predictable.
--   - Includes two distinct bands both named 'The Static' (artist_id 4 & 5)
--     to prove duplicate entity names are cleanly supported.
--   - For 800+ row analytics stress-testing, run seed-large.sql after this.
-- =========================================================================
USE showsdb;

-- Insert Venues
INSERT INTO `Venue` (`venue_id`, `name`, `address`, `tech_info`, `rate`, `hours`, `contact_info`, `capacity`, `liquor_19_plus`, `note`) VALUES
(1, 'Capital Ballroom', '858 Yates St, Victoria, BC', 'Full house PA, 32-ch digital desk', 1500.00, '19:00 - 02:00', 'booking@thecapitalballroom.com', 550, TRUE, 'Load-in via back alley'),
(2, 'Quadratic Sound', '655 Queens Ave, Victoria, BC', 'Quadraphonic sound system, backline available', 450.00, '18:00 - 23:30', 'info@quadraticsound.com', 150, FALSE, 'All-ages DIY community space');

-- Insert Artists (includes duplicate name test: two distinct bands named 'The Static')
INSERT INTO `Artist` (`artist_id`, `name`, `since`, `bio`, `bandcamp`, `contact_info`) VALUES
(1, 'The Beths', '2014-06-01', 'Four-piece indie rock band.', 'https://thebethsnz.bandcamp.com', 'mgmt@thebeths.com'),
(2, 'Frog Eyes', '2001-01-15', 'Victoria-based indie art-rock band.', 'https://frogeyes.bandcamp.com', 'carey@frogeyes.ca'),
(3, 'Bootlicker', '2018-03-10', 'Hardcore punk from coastal BC.', 'https://bootlicker.bandcamp.com', 'bootlickerhc@gmail.com'),
(4, 'The Static', '2019-04-01', 'Victoria post-punk trio.', 'https://thestaticvic.bandcamp.com', 'thestaticvic@gmail.com'),
(5, 'The Static', '2022-08-15', 'Vancouver synth-pop duo.', 'https://thestaticyvr.bandcamp.com', 'hello@thestaticyvr.ca');

-- Insert 4NF Artist Members & Genres
INSERT INTO `ArtistMember` (`artist_id`, `member_name`) VALUES
(1, 'Elizabeth Stokes'),
(1, 'Jonathan Pearce'),
(1, 'Benjamin Sinclair'),
(1, 'Tristan Deck'),
(2, 'Carey Mercer'),
(2, 'Melanie Campbell'),
(3, 'Liam Hughes'),
(4, 'Mina Park'),
(4, 'Devon Reed'),
(5, 'Tessa Lin'),
(5, 'Jordan Cole');

INSERT INTO `ArtistGenre` (`artist_id`, `genre`) VALUES
(1, 'Indie Rock'),
(1, 'Power Pop'),
(2, 'Indie Rock'),
(2, 'Art Rock'),
(3, 'Hardcore Punk'),
(3, 'D-Beat'),
(4, 'Post-Punk'),
(4, 'Noise Rock'),
(5, 'Synth Pop'),
(5, 'Dream Pop');

-- Insert Promoters & 4NF Promoter Genres
INSERT INTO `Promoter` (`promoter_id`, `name`, `since`, `bio`, `contact_info`) VALUES
(1, 'Atomique Productions', '2000-05-01', 'Independent concert and festival promoters.', 'info@atomiqueproductions.com'),
(2, 'Gigtoria Collective', '2021-09-01', 'DIY all-ages show bookings in Victoria.', 'gigtoria@protonmail.com');

INSERT INTO `PromoterGenre` (`promoter_id`, `genre`) VALUES
(1, 'Indie Rock'),
(1, 'Alternative'),
(2, 'Hardcore Punk'),
(2, 'Art Rock');

-- Insert Weak Entity Set: Shows
INSERT INTO `Shows` (`venue_id`, `date_time`, `name`, `all_ages`) VALUES
(1, '2027-11-15 20:00:00', 'The Beths Autumn Tour', FALSE),
(2, '2027-11-20 19:00:00', 'Island Punk & Art Showcase', TRUE),
(1, '2026-09-12 20:00:00', 'End of Summer Indie Night', FALSE);

-- Insert Subsets: UpcomingShow & PastShow
INSERT INTO `UpcomingShow` (`venue_id`, `date_time`, `ticket_link`, `price`) VALUES
(1, '2027-11-15 20:00:00', 'https://tickets.example.com/beths-vic', 35.00),
(2, '2027-11-20 19:00:00', 'https://tickets.example.com/quad-showcase', 15.00);

INSERT INTO `PastShow` (`venue_id`, `date_time`, `footage`) VALUES
(1, '2026-09-12 20:00:00', 'https://video.example.com/summer-indie-archive');

-- Insert Many-to-Many Relationships: PlaysAt, Books, Represents, Contact
INSERT INTO `PlaysAt` (`artist_id`, `venue_id`, `date_time`, `set_time`, `billing_order`) VALUES
(1, 1, '2027-11-15 20:00:00', '21:30:00', 1),
(2, 1, '2027-11-15 20:00:00', '20:30:00', 2),
(3, 2, '2027-11-20 19:00:00', '21:00:00', 1),
(2, 2, '2027-11-20 19:00:00', '19:45:00', 2),
(2, 1, '2026-09-12 20:00:00', '21:00:00', 1);

INSERT INTO `Books` (`promoter_id`, `venue_id`, `date_time`) VALUES
(1, 1, '2027-11-15 20:00:00'),
(1, 2, '2027-11-20 19:00:00'),
(2, 2, '2027-11-20 19:00:00'),
(1, 1, '2026-09-12 20:00:00');

INSERT INTO `Represents` (`artist_id`, `promoter_id`) VALUES
(1, 1),
(2, 1),
(3, 2);

INSERT INTO `Contact` (`promoter_id`, `venue_id`) VALUES
(1, 1),
(1, 2),
(2, 2);

-- Insert App Users and the entities they manage
INSERT INTO `AppUser` (`username`, `display_name`, `email`) VALUES
('alice', 'Alice (manages The Beths)', 'alice@gmail.com'),
('carey', 'Carey (manages Frog Eyes)', 'carey@frogeyes.ca'),
('pat', 'Pat (Atomique Productions)', 'pat@atomique.com'),
('gina', 'Gina (Gigtoria Collective)', 'gina@gigtoria.com'),
('vera', 'Vera (Capital Ballroom manager)', 'cap_ballroom_booking@hotmail.com'),
('quinn', 'Quinn (Quadratic Sound manager)',  'quinn_quad@yahoo.ca');

INSERT INTO `UserArtist` (`username`, `artist_id`) VALUES
('alice', 1),
('carey', 2);

INSERT INTO `UserPromoter` (`username`, `promoter_id`) VALUES
('pat',  1),
('gina', 2);

INSERT INTO `UserVenue` (`username`, `venue_id`) VALUES
('vera',  1),
('quinn', 2);
