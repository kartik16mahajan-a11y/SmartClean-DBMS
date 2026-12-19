-- SmartClean DBMS Project: Phase 3 and Phase 4
-- Run once on a fresh MySQL 8.0 database. Existing smartclean tables are not dropped.
-- Phase 3: schema, views, triggers and sample data

CREATE DATABASE IF NOT EXISTS smartclean;
USE smartclean;

CREATE TABLE Citizen (
    citizen_id         INT UNSIGNED    PRIMARY KEY AUTO_INCREMENT,
    first_name         VARCHAR(60)     NOT NULL,
    last_name          VARCHAR(60)     NOT NULL,
    phone              VARCHAR(15)     NULL UNIQUE,
    email              VARCHAR(254)    NULL UNIQUE,
    registration_date DATE             NOT NULL DEFAULT (CURRENT_DATE)
);

CREATE TABLE Complaint_Category (
    category_id       INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    category_name     VARCHAR(80)   NOT NULL UNIQUE,
    description       VARCHAR(255) NULL,
    default_sla_hours SMALLINT UNSIGNED NOT NULL,
    active_flag       BOOLEAN       NOT NULL DEFAULT TRUE,
    CONSTRAINT chk_category_sla CHECK (default_sla_hours > 0)
);

CREATE TABLE Ward (
    ward_id     INT UNSIGNED     PRIMARY KEY AUTO_INCREMENT,
    ward_code   VARCHAR(20)      NOT NULL UNIQUE,
    ward_name   VARCHAR(100)     NOT NULL,
    zone_name   VARCHAR(100)     NOT NULL,
    active_flag BOOLEAN          NOT NULL DEFAULT TRUE
);

CREATE TABLE Location (
    location_id       INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    building_house_no VARCHAR(50)   NULL,
    street_road       VARCHAR(100) NOT NULL,
    locality_area     VARCHAR(100) NOT NULL,
    landmark          VARCHAR(100) NULL,
    pin_code          CHAR(6)       NOT NULL,
    latitude          DECIMAL(9,6) NOT NULL,
    longitude         DECIMAL(9,6) NOT NULL,
    ward_id           INT UNSIGNED NOT NULL,
    CONSTRAINT fk_location_ward FOREIGN KEY (ward_id) REFERENCES Ward(ward_id),
    CONSTRAINT chk_location_pin CHECK (pin_code REGEXP '^[1-9][0-9]{5}$'),
    CONSTRAINT chk_location_lat CHECK (latitude BETWEEN -90 AND 90),
    CONSTRAINT chk_location_lon CHECK (longitude BETWEEN -180 AND 180)
);

CREATE TABLE Field_Officer (
    officer_id        INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    employee_code     VARCHAR(20)   NOT NULL UNIQUE,
    full_name         VARCHAR(120) NOT NULL,
    designation       VARCHAR(80)   NOT NULL,
    phone             VARCHAR(15)   NOT NULL,
    employment_status ENUM('Active','Inactive','Suspended') NOT NULL DEFAULT 'Active',
    ward_id           INT UNSIGNED NOT NULL,
    CONSTRAINT fk_officer_ward FOREIGN KEY (ward_id) REFERENCES Ward(ward_id)
);

CREATE TABLE Complaint (
    complaint_id     INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    reported_at      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    description      TEXT          NOT NULL,
    priority         ENUM('Low','Medium','High') NOT NULL DEFAULT 'Medium',
    complaint_status ENUM('Open','Assigned','On-the-Job','Resolved',
                          'Re-opened','Rejected') NOT NULL DEFAULT 'Open',
    resolved_at      DATETIME      NULL,
    citizen_id       INT UNSIGNED NOT NULL,
    category_id      INT UNSIGNED NOT NULL,
    location_id      INT UNSIGNED NOT NULL,
    CONSTRAINT fk_complaint_citizen FOREIGN KEY (citizen_id) REFERENCES Citizen(citizen_id),
    CONSTRAINT fk_complaint_category FOREIGN KEY (category_id) REFERENCES Complaint_Category(category_id),
    CONSTRAINT fk_complaint_location FOREIGN KEY (location_id) REFERENCES Location(location_id),
    CONSTRAINT chk_complaint_resolved
        CHECK (complaint_status <> 'Resolved' OR resolved_at IS NOT NULL),
    CONSTRAINT chk_complaint_dates
        CHECK (resolved_at IS NULL OR resolved_at >= reported_at)
);

CREATE TABLE Complaint_Photo (
    photo_id     INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    complaint_id INT UNSIGNED NOT NULL,
    photo_url    VARCHAR(500) NOT NULL,
    CONSTRAINT fk_photo_complaint FOREIGN KEY (complaint_id)
        REFERENCES Complaint(complaint_id) ON DELETE CASCADE
);

-- Weak entity: owned by Complaint
CREATE TABLE Status_Update (
    complaint_id        INT UNSIGNED      NOT NULL,
    update_sequence     SMALLINT UNSIGNED NOT NULL,
    updated_at          DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP,
    old_status          ENUM('Open','Assigned','On-the-Job','Resolved',
                             'Re-opened','Rejected') NULL,
    new_status          ENUM('Open','Assigned','On-the-Job','Resolved',
                             'Re-opened','Rejected') NOT NULL,
    comment             VARCHAR(500)      NULL,
    resolution_evidence VARCHAR(500)      NULL,
    PRIMARY KEY (complaint_id, update_sequence),
    CONSTRAINT fk_update_complaint FOREIGN KEY (complaint_id)
        REFERENCES Complaint(complaint_id) ON DELETE CASCADE,
    CONSTRAINT chk_update_seq CHECK (update_sequence > 0),
    CONSTRAINT chk_update_evidence
        CHECK (new_status <> 'Resolved' OR resolution_evidence IS NOT NULL)
);

-- M:N relationship R6 (Field Officer handles Complaint)
CREATE TABLE Officer_Assignment (
    assignment_id     INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    officer_id        INT UNSIGNED NOT NULL,
    complaint_id      INT UNSIGNED NOT NULL,
    assignment_start DATETIME       NOT NULL,
    assignment_end    DATETIME      NULL,
    assignment_status ENUM('Active','Completed','Transferred') NOT NULL DEFAULT 'Active',
    assignment_role   ENUM('Primary','Supporting','Escalation') NOT NULL DEFAULT 'Primary',
    CONSTRAINT fk_assign_officer   FOREIGN KEY (officer_id)   REFERENCES Field_Officer(officer_id),
    CONSTRAINT fk_assign_complaint FOREIGN KEY (complaint_id) REFERENCES Complaint(complaint_id),
    CONSTRAINT chk_assign_dates
        CHECK (assignment_end IS NULL OR assignment_end >= assignment_start)
);

