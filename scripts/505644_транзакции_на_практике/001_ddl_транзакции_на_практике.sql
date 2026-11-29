CREATE TABLE users (
	id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	name TEXT NOT NULL
);

CREATE TABLE cars (
	id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	model TEXT NOT NULL,
	status TEXT NOT NULL DEFAULT 'AVAILABLE',
	version INTEGER NOT NULL DEFAULT 1,
	CHECK (status IN ('AVAILABLE', 'BOOKED'))
);

CREATE TABLE bookings (
	id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	request_id UUID NOT NULL UNIQUE,
	user_id BIGINT NOT NULL REFERENCES users(id),
	car_id BIGINT NOT NULL REFERENCES cars(id),
	status TEXT NOT NULL	DEFAULT 'NEW',
	created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE payments (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id BIGINT NOT NULL REFERENCES bookings(id),
    amount NUMERIC(12, 2) NOT NULL CHECK (amount > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE booking_options (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id BIGINT NOT NULL REFERENCES bookings(id),
    option_name TEXT NOT NULL,
    price NUMERIC(12, 2) NOT NULL CHECK (price > 0)
);

INSERT INTO users (name)
VALUES
    ('Иван Петров'),
    ('Анна Смирнова');

INSERT INTO cars (model)
VALUES
    ('Toyota Camry'),
    ('Kia Sportage'),
    ('Volkswagen Polo');

--1. Успешное бронирование
BEGIN;

INSERT INTO bookings (request_id, user_id, car_id)
VALUES
    ('11111111-1111-1111-1111-111111111111', 1, 1)
RETURNING id;

UPDATE cars c
SET status = 'BOOKED'
WHERE id = 1;

INSERT INTO payments (booking_id, amount)
VALUES
	(4, 5000.00);

COMMIT;

SELECT * FROM cars c ;

SELECT * FROM bookings b ;

SELECT * FROM payments p ;

--2. Ошибка и полный откат транзакции
BEGIN;

INSERT INTO bookings (request_id, user_id, car_id)
VALUES
    ('22222222-2222-2222-2222-222222222222', 2, 2)
RETURNING id;

UPDATE cars c
SET status = 'BOOKED'
WHERE id = 2;

INSERT INTO payments (booking_id, amount)
VALUES
	(5, -3000.00);

SELECT *
FROM cars;

ROLLBACK ;

SELECT * FROM cars c ;

SELECT * FROM bookings b ;

SELECT * FROM payments p ;

--3. Частичный откат через SAVEPOINT
BEGIN;

INSERT INTO bookings (request_id, user_id, car_id)
VALUES
    ('33333333-3333-3333-3333-333333333333', 2, 2)
RETURNING id;

SAVEPOINT booking_created;

INSERT INTO booking_options (booking_id, option_name, price)
VALUES
	(7, 'Детское кресло', 1000.00),
	(7, 'Дополнительный водитель', 2000.00);

SAVEPOINT options_created;

INSERT INTO booking_options (booking_id, option_name, price)
VALUES
	(7, 'Страховка', 1500.00);

ROLLBACK TO options_created;

ROLLBACK TO booking_created;

SELECT * FROM bookings b;

SELECT * FROM booking_options bo;

COMMIT;

--4. Конкурентное бронирование
-- Консоль 1
BEGIN;

SELECT * FROM cars c
WHERE id = 3
FOR UPDATE;

UPDATE cars
SET status = 'BOOKED'
WHERE id = 3;

COMMIT;

-- Консоль 2
BEGIN;

SELECT * FROM cars c
WHERE id = 3
FOR UPDATE;
-- Получен статус BOOKED. Повторное бронирование НЕ требуется.
ROLLBACK;

--5. Найдите блокирующую транзакцию
-- Консоль 1
UPDATE cars
SET status = 'AVAILABLE'
WHERE id = 3;

BEGIN;

SELECT * FROM cars c
WHERE id = 3
FOR UPDATE;

COMMIT ;

-- Консоль 2
BEGIN;

SELECT * FROM cars c
WHERE id = 3
FOR UPDATE;

COMMIT ;

-- Консоль 3

SELECT
    pid,
    state,
    wait_event_type,
    wait_event,
    pg_blocking_pids(pid) AS blocking_pids,
    xact_start,
    query
FROM pg_stat_activity
WHERE datname = current_database();

-- его pid; - 8008
-- тип и событие ожидания; - Lock и transactionid
-- pid процесса, который его блокирует; - {4996}
-- SQL-запрос блокирующей транзакции:
-- SELECT * FROM cars c
-- WHERE id = 3
-- FOR UPDATE

--6. Оптимистичное обновление
-- Консоль 1
SELECT
	id,
	status,
	version
FROM cars c
WHERE id = 3;

BEGIN;

UPDATE cars c
SET
	status = 'BOOKED',
	version = version + 1
WHERE id = 1 AND version = 1;

COMMIT ;

-- Консоль 2
SELECT
	id,
	status,
	version
FROM cars c
WHERE id = 3;

BEGIN;

UPDATE cars c
SET
	status = 'BOOKED',
	version = version + 1
WHERE id = 1 AND version = 1;

COMMIT ;
-- UPDATE 0 означает конфликт конкурентного обновления.
-- Другая транзакция уже изменила запись и увеличила version с 1 до 2.
-- Поэтому условие version = 1 больше не выполняется.
--
-- Приложение должно перечитать актуальное состояние автомобиля,
-- проверить возможность бронирования и повторить операцию
-- с актуальной версией либо сообщить пользователю о конфликте.

--7. Воспроизведите deadlock и устраните его
-- Консоль 1
BEGIN;

UPDATE cars c
SET version = version + 1
WHERE c.id = 1;

UPDATE cars c
SET version = version + 1
WHERE c.id = 2;

-- Консоль 2
BEGIN;

UPDATE cars c
SET version = version + 1
WHERE c.id = 2;

UPDATE cars c
SET version = version + 1
WHERE c.id = 1;

--После этого перепишите сценарий так, чтобы обе транзакции получали блокировки автомобилей в одинаковом порядке:
-- Консоль 1
BEGIN;

UPDATE cars c
SET version = version + 1
WHERE c.id = 1;

UPDATE cars c
SET version = version + 1
WHERE c.id = 2;

COMMIT;

-- Консоль 2
BEGIN;

UPDATE cars c
SET version = version + 1
WHERE c.id = 1;

UPDATE cars c
SET version = version + 1
WHERE c.id = 2;

COMMIT;

--8. Защита от повторного создания бронирования
INSERT INTO bookings (request_id, user_id, car_id)
VALUES ('44444444-4444-4444-4444-444444444444', 1, 1)
ON CONFLICT (request_id) DO NOTHING;

SELECT * FROM bookings b
WHERE b.request_id = '44444444-4444-4444-4444-444444444444';