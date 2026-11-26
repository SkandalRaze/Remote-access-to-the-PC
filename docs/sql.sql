CREATE TABLE Users (
user_id INT NOT NULL UNIQUE PRIMARY KEY,
email VARCHAR(255) NOT NULL UNIQUE,
password VARCHAR(255) NOT NULL,
role VARCHAR(50) NOT NULL DEFAULT 'User' CONSTRAINT chk_user_role CHECK (role IN ('Owner', 'User')),
Is_active TIMESTAMPTZ NOT NULL,
created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
last_login TIMESTAMPTZ DEFAULT Null
);

CREATE TABLE Devices (
device_id VARCHAR(64) NOT NULL UNIQUE PRIMARY KEY,
owner_id INT NOT NULL,
name VARCHAR(100) NOT NULL,
os_type VARCHAR(50) NOT NULL,
os_version VARCHAR(50) DEFAULT NULL,
status VARCHAR(50) NOT NULL DEFAULT 'OFFLINE' CONSTRAINT chk_device_status CHECK (status IN ('ONLINE', 'OFFLINE')),
last_seen TIMESTAMPTZ DEFAULT NULL,
registered_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
CONSTRAINT fk_device_owner FOREIGN KEY (owner_id) 
REFERENCES Users (user_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE Remote_access_session (
session_id VARCHAR(64) NOT NULL UNIQUE PRIMARY KEY,
device_id VARCHAR(64) NOT NULL,
operator_id INT NOT NULL,
started_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
ended_at TIMESTAMPTZ,
duration_seconds INT DEFAULT 0,
ip_address VARCHAR(45) NOT NULL,
status VARCHAR(50) NOT NULL DEFAULT 'Актив' CONSTRAINT chk_session_status CHECK (status IN ('Актив', 'Завершена')),
CONSTRAINT fk_session_device FOREIGN KEY (device_id) 
REFERENCES Devices (device_id) ON DELETE CASCADE ON UPDATE CASCADE,
CONSTRAINT fk_session_operator FOREIGN KEY (operator_id) 
REFERENCES Users (user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE Access_rights (
access_id INT NOT NULL PRIMARY KEY,
device_id VARCHAR(64) NOT NULL,
grantee_id INT NOT NULL,
permission_type VARCHAR(50) NOT NULL CONSTRAINT chk_permission_type CHECK (permission_type IN ('Чтение', 'Управление', 'Полный доступ')),
is_active BOOLEAN NOT NULL DEFAULT True,
created_by INT NOT NULL,
CONSTRAINT fk_access_device FOREIGN KEY (device_id) 
REFERENCES Devices (device_id) ON DELETE CASCADE ON UPDATE CASCADE,
CONSTRAINT fk_access_grantee FOREIGN KEY (grantee_id) 
REFERENCES Users (user_id) ON DELETE CASCADE ON UPDATE CASCADE,
CONSTRAINT fk_access_creator FOREIGN KEY (created_by) 
REFERENCES Users (user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

-- 1. ЗАПОЛНЕНИЕ ТАБЛИЦЫ Users (400 записей)
INSERT INTO Users (user_id, email, password, role, Is_active, created_at, last_login)
SELECT 
    i AS user_id,
    'user' || i || '@example.com' AS email,
    -- Хэш пароля 'password123' для примера
    '$2b$12$eImiTXuWVxfM37uY4JANjOizE3567.abMdeEdF8SLGWS25C.O47j6' AS password,
    CASE WHEN i <= 50 THEN 'Owner' ELSE 'User' END AS role, -- Первые 50 будут владельцами устройств
    NOW() - (random() * 365 || ' days')::INTERVAL AS Is_active,
    NOW() - (random() * 365 || ' days')::INTERVAL AS created_at,
    NOW() - (random() * 10 || ' days')::INTERVAL AS last_login
FROM generate_series(1, 400) AS i;

-- 2. ЗАПОЛНЕНИЕ ТАБЛИЦЫ Devices (400 записей)
INSERT INTO Devices (device_id, owner_id, name, os_type, os_version, status, last_seen, registered_at)
SELECT 
    'dev-uuid-' || LPAD(i::text, 4, '0') AS device_id,
    (random() * 49 + 1)::int AS owner_id, -- Привязываем к пользователям с role='Owner' (id от 1 до 50)
    CASE 
        WHEN i % 3 = 0 THEN 'Desktop-PC-' || i
        WHEN i % 3 = 1 THEN 'Laptop-Work-' || i
        ELSE 'Server-Node-' || i
    END AS name,
    CASE WHEN i % 2 = 0 THEN 'Windows' ELSE 'Linux' END AS os_type,
    CASE WHEN i % 2 = 0 THEN '11 Pro' ELSE 'Ubuntu 24.04' END AS os_version,
    CASE WHEN i % 4 = 0 THEN 'OFFLINE' ELSE 'ONLINE' END AS status,
    NOW() - (random() * 24 || ' hours')::INTERVAL AS last_seen,
    NOW() - (random() * 200 || ' days')::INTERVAL AS registered_at
FROM generate_series(1, 400) AS i;

-- 3. ЗАПОЛНЕНИЕ ТАБЛИЦЫ Remote_access_session (400 записей)
INSERT INTO Remote_access_session (session_id, device_id, operator_id, started_at, ended_at, duration_seconds, ip_address, status)
SELECT 
    'sess-uuid-' || LPAD(i::text, 4, '0') AS session_id,
    'dev-uuid-' || LPAD(((i % 400) + 1)::text, 4, '0') AS device_id, -- Задействуем все 400 устройств
    (random() * 349 + 51)::int AS operator_id, -- Операторами будут пользователи с role='User' (id от 51 до 400)
    NOW() - (random() * 30 || ' days')::INTERVAL - (random() * 5 || ' hours')::INTERVAL AS started_at,
    NULL, -- Временное поле для расчета
    0,    -- Временное поле
    '192.168.1.' || (random() * 254 + 1)::int AS ip_address,
    CASE WHEN i <= 20 THEN 'Актив' ELSE 'Завершена' END AS status -- 20 активных сессий, остальные завершены
FROM generate_series(1, 400) AS i;

-- Корректируем ended_at и duration_seconds для завершенных сессий
UPDATE Remote_access_session
SET 
    duration_seconds = (random() * 3600 + 60)::int,
    ended_at = started_at + (random() * 3600 + 60 || ' seconds')::INTERVAL
WHERE status = 'Завершена';


-- 4. ЗАПОЛНЕНИЕ ТАБЛИЦЫ Access_rights (400 записей)
INSERT INTO Access_rights (access_id, device_id, grantee_id, permission_type, is_active, created_by)
SELECT 
    i AS access_id,
    'dev-uuid-' || LPAD(((i % 400) + 1)::text, 4, '0') AS device_id, -- Распределяем по устройствам
    (random() * 349 + 51)::int AS grantee_id, -- Доступ дается обычным пользователям (id 51-400)
    CASE 
        WHEN i % 3 = 0 THEN 'Чтение'
        WHEN i % 3 = 1 THEN 'Управление'
        ELSE 'Полный доступ'
    END AS permission_type,
    CASE WHEN i % 10 = 0 THEN FALSE ELSE TRUE END AS is_active,
    (random() * 49 + 1)::int AS created_by -- Создатели прав — владельцы устройств (id 1-50)
FROM generate_series(1, 400) AS i;