CREATE TABLE Vehicle (
    vehicle_id      INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    registration_no VARCHAR(20)   NOT NULL UNIQUE,
    vehicle_type    VARCHAR(50)   NOT NULL,
    capacity_kg     DECIMAL(10,2) NOT NULL,
    fuel_type       ENUM('Diesel','Petrol','CNG','Electric') NOT NULL,
    current_status ENUM('Available','Assigned','Maintenance','Retired')
                    NOT NULL DEFAULT 'Available',
    CONSTRAINT chk_vehicle_capacity CHECK (capacity_kg > 0)
);

CREATE TABLE Collection_Route (
    route_id     INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    route_code   VARCHAR(20)    NOT NULL UNIQUE,

     route_name   VARCHAR(100) NOT NULL,
     start_time   TIME          NOT NULL,
     end_time     TIME          NOT NULL,
     route_status ENUM('Active','Inactive') NOT NULL DEFAULT 'Active',
     CONSTRAINT chk_route_times CHECK (end_time > start_time)
);

-- Multivalued attribute ServiceDays
CREATE TABLE Route_Service_Day (
    route_id    INT UNSIGNED NOT NULL,
    service_day ENUM('Mon','Tue','Wed','Thu','Fri','Sat','Sun') NOT NULL,
    PRIMARY KEY (route_id, service_day),
    CONSTRAINT fk_serviceday_route FOREIGN KEY (route_id)
        REFERENCES Collection_Route(route_id) ON DELETE CASCADE
);

CREATE TABLE Waste_Bin (
    bin_id            INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    bin_code          VARCHAR(20)   NOT NULL UNIQUE,
    bin_type          VARCHAR(50)   NOT NULL,
    capacity_litres   INT UNSIGNED NOT NULL,
    installation_date DATE          NOT NULL,
    bin_status        ENUM('Active','Damaged','Removed','Inactive') NOT NULL DEFAULT 'Active',
    location_id       INT UNSIGNED NOT NULL,
    CONSTRAINT fk_bin_location FOREIGN KEY (location_id) REFERENCES Location(location_id),
    CONSTRAINT chk_bin_capacity CHECK (capacity_litres > 0)
);

-- M:N relationship R8 (Collection Route services Waste Bin)
CREATE TABLE Route_Bin (
    route_id          INT UNSIGNED       NOT NULL,
    bin_id            INT UNSIGNED       NOT NULL,
    service_sequence SMALLINT UNSIGNED NOT NULL,
    planned_frequency VARCHAR(30)        NOT NULL,
    last_serviced_at DATETIME            NULL,
    PRIMARY KEY (route_id, bin_id),
    CONSTRAINT uq_route_sequence UNIQUE (route_id, service_sequence),
    CONSTRAINT fk_routebin_route FOREIGN KEY (route_id) REFERENCES Collection_Route(route_id),
    CONSTRAINT fk_routebin_bin    FOREIGN KEY (bin_id)  REFERENCES Waste_Bin(bin_id),
    CONSTRAINT chk_routebin_seq CHECK (service_sequence > 0)
);

CREATE TABLE Disposal_Facility (
    facility_id         INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    facility_code       VARCHAR(20)   NOT NULL UNIQUE,
    facility_name       VARCHAR(120) NOT NULL,
    facility_type       ENUM('Transfer Station','Material Recovery Facility',
                             'Composting Facility','Sanitary Landfill') NOT NULL,
    capacity_per_day_kg DECIMAL(12,2) NOT NULL,
    address             VARCHAR(255) NOT NULL,
    facility_status     ENUM('Active','Inactive') NOT NULL DEFAULT 'Active',
    CONSTRAINT chk_facility_capacity CHECK (capacity_per_day_kg > 0)
);

CREATE TABLE Collection_Trip (
    trip_id            INT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
    trip_date          DATE          NOT NULL,
    start_time         TIME          NOT NULL,
    end_time           TIME          NULL,
    start_odometer     DECIMAL(9,1) NOT NULL,
    end_odometer       DECIMAL(9,1) NULL,
    trip_status        ENUM('Planned','In Progress','Delivered','Cancelled')
                       NOT NULL DEFAULT 'Planned',
    vehicle_id         INT UNSIGNED NOT NULL,
    route_id           INT UNSIGNED NOT NULL,
    facility_id        INT UNSIGNED NOT NULL,
    -- relationship attributes of R12 (1:M, so stored on the M side)
    receipt_time       DATETIME      NULL,
    received_weight_kg DECIMAL(10,2) NULL,
    acceptance_status ENUM('Pending','Accepted','Partially Accepted','Rejected')
                       NOT NULL DEFAULT 'Pending',
    CONSTRAINT fk_trip_vehicle FOREIGN KEY (vehicle_id) REFERENCES Vehicle(vehicle_id),
    CONSTRAINT fk_trip_route    FOREIGN KEY (route_id)    REFERENCES Collection_Route(route_id),
    CONSTRAINT fk_trip_facility FOREIGN KEY (facility_id) REFERENCES Disposal_Facility(facility_id),
    CONSTRAINT chk_trip_times CHECK (end_time IS NULL OR end_time >= start_time),
    CONSTRAINT chk_trip_odometer
        CHECK (start_odometer >= 0 AND (end_odometer IS NULL OR end_odometer >= start_odometer)),
    CONSTRAINT chk_trip_received CHECK (received_weight_kg IS NULL OR received_weight_kg >= 0),
    CONSTRAINT chk_trip_delivered
        CHECK (trip_status <> 'Delivered' OR receipt_time IS NOT NULL)
);

-- M:N relationship R11 (Collection Trip empties Waste Bin)
CREATE TABLE Trip_Bin_Pickup (
    trip_id             INT UNSIGNED NOT NULL,
    bin_id              INT UNSIGNED NOT NULL,
    pickup_time         DATETIME      NOT NULL,
    collected_weight_kg DECIMAL(10,2) NOT NULL,

     waste_type_mix      VARCHAR(100) NULL,
     overflow_flag       BOOLEAN       NOT NULL DEFAULT FALSE,
     PRIMARY KEY (trip_id, bin_id),
     CONSTRAINT fk_pickup_trip FOREIGN KEY (trip_id) REFERENCES Collection_Trip(trip_id),
     CONSTRAINT fk_pickup_bin FOREIGN KEY (bin_id) REFERENCES Waste_Bin(bin_id),
     CONSTRAINT chk_pickup_weight CHECK (collected_weight_kg >= 0)
);

-- Derived attributes (not stored)
CREATE VIEW v_complaint_resolution AS
SELECT complaint_id, reported_at, resolved_at,
       TIMESTAMPDIFF(HOUR, reported_at, resolved_at) AS resolution_time_hours
FROM Complaint
WHERE resolved_at IS NOT NULL;

CREATE VIEW v_trip_total_weight AS
SELECT t.trip_id, t.trip_date,
       COALESCE(SUM(p.collected_weight_kg), 0) AS total_collected_weight_kg
FROM Collection_Trip AS t
LEFT JOIN Trip_Bin_Pickup AS p ON p.trip_id = t.trip_id
GROUP BY t.trip_id, t.trip_date;

-- Rules that depend on other rows or tables are enforced with triggers
DELIMITER $$

CREATE TRIGGER trg_update_reopen_rule
BEFORE INSERT ON Status_Update
FOR EACH ROW
BEGIN
    IF NEW.new_status = 'Re-opened' AND NOT EXISTS (
        SELECT 1 FROM Status_Update
        WHERE complaint_id = NEW.complaint_id AND new_status = 'Resolved') THEN
        SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'A complaint can be re-opened only after it was Resolved';
    END IF;
END$$

CREATE TRIGGER trg_trip_resource_rule
BEFORE INSERT ON Collection_Trip
FOR EACH ROW
BEGIN
    IF (SELECT current_status FROM Vehicle WHERE vehicle_id = NEW.vehicle_id)
           IN ('Retired','Maintenance') THEN
        SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Retired or Maintenance vehicle cannot be used for a new trip';
    END IF;
    IF (SELECT facility_status FROM Disposal_Facility WHERE facility_id = NEW.facility_id)
           = 'Inactive' THEN
        SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Inactive facility cannot receive a new trip';
    END IF;
END$$

DELIMITER ;

-- Phase 3 sample records

INSERT INTO Ward (ward_id, ward_code, ward_name, zone_name, active_flag) VALUES
    (1, 'W-01', 'Civil Lines', 'Central', TRUE),
    (2, 'W-02', 'Model Town', 'North', TRUE),
    (3, 'W-03', 'Railway Colony', 'East', TRUE),
    (4, 'W-04', 'Old Market', 'Central', TRUE),
    (5, 'W-05', 'Industrial Area', 'South', TRUE),
    (6, 'W-06', 'New Extension', 'West', FALSE);

INSERT INTO Complaint_Category (category_id, category_name, description, default_sla_hours, active_flag)
VALUES
    (1, 'Garbage Dump', 'Garbage dumped in an open public space', 12, TRUE),
    (2, 'Dustbin Not Cleaned', 'Public dustbin left uncleared', 12, TRUE),
    (3, 'Garbage Vehicle Not Arrived', 'Scheduled collection vehicle did not visit', 12, TRUE),
    (4, 'Sweeping Not Done', 'Road or lane not swept', 24, TRUE),
    (5, 'Dead Animals', 'Carcass lying on a public road', 48, TRUE),
    (6, 'Public Toilet Cleaning', 'Community toilet not cleaned', 24, TRUE);

INSERT INTO Citizen (citizen_id, first_name, last_name, phone, email, registration_date) VALUES
    (1, 'Aarav', 'Sharma', '9876510021', 'aarav.sharma@mailpost.in', '2025-11-03'),
    (2, 'Neha', 'Kapoor', '9876510142', 'neha.kapoor@mailpost.in', '2025-12-18'),
    (3, 'Rohit', 'Verma', '9876510263', NULL, '2026-01-09'),
    (4, 'Simran', 'Kaur', NULL, 'simran.kaur@mailpost.in', '2026-01-27'),
    (5, 'Manoj', 'Yadav', '9876510385', 'manoj.yadav@mailpost.in', '2026-02-14'),
    (6, 'Pooja', 'Nair', '9876510406', 'pooja.nair@mailpost.in', '2026-03-02'),
    (7, 'Harpreet', 'Singh', '9876510527', 'harpreet.singh@mailpost.in', '2026-03-21');

INSERT INTO Location (location_id, building_house_no, street_road, locality_area, landmark, pin_code,
latitude, longitude, ward_id) VALUES
    (1, 'H-14', 'Mall Road', 'Civil Lines', 'Opposite District Court', '141001', 30.910200, 75.852100, 1),
    (2, NULL, 'Park Street', 'Civil Lines', 'Beside Rose Garden', '141001', 30.912500, 75.849800, 1),
    (3, 'B-27', 'Sector 3 Main Road', 'Model Town', 'Near Community Hall', '141002', 30.928800, 75.873400,
2),
    (4, '22', 'Station Road', 'Railway Colony', 'Near Level Crossing', '141003', 30.896500, 75.884700, 3),
    (5, NULL, 'Chowk Bazaar Lane', 'Old Market', 'Near Clock Tower', '141008', 30.905100, 75.858200, 4),
    (6, 'Plot 118', 'Focal Point Phase 2', 'Industrial Area', 'Behind Weigh Bridge', '141010', 30.874200,
75.891300, 5),
    (7, '9', 'Gandhi Marg', 'Model Town', 'Near Water Tank', '141002', 30.931400, 75.876900, 2),
    (8, NULL, 'Canal Road', 'Railway Colony', 'Near Bus Stop', '141003', 30.892100, 75.881000, 3),
    (9, 'S-5', 'Temple Road', 'Old Market', 'Near Hanuman Mandir', '141008', 30.906700, 75.860400, 4),
    (10, NULL, 'Ring Road', 'New Extension', 'Near Petrol Pump', '141012', 30.940000, 75.830000, 6);

INSERT INTO Field_Officer (officer_id, employee_code, full_name, designation, phone, employment_status,
ward_id) VALUES
    (1, 'EMP-1001', 'Sunil Arora', 'Sanitary Inspector', '9811100101', 'Active', 1),
    (2, 'EMP-1002', 'Kavita Mehra', 'Sanitary Inspector', '9811100202', 'Active', 2),
    (3, 'EMP-1003', 'Deepak Chauhan', 'Ward Supervisor', '9811100303', 'Active', 3),
    (4, 'EMP-1004', 'Ritu Bansal', 'Sanitary Engineer', '9811100404', 'Active', 4),
    (5, 'EMP-1005', 'Balwinder Gill', 'Sanitary Inspector', '9811100505', 'Suspended', 5),
    (6, 'EMP-1006', 'Anjali Thakur', 'Ward Supervisor', '9811100606', 'Active', 5);

INSERT INTO Complaint (complaint_id, reported_at, description, priority, complaint_status, resolved_at,
citizen_id, category_id, location_id) VALUES
    (1, '2026-04-02 08:15:00', 'Garbage heaped near the court boundary wall for three days', 'High',
'Resolved', '2026-04-02 17:40:00', 1, 1, 1),
    (2, '2026-04-03 09:30:00', 'Public dustbin overflowing and not cleared since Monday', 'Medium',
'Resolved', '2026-04-04 11:10:00', 2, 2, 3),
    (3, '2026-04-05 07:50:00', 'Collection vehicle did not arrive in the lane this morning', 'Medium',
'On-the-Job', NULL, 3, 3, 4),
    (4, '2026-04-06 10:05:00', 'Road in front of the market not swept for two days', 'Low', 'Assigned',
NULL, 4, 4, 5),
    (5, '2026-04-07 14:20:00', 'Dead dog on the roadside near the water tank', 'High', 'Resolved', '2026-04-08 09:00:00', 5, 5, 7),
    (6, '2026-04-08 16:45:00', 'Community toilet blocked and unclean', 'Medium', 'Re-opened', NULL, 6, 6,
9),
    (7, '2026-04-09 11:30:00', 'Garbage pile reported inside a private plot', 'Low', 'Rejected', NULL, 1,
1, 6),
    (8, '2026-04-10 06:55:00', 'Dustbin near the canal bridge not cleaned', 'Low', 'Open', NULL, 2, 2, 8),
    (9, '2026-04-11 13:10:00', 'Garbage dumped beside the park fence', 'Medium', 'Open', NULL, 3, 1, 2);

INSERT INTO Complaint_Photo (photo_id, complaint_id, photo_url) VALUES

    (1, 1, 'evidence/c001_before_1.jpg'),
    (2, 1, 'evidence/c001_before_2.jpg'),
    (3, 2, 'evidence/c002_before_1.jpg'),
    (4, 3, 'evidence/c003_before_1.jpg'),
    (5, 4, 'evidence/c004_before_1.jpg'),
    (6, 5, 'evidence/c005_before_1.jpg'),
    (7, 6, 'evidence/c006_before_1.jpg'),
    (8, 6, 'evidence/c006_before_2.jpg'),
    (9, 7, 'evidence/c007_before_1.jpg'),
    (10, 8, 'evidence/c008_before_1.jpg'),
    (11, 9, 'evidence/c009_before_1.jpg');

INSERT INTO Status_Update (complaint_id, update_sequence, updated_at, old_status, new_status, comment,
resolution_evidence) VALUES
    (1, 1, '2026-04-02 08:15:00', NULL, 'Open', 'Complaint registered', NULL),
    (1, 2, '2026-04-02 08:50:00', 'Open', 'Assigned', 'Assigned to ward sanitary inspector', NULL),
    (1, 3, '2026-04-02 09:20:00', 'Assigned', 'On-the-Job', 'Cleaning team dispatched', NULL),
    (1, 4, '2026-04-02 17:40:00', 'On-the-Job', 'Resolved', 'Waste lifted and area cleaned',
'evidence/c001_after_1.jpg'),
    (2, 1, '2026-04-03 09:30:00', NULL, 'Open', 'Complaint registered', NULL),
    (2, 2, '2026-04-03 10:15:00', 'Open', 'Assigned', 'Assigned to ward sanitary inspector', NULL),
    (2, 3, '2026-04-04 08:00:00', 'Assigned', 'On-the-Job', 'Escalated to ward supervisor', NULL),
    (2, 4, '2026-04-04 11:10:00', 'On-the-Job', 'Resolved', 'Dustbin emptied and lane cleaned',
'evidence/c002_after_1.jpg'),
    (3, 1, '2026-04-05 07:50:00', NULL, 'Open', 'Complaint registered', NULL),
    (3, 2, '2026-04-05 08:30:00', 'Open', 'Assigned', 'Assigned to ward supervisor', NULL),
    (3, 3, '2026-04-05 12:00:00', 'Assigned', 'On-the-Job', 'Route vehicle being arranged', NULL),
    (4, 1, '2026-04-06 10:05:00', NULL, 'Open', 'Complaint registered', NULL),
    (4, 2, '2026-04-06 11:00:00', 'Open', 'Assigned', 'Assigned to sanitary engineer', NULL),
    (5, 1, '2026-04-07 14:20:00', NULL, 'Open', 'Complaint registered', NULL),
    (5, 2, '2026-04-07 14:50:00', 'Open', 'Assigned', 'Assigned to ward sanitary inspector', NULL),
    (5, 3, '2026-04-07 16:30:00', 'Assigned', 'On-the-Job', 'Carcass removal team dispatched', NULL),
    (5, 4, '2026-04-08 09:00:00', 'On-the-Job', 'Resolved', 'Carcass removed and spot disinfected',
'evidence/c005_after_1.jpg'),
    (6, 1, '2026-04-08 16:45:00', NULL, 'Open', 'Complaint registered', NULL),
    (6, 2, '2026-04-08 17:30:00', 'Open', 'Assigned', 'Assigned to sanitary engineer', NULL),
    (6, 3, '2026-04-09 09:00:00', 'Assigned', 'On-the-Job', 'Cleaning started', NULL),
    (6, 4, '2026-04-09 12:00:00', 'On-the-Job', 'Resolved', 'Toilet cleaned and drain cleared',
'evidence/c006_after_1.jpg'),
    (6, 5, '2026-04-10 10:30:00', 'Resolved', 'Re-opened', 'Citizen reports the toilet is still unclean',
NULL),
    (7, 1, '2026-04-09 11:30:00', NULL, 'Open', 'Complaint registered', NULL),
    (7, 2, '2026-04-09 15:00:00', 'Open', 'Rejected', 'Private property; owner to be notified', NULL),
    (8, 1, '2026-04-10 06:55:00', NULL, 'Open', 'Complaint registered', NULL),
    (9, 1, '2026-04-11 13:10:00', NULL, 'Open', 'Complaint registered', NULL);

INSERT INTO Officer_Assignment (assignment_id, officer_id, complaint_id, assignment_start, assignment_end,
assignment_status, assignment_role) VALUES
    (1, 1, 1, '2026-04-02 08:50:00', '2026-04-02 17:40:00', 'Completed', 'Primary'),
    (2, 2, 2, '2026-04-03 10:15:00', '2026-04-04 08:00:00', 'Transferred', 'Primary'),
    (3, 3, 2, '2026-04-04 08:00:00', '2026-04-04 11:10:00', 'Completed', 'Escalation'),
    (4, 3, 3, '2026-04-05 08:30:00', NULL, 'Active', 'Primary'),
    (5, 4, 4, '2026-04-06 11:00:00', NULL, 'Active', 'Primary'),
    (6, 2, 5, '2026-04-07 14:50:00', '2026-04-08 09:00:00', 'Completed', 'Primary'),
    (7, 4, 6, '2026-04-08 17:30:00', '2026-04-09 12:00:00', 'Completed', 'Primary'),
    (8, 4, 6, '2026-04-10 11:00:00', NULL, 'Active', 'Primary');

INSERT INTO Vehicle (vehicle_id, registration_no, vehicle_type, capacity_kg, fuel_type, current_status)
VALUES
    (1, 'PB10-GA-4521', 'Compactor Truck', 6000.00, 'Diesel', 'Available'),
    (2, 'PB10-GA-4522', 'Compactor Truck', 6000.00, 'Diesel', 'Assigned'),
    (3, 'PB10-GB-1107', 'Tipper', 3500.00, 'Diesel', 'Available'),
    (4, 'PB10-GC-7788', 'Mini Tipper', 1200.00, 'CNG', 'Maintenance'),
    (5, 'PB10-GD-3390', 'E-Rickshaw Loader', 450.00, 'Electric', 'Available'),
    (6, 'PB10-GA-1010', 'Compactor Truck', 5500.00, 'Diesel', 'Retired');

INSERT INTO Collection_Route (route_id, route_code, route_name, start_time, end_time, route_status) VALUES
    (1, 'RT-C01', 'Civil Lines Morning Round', '06:00:00', '10:30:00', 'Active'),
    (2, 'RT-C02', 'Model Town Sector Round', '06:30:00', '11:00:00', 'Active'),
    (3, 'RT-C03', 'Old Market Early Round', '05:00:00', '09:00:00', 'Active'),
    (4, 'RT-C04', 'Railway Colony Round', '07:00:00', '11:30:00', 'Active'),
    (5, 'RT-C05', 'Industrial Area Evening Round', '15:00:00', '19:00:00', 'Inactive');

INSERT INTO Route_Service_Day (route_id, service_day) VALUES
    (1, 'Mon'),
    (1, 'Wed'),
    (1, 'Fri'),
    (2, 'Tue'),
    (2, 'Thu'),
    (2, 'Sat'),
    (3, 'Mon'),
    (3, 'Tue'),
    (3, 'Wed'),
    (3, 'Thu'),
    (3, 'Fri'),
    (3, 'Sat'),
    (4, 'Mon'),
    (4, 'Thu'),
    (5, 'Wed');

INSERT INTO Waste_Bin (bin_id, bin_code, bin_type, capacity_litres, installation_date, bin_status,
location_id) VALUES
    (1, 'BIN-0001', 'Roadside Dustbin', 240, '2024-03-12', 'Active', 1),
    (2, 'BIN-0002', 'Roadside Dustbin', 240, '2024-03-12', 'Active', 2),
    (3, 'BIN-0003', 'Community Bin', 1100, '2024-06-20', 'Active', 3),
    (4, 'BIN-0004', 'Community Bin', 1100, '2024-06-20', 'Active', 4),
    (5, 'BIN-0005', 'Roadside Dustbin', 240, '2024-09-05', 'Damaged', 5),
    (6, 'BIN-0006', 'Community Bin', 1100, '2025-01-18', 'Active', 5),
    (7, 'BIN-0007', 'Roadside Dustbin', 240, '2025-02-02', 'Active', 7),
    (8, 'BIN-0008', 'Community Bin', 1100, '2025-04-25', 'Active', 8),
    (9, 'BIN-0009', 'Roadside Dustbin', 240, '2025-05-30', 'Active', 9),
    (10, 'BIN-0010', 'Skip Container', 3000, '2025-07-11', 'Active', 6);

INSERT INTO Route_Bin (route_id, bin_id, service_sequence, planned_frequency, last_serviced_at) VALUES
    (1, 1, 1, 'Three times a week', '2026-04-10 06:30:00'),
    (1, 2, 2, 'Three times a week', '2026-04-06 06:50:00'),
    (2, 3, 1, 'Three times a week', '2026-04-07 06:55:00'),
    (2, 7, 2, 'Three times a week', '2026-04-07 07:30:00'),
    (3, 5, 1, 'Daily except Sunday', '2026-04-08 05:25:00'),
    (3, 6, 2, 'Daily except Sunday', '2026-04-08 06:05:00'),
    (3, 9, 3, 'Daily except Sunday', '2026-04-08 06:40:00'),
    (4, 4, 1, 'Twice a week', '2026-04-09 07:30:00'),
    (4, 8, 2, 'Twice a week', '2026-04-09 08:25:00'),
    (5, 10, 1, 'Weekly', NULL);

INSERT INTO Disposal_Facility (facility_id, facility_code, facility_name, facility_type,
capacity_per_day_kg, address, facility_status) VALUES
    (1, 'FAC-TS01', 'North Zone Transfer Station', 'Transfer Station', 80000.00, 'Plot 4, Ring Road Industrial Belt', 'Active'),
    (2, 'FAC-MR01', 'Central Material Recovery Facility', 'Material Recovery Facility', 40000.00, 'Sector 12, Waste Park', 'Active'),
    (3, 'FAC-CP01', 'Green Compost Plant', 'Composting Facility', 25000.00, 'Village Road, East Zone',
'Active'),
    (4, 'FAC-LF01', 'City Sanitary Landfill', 'Sanitary Landfill', 120000.00, 'Landfill Road, South Zone',
'Active'),
    (5, 'FAC-TS02', 'Old Dump Transfer Point', 'Transfer Station', 20000.00, 'Near Old Dump Yard',
'Inactive');

INSERT INTO Collection_Trip (trip_id, trip_date, start_time, end_time, start_odometer, end_odometer,
trip_status, vehicle_id, route_id, facility_id, receipt_time, received_weight_kg, acceptance_status)
VALUES
    (1, '2026-04-06', '06:05:00', '09:40:00', 48210.5, 48243.0, 'Delivered', 1, 1, 1, '2026-04-06 10:05:00', 396.80, 'Accepted'),
    (2, '2026-04-07', '06:35:00', '10:20:00', 51120.0, 51151.4, 'Delivered', 2, 2, 1, '2026-04-07 10:50:00', 838.40, 'Accepted'),
    (3, '2026-04-08', '05:10:00', '08:30:00', 33840.2, 33860.9, 'Delivered', 3, 3, 2, '2026-04-08 08:55:00', 1090.00, 'Partially Accepted'),
    (4, '2026-04-09', '07:05:00', '11:05:00', 48243.0, 48280.6, 'Delivered', 1, 4, 4, '2026-04-09 11:30:00', 1530.90, 'Accepted'),
    (5, '2026-04-10', '06:10:00', NULL, 48280.6, NULL, 'In Progress', 3, 1, 1, NULL, NULL, 'Pending');

INSERT INTO Trip_Bin_Pickup (trip_id, bin_id, pickup_time, collected_weight_kg, waste_type_mix,
overflow_flag) VALUES
    (1, 1, '2026-04-06 06:25:00', 182.50, 'Mixed household', FALSE),
    (1, 2, '2026-04-06 06:50:00', 215.75, 'Mixed household', TRUE),
    (2, 3, '2026-04-07 06:55:00', 640.00, 'Mixed household', FALSE),
    (2, 7, '2026-04-07 07:30:00', 198.40, 'Mixed household', FALSE),
    (3, 5, '2026-04-08 05:25:00', 95.00, 'Wet waste', FALSE),
    (3, 6, '2026-04-08 06:05:00', 870.25, 'Wet waste', TRUE),
    (3, 9, '2026-04-08 06:40:00', 160.00, 'Mixed market waste', FALSE),
    (4, 4, '2026-04-09 07:30:00', 720.60, 'Mixed household', FALSE),
    (4, 8, '2026-04-09 08:25:00', 810.30, 'Mixed household', TRUE),
    (5, 1, '2026-04-10 06:30:00', 176.20, 'Mixed household', FALSE);

-- Phase 4 supporting table

-- Phase 4 supporting table: audit trail written by Trigger 2
   CREATE TABLE Complaint_Audit (
       audit_id     INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
       complaint_id INT UNSIGNED NOT NULL,
       old_status   ENUM('Open','Assigned','On-the-Job','Resolved','Re-opened','Rejected') NOT NULL,
       new_status   ENUM('Open','Assigned','On-the-Job','Resolved','Re-opened','Rejected') NOT NULL,
       old_priority ENUM('Low','Medium','High') NOT NULL,
       new_priority ENUM('Low','Medium','High') NOT NULL,
       changed_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
       changed_by   VARCHAR(100) NOT NULL,
       CONSTRAINT fk_audit_complaint FOREIGN KEY (complaint_id) REFERENCES Complaint(complaint_id)
   );

DELIMITER $$

-- Function 1: elapsed hours of a complaint (or -1 if complaint_id does not exist)
CREATE FUNCTION fn_complaint_elapsed_hours(
    p_complaint_id INT UNSIGNED,
    p_as_of        DATETIME
)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_reported DATETIME DEFAULT NULL;
    DECLARE v_resolved DATETIME DEFAULT NULL;
    DECLARE v_status   VARCHAR(20) DEFAULT NULL;
    DECLARE v_found    TINYINT DEFAULT 1;

     DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = 0;

     SELECT reported_at, resolved_at, complaint_status
       INTO v_reported, v_resolved, v_status
     FROM Complaint
     WHERE complaint_id = p_complaint_id;

     IF v_found = 0 OR v_reported IS NULL THEN
         RETURN -1;

     END IF;

     IF v_status = 'Resolved' AND v_resolved IS NOT NULL THEN
         RETURN TIMESTAMPDIFF(HOUR, v_reported, v_resolved);
     END IF;

     IF v_status = 'Rejected' THEN
         RETURN 0;
     END IF;

    RETURN GREATEST(TIMESTAMPDIFF(HOUR, v_reported, COALESCE(p_as_of, NOW())), 0);
END$$

DELIMITER ;

DELIMITER $$

-- Function 2: percentage of non-rejected complaints in a ward that are Resolved
CREATE FUNCTION fn_ward_resolution_rate(p_ward_id INT UNSIGNED)
RETURNS DECIMAL(5,2)
READS SQL DATA
BEGIN
    DECLARE v_exists   INT DEFAULT 0;
    DECLARE v_eligible INT DEFAULT 0;
    DECLARE v_resolved INT DEFAULT 0;

     SELECT COUNT(*) INTO v_exists FROM Ward WHERE ward_id = p_ward_id;
     IF p_ward_id IS NULL OR v_exists = 0 THEN
         SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ward not found';
     END IF;

     SELECT COUNT(*),
            SUM(CASE WHEN c.complaint_status = 'Resolved' THEN 1 ELSE 0 END)
       INTO v_eligible, v_resolved
     FROM Complaint c
     JOIN Location l ON l.location_id = c.location_id
     WHERE l.ward_id = p_ward_id
       AND c.complaint_status <> 'Rejected';

     IF v_eligible = 0 THEN
         RETURN 0.00;
     END IF;

    RETURN ROUND(v_resolved * 100.0 / v_eligible, 2);
END$$

DELIMITER ;

DELIMITER $$

-- Trigger 1: validate every bin pickup before the Trip_Bin_Pickup row is stored
CREATE TRIGGER trg_pickup_before_insert
BEFORE INSERT ON Trip_Bin_Pickup
FOR EACH ROW
BEGIN
    DECLARE v_trip_status VARCHAR(20)    DEFAULT NULL;
    DECLARE v_trip_date    DATE          DEFAULT NULL;
    DECLARE v_start_time   TIME          DEFAULT NULL;
    DECLARE v_veh_cap      DECIMAL(10,2) DEFAULT NULL;
    DECLARE v_bin_status   VARCHAR(20)   DEFAULT NULL;
    DECLARE v_current_load DECIMAL(10,2) DEFAULT 0.00;

     SELECT t.trip_status, t.trip_date, t.start_time, v.capacity_kg
       INTO v_trip_status, v_trip_date, v_start_time, v_veh_cap
     FROM Collection_Trip t
     JOIN Vehicle v ON v.vehicle_id = t.vehicle_id
     WHERE t.trip_id = NEW.trip_id;

     IF v_trip_status IS NULL THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Pickup rejected: trip does not exist';
     END IF;

     IF v_trip_status <> 'In Progress' THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Pickup rejected: trip is not In Progress';
     END IF;

     SELECT bin_status INTO v_bin_status
     FROM Waste_Bin
     WHERE bin_id = NEW.bin_id;

     IF v_bin_status IS NULL THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Pickup rejected: waste bin does not exist';
     END IF;

     IF v_bin_status <> 'Active' THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Pickup rejected: waste bin is not Active';
     END IF;

     IF NEW.pickup_time < TIMESTAMP(v_trip_date, v_start_time) THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Pickup rejected: pickup time is before trip start';
     END IF;

     SELECT COALESCE(SUM(collected_weight_kg), 0.00)
       INTO v_current_load
     FROM Trip_Bin_Pickup
     WHERE trip_id = NEW.trip_id;

    IF (v_current_load + NEW.collected_weight_kg) > v_veh_cap THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Pickup rejected: load exceeds vehicle capacity';
    END IF;
END$$

DELIMITER ;

DELIMITER $$

-- Trigger 2: audit complaint status/priority changes and auto-complete assignments
CREATE TRIGGER trg_complaint_after_update
AFTER UPDATE ON Complaint
FOR EACH ROW
BEGIN
    IF OLD.complaint_status = 'Rejected' AND NEW.complaint_status <> 'Rejected' THEN
        SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'A Rejected complaint cannot be reopened; file a new one';
    END IF;

     IF OLD.complaint_status <> NEW.complaint_status
        OR OLD.priority <> NEW.priority THEN
         INSERT INTO Complaint_Audit
             (complaint_id, old_status, new_status, old_priority, new_priority, changed_by)
         VALUES
             (NEW.complaint_id, OLD.complaint_status, NEW.complaint_status,
              OLD.priority, NEW.priority, USER());
     END IF;

    IF NEW.complaint_status IN ('Resolved', 'Rejected')
       AND OLD.complaint_status NOT IN ('Resolved', 'Rejected') THEN
        UPDATE Officer_Assignment
        SET assignment_status = 'Completed',
            assignment_end    = COALESCE(NEW.resolved_at, NOW())
        WHERE complaint_id = NEW.complaint_id
          AND assignment_status = 'Active';
    END IF;
END$$

DELIMITER ;

DELIMITER $$

-- Procedure 1: assign an active field officer to a complaint in a single transaction
CREATE PROCEDURE sp_assign_complaint_officer(
    IN p_complaint_id INT UNSIGNED,
    IN p_officer_id     INT UNSIGNED,
    IN p_role           VARCHAR(20),
    IN p_assigned_at    DATETIME,
    OUT p_assignment_id INT UNSIGNED,
    OUT p_message       VARCHAR(255)
)
BEGIN
    DECLARE v_c_status   VARCHAR(20) DEFAULT NULL;
    DECLARE v_o_status   VARCHAR(20) DEFAULT NULL;

     DECLARE v_emp_code   VARCHAR(20) DEFAULT NULL;
     DECLARE v_dup_active INT DEFAULT 0;
     DECLARE v_next_seq   INT DEFAULT 1;
     DECLARE v_when       DATETIME;
     DECLARE v_new_status VARCHAR(20);
     DECLARE v_msg        VARCHAR(255);
     DECLARE duplicate_entry CONDITION FOR 1062;

     DECLARE EXIT HANDLER FOR duplicate_entry
     BEGIN
         ROLLBACK;
         SET p_assignment_id = NULL;
         SET p_message = 'Failed: duplicate assignment or status update sequence';
     END;

     DECLARE EXIT HANDLER FOR SQLEXCEPTION
     BEGIN
         GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
         ROLLBACK;
         SET p_assignment_id = NULL;
         SET p_message = CONCAT('Failed: ', v_msg);
     END;

     SET p_assignment_id = NULL;
     SET v_when = COALESCE(p_assigned_at, NOW());

     IF p_role NOT IN ('Primary', 'Supporting', 'Escalation') THEN
         SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid assignment role';
     END IF;

     SELECT employment_status, employee_code
       INTO v_o_status, v_emp_code
     FROM Field_Officer
     WHERE officer_id = p_officer_id;

     IF v_o_status IS NULL THEN
         SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Field officer not found';
     END IF;

     IF v_o_status <> 'Active' THEN
         SET v_msg = CONCAT('Officer is not Active (status: ', v_o_status, ')');
         SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
     END IF;

     START TRANSACTION;

     SELECT complaint_status INTO v_c_status
     FROM Complaint
     WHERE complaint_id = p_complaint_id
     FOR UPDATE;

     IF v_c_status IS NULL THEN
         SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Complaint not found';
     END IF;

     IF v_c_status IN ('Resolved', 'Rejected') THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Cannot assign a Resolved or Rejected complaint';
     END IF;

     SELECT COUNT(*) INTO v_dup_active
     FROM Officer_Assignment
     WHERE complaint_id = p_complaint_id
       AND officer_id = p_officer_id
       AND assignment_role = p_role
       AND assignment_status = 'Active';

     IF v_dup_active > 0 THEN
         SIGNAL SQLSTATE '45000'

               SET MESSAGE_TEXT = 'Officer already holds this active role on the complaint';
     END IF;

     IF p_role = 'Primary' THEN
         UPDATE Officer_Assignment
         SET assignment_status = 'Transferred',
             assignment_end    = v_when
         WHERE complaint_id = p_complaint_id
           AND assignment_role = 'Primary'
           AND assignment_status = 'Active';
     END IF;

     INSERT INTO Officer_Assignment
         (officer_id, complaint_id, assignment_start, assignment_status, assignment_role)
     VALUES
         (p_officer_id, p_complaint_id, v_when, 'Active', p_role);

     SET p_assignment_id = LAST_INSERT_ID();

     SET v_new_status = IF(v_c_status IN ('Open', 'Re-opened'), 'Assigned', v_c_status);

     IF v_new_status <> v_c_status THEN
         UPDATE Complaint
         SET complaint_status = v_new_status
         WHERE complaint_id = p_complaint_id;
     END IF;

     SELECT COALESCE(MAX(update_sequence), 0) + 1
       INTO v_next_seq
     FROM Status_Update
     WHERE complaint_id = p_complaint_id
     FOR UPDATE;

     INSERT INTO Status_Update
         (complaint_id, update_sequence, updated_at, old_status, new_status, comment)
     VALUES
         (p_complaint_id, v_next_seq, v_when, v_c_status, v_new_status,
          CONCAT(p_role, ' officer ', v_emp_code, ' assigned'));

     COMMIT;

    SET p_message = CONCAT('Success: assignment ', p_assignment_id,
                           ' created for complaint ', p_complaint_id);
END$$

DELIMITER ;

DELIMITER $$

-- Procedure 2: record a waste bin pickup on an in-progress trip and refresh route schedule
CREATE PROCEDURE sp_record_bin_pickup(
    IN p_trip_id        INT UNSIGNED,
    IN p_bin_id         INT UNSIGNED,
    IN p_pickup_time    DATETIME,
    IN p_weight_kg      DECIMAL(10,2),
    IN p_waste_mix      VARCHAR(100),
    IN p_overflow       BOOLEAN,
    OUT p_trip_total_kg DECIMAL(10,2),
    OUT p_message       VARCHAR(255)
)
BEGIN
    DECLARE v_route_id INT UNSIGNED DEFAULT NULL;
    DECLARE v_when     DATETIME;
    DECLARE v_msg      VARCHAR(255);
    DECLARE duplicate_entry CONDITION FOR 1062;

     DECLARE EXIT HANDLER FOR duplicate_entry

     BEGIN
         ROLLBACK;
         SET p_trip_total_kg = NULL;
         SET p_message = 'Failed: bin already recorded for this trip';
     END;

     DECLARE EXIT HANDLER FOR SQLEXCEPTION
     BEGIN
         GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
         ROLLBACK;
         SET p_trip_total_kg = NULL;
         SET p_message = CONCAT('Failed: ', v_msg);
     END;

     SET p_trip_total_kg = NULL;
     SET v_when = COALESCE(p_pickup_time, NOW());

     IF p_weight_kg IS NULL OR p_weight_kg < 0 THEN
         SIGNAL SQLSTATE '45000'
             SET MESSAGE_TEXT = 'Collected weight must be non-negative';
     END IF;

     START TRANSACTION;

     SELECT route_id INTO v_route_id
     FROM Collection_Trip
     WHERE trip_id = p_trip_id
     FOR UPDATE;

     -- Trigger 1 (trg_pickup_before_insert) validates trip, bin, time and capacity
     INSERT INTO Trip_Bin_Pickup
         (trip_id, bin_id, pickup_time, collected_weight_kg, waste_type_mix, overflow_flag)
     VALUES
         (p_trip_id, p_bin_id, v_when, p_weight_kg, p_waste_mix, COALESCE(p_overflow, FALSE));

     UPDATE Route_Bin
     SET last_serviced_at = v_when
     WHERE route_id = v_route_id
       AND bin_id = p_bin_id;

     SELECT total_collected_weight_kg INTO p_trip_total_kg
     FROM v_trip_total_weight
     WHERE trip_id = p_trip_id;

     COMMIT;

    SET p_message = CONCAT('Success: pickup recorded for trip ', p_trip_id,
                           ', bin ', p_bin_id, '; trip total ', p_trip_total_kg, ' kg');
END$$

DELIMITER ;

DELIMITER $$

-- Cursor Program 1: row-by-row ward sanitation SLA & resolution report
CREATE PROCEDURE sp_ward_sla_report(IN p_as_of DATETIME)
BEGIN
    DECLARE v_done       TINYINT DEFAULT 0;
    DECLARE v_ward_id    INT UNSIGNED;
    DECLARE v_ward_code VARCHAR(20);
    DECLARE v_ward_name VARCHAR(100);
    DECLARE v_active     BOOLEAN;
    DECLARE v_as_of      DATETIME;
    DECLARE v_total      INT DEFAULT 0;
    DECLARE v_open_cnt   INT DEFAULT 0;
    DECLARE v_overdue    INT DEFAULT 0;
    DECLARE v_res_rate   DECIMAL(5,2) DEFAULT 0.00;
    DECLARE v_flag       VARCHAR(20);
    DECLARE v_msg        VARCHAR(255);

     DECLARE cur_wards CURSOR FOR
         SELECT ward_id, ward_code, ward_name, active_flag
         FROM Ward
         ORDER BY ward_id;

     DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

     DECLARE EXIT HANDLER FOR SQLEXCEPTION
     BEGIN
         GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
         DROP TEMPORARY TABLE IF EXISTS tmp_ward_sla;
         SELECT CONCAT('Report failed: ', v_msg) AS error_message;
     END;

     SET v_as_of = COALESCE(p_as_of, NOW());

     DROP TEMPORARY TABLE IF EXISTS tmp_ward_sla;
     CREATE TEMPORARY TABLE tmp_ward_sla (
         ward_code       VARCHAR(20),
         ward_name       VARCHAR(100),
         ward_status     VARCHAR(10),
         total_eligible INT,
         active_open     INT,
         overdue_sla     INT,
         resolution_pct DECIMAL(5,2),
         health_flag     VARCHAR(20)
     );

     OPEN cur_wards;
     read_loop: LOOP
         FETCH cur_wards INTO v_ward_id, v_ward_code, v_ward_name, v_active;
         IF v_done = 1 THEN
             LEAVE read_loop;
         END IF;

          SET v_res_rate = fn_ward_resolution_rate(v_ward_id);

          SELECT COUNT(*),
                 COALESCE(SUM(CASE WHEN c.complaint_status IN ('Open','Assigned','On-the-Job','Re-opened')
                                   THEN 1 ELSE 0 END), 0),
                 COALESCE(SUM(CASE WHEN c.complaint_status IN ('Open','Assigned','On-the-Job','Re-opened')
                                    AND fn_complaint_elapsed_hours(c.complaint_id, v_as_of)
                                        > cat.default_sla_hours
                                   THEN 1 ELSE 0 END), 0)
            INTO v_total, v_open_cnt, v_overdue
          FROM Complaint c
          JOIN Location l ON l.location_id = c.location_id
          JOIN Complaint_Category cat ON cat.category_id = c.category_id
          WHERE l.ward_id = v_ward_id
            AND c.complaint_status <> 'Rejected';

          SET v_flag = CASE
              WHEN v_active = FALSE THEN 'INACTIVE'
              WHEN v_total = 0 THEN 'NO COMPLAINTS'
              WHEN v_overdue >= 2 OR v_res_rate < 40.00 THEN 'CRITICAL'
              WHEN v_overdue >= 1 OR v_res_rate < 80.00 THEN 'ATTENTION'
              ELSE 'HEALTHY'
          END;

         INSERT INTO tmp_ward_sla
         VALUES (v_ward_code, v_ward_name, IF(v_active, 'Active', 'Inactive'),
                 v_total, v_open_cnt, v_overdue, v_res_rate, v_flag);
     END LOOP;
     CLOSE cur_wards;

     SELECT * FROM tmp_ward_sla
     ORDER BY overdue_sla DESC, resolution_pct ASC, ward_code;

    DROP TEMPORARY TABLE tmp_ward_sla;
END$$

DELIMITER ;

DELIMITER $$

-- Cursor Program 2: escalate active SLA-breached complaints to High priority one by one
CREATE PROCEDURE sp_escalate_overdue_complaints(
    IN p_as_of            DATETIME,
    OUT p_escalated_count INT
)
BEGIN
    DECLARE v_done TINYINT DEFAULT 0;
    DECLARE v_cid INT UNSIGNED;
    DECLARE v_msg VARCHAR(255);

     DECLARE cur_overdue CURSOR FOR
         SELECT c.complaint_id
         FROM Complaint c
         JOIN Complaint_Category cat ON cat.category_id = c.category_id
         WHERE c.complaint_status IN ('Open','Assigned','On-the-Job','Re-opened')
           AND c.priority <> 'High'
           AND fn_complaint_elapsed_hours(c.complaint_id, p_as_of) > cat.default_sla_hours
         ORDER BY c.complaint_id;

     DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

     DECLARE EXIT HANDLER FOR SQLEXCEPTION
     BEGIN
         GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
         ROLLBACK;
         SET p_escalated_count = -1;
         SELECT CONCAT('Escalation failed and rolled back: ', v_msg) AS error_message;
     END;

     SET p_escalated_count = 0;
     IF p_as_of IS NULL THEN

         SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'p_as_of must not be NULL';
     END IF;

     START TRANSACTION;
     OPEN cur_overdue;
     fetch_loop: LOOP
         FETCH cur_overdue INTO v_cid;
         IF v_done = 1 THEN
             LEAVE fetch_loop;
         END IF;

          -- Fires Trigger 2 (trg_complaint_after_update) to log priority escalation in Complaint_Audit
          UPDATE Complaint
          SET priority = 'High'
          WHERE complaint_id = v_cid;

        SET p_escalated_count = p_escalated_count + 1;
    END LOOP;
    CLOSE cur_overdue;
    COMMIT;
END$$

DELIMITER ;

-- Verification (read-only)
SELECT routine_name, routine_type FROM information_schema.routines
WHERE routine_schema = DATABASE() ORDER BY routine_type, routine_name;
SHOW TRIGGERS;

-- Demonstration queries (execute individually as needed).
-- CALL sp_ward_sla_report('2026-04-12 00:00:00');
-- CALL sp_assign_complaint_officer(8, 3, 'Primary', '2026-04-10 07:30:00', @aid, @msg);
-- SELECT @aid AS assignment_id, @msg AS message;
-- CALL sp_record_bin_pickup(5, 2, '2026-04-10 07:05:00', 195.50, 'Mixed household', FALSE, @tot, @msg);
-- SELECT @tot AS trip_total_kg, @msg AS message;
-- UPDATE Complaint SET complaint_status = 'Resolved', resolved_at = '2026-04-10 18:00:00' WHERE complaint_id = 3;
-- CALL sp_escalate_overdue_complaints('2026-04-12 00:00:00', @esc);
-- SELECT @esc AS escalated_count;
-- SELECT fn_complaint_elapsed_hours(1, '2026-04-12 00:00:00');
-- SELECT fn_ward_resolution_rate(1);
-- SELECT * FROM Complaint_Audit ORDER BY audit_id;
-- Negative tests (expected errors):
-- SELECT fn_ward_resolution_rate(999);
-- INSERT INTO Trip_Bin_Pickup (trip_id, bin_id, pickup_time, collected_weight_kg, waste_type_mix, overflow_flag) VALUES (5, 5, '2026-04-10 07:30:00', 40.00, 'Wet waste', FALSE);
-- UPDATE Complaint SET complaint_status = 'Open' WHERE complaint_id = 7;
