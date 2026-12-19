SELECT * 
	FROM booking.aircrafts_data; -- booking - это схема,мы ее указываем, чтобы указать аля как папку


SELECT aircraft_code, 
		model, 
		"range"  -- range - зарезервированное слово, если это название колонки, то нужно взять в двойные кавычки
	FROM booking.aircrafts_data
	WHERE 1=1
--	 AND "range" < 6000
	 AND aircraft_code = '320'
	 ORDER BY "range" DESC  --по возрастанию идет по умолчанию, DESCэто по убыванию, или ASC
	 LIMIT 3 -- чтобы выбрать топ 3, например
	 OFFSET 1 -- в предыдущей строчке мы выбрали строки с 1 по 3, а тут двиагем на 1 и выбираем уже со 2 по 4

SELECT 12345 :: text; -- преобразование к текстовому типу данных

-- Как выбирать из Json файла?
SELECT model
	   ,model -> 'en'
	   ,model -> 'ru'
	   FROM booking.aircrafts_data
	   
SELECT model
	   ,model ->> 'en' AS model_en
	   ,model ->> 'ru' AS "model ru"
	   FROM booking.aircrafts_data	   
	   
SELECT *
	FROM booking.flights
WHERE actual_departure  IS NULL -- IS NOT NULL
	AND flight_no LIKE '%03' -- это аля регулярное выражение

	
SELECT "status"
	,count(*) -- это количество строк в каждом из статусов
	FROM booking.flights
WHERE actual_departure IS NOT null
GROUP BY "status"
HAVING count(*) < 10

-- Найти минимальную, среднюю и максимальную продолжительность полета для каждой модели самолета
--  формат вывода: часы и минуты

-- sql сам по себе не сложный, иногда скорее непонятно, где искать данные 

SELECT *
FROM booking.flights
;

SELECT  f.aircraft_code 
	,f.scheduled_departure
	,f.scheduled_arrival
 	,f.scheduled_arrival - f.scheduled_departure AS flight_time
 FROM booking.flights f
 GROUP BY aircraft_code -- тут есть ограничение: в select мы можем выбирать только те колонки, по которым делается группировка (если она делается)
 
 ; 

 
 SELECT  f.aircraft_code
 	,min(f.scheduled_arrival - f.scheduled_departure) AS flight_time_min
 	,avg(f.scheduled_arrival - f.scheduled_departure) AS flight_time_avg
 	,max(f.scheduled_arrival - f.scheduled_departure) AS flight_time_max
 	,to_char(max(f.scheduled_arrival - f.scheduled_departure), 'HH:MI') AS flight_time_max_char
 FROM booking.flights f
 GROUP BY aircraft_code -- тут есть ограничение: в select мы можем выбирать только те колонки, по которым делается группировка (если она делается)
 ;
 
 --Задание 2
 -- Найти аэропорты, где количество рейсов превышает 
 -- среднее количество рейсов по всем аэропортам
 -- двумя способами с помощью позапросов и cte;
 
 
 SELECT departure_airport 
	,count(*) AS flights_count
	FROM booking.flights
	GROUP BY departure_airport
	HAVING count(*) > -- тут важно, что существует два оператора фильтрации: WHERE и HAVING (только последний можно использовать на этапе агрегатов)
	
	
	 (SELECT round(avg(flights_count), 0)
	 	FROM 
	 	( -- в скобках как раз указывается подзапрос
	SELECT departure_airport 
		,count(*) AS flights_count
		FROM booking.flights
		GROUP BY departure_airport
		) tt
	)
;

-- теперь делаем с cte: common table expressions


WITH departure_airport_flights_cnt_cte AS (
	SELECT departure_airport 
		,count(*) AS flights_count
		FROM booking.flights
		GROUP BY departure_airport
)
SELECT *
FROM departure_airport_flights_cnt_cte
WHERE flights_count > (SELECT avg(flights_count) FROM departure_airport_flights_cnt_cte)
;


-- функция coalesce - возвращает первое ненулевое значение

SELECT coalesce(NULL, NULL, 'Нет данных');

SELECT DISTINCT status -- оператор distinct удаляет дубликаты
	FROM booking.flights f
;

SELECT DISTINCT status  -- оператор distinct удаляет дубликаты
	, CASE 
		WHEN status = 'Arrived' THEN 1
		ELSE 0
	END
	FROM booking.flights f
;

-- Оператор Join

SELECT *
	FROM public.restaurants
;

SELECT *
	FROM public.orders
;

SELECT *
	FROM public.restaurants AS r
	INNER JOIN public.orders AS o -- по дефолту идет INNER
	ON r.restaurant_id = o.restaurant_id 
;

SELECT *
	FROM public.restaurants AS r
	LEFT  JOIN public.orders AS o -- по дефолту идет INNER
	ON r.restaurant_id = o.restaurant_id 
;

-- Это все было про объединение таблиц, а есть ещё операции
-- с множествами, когда перемешиваются/добваляются строки
-- union, intersect, except

SELECT 1, 'a'
UNION 
SELECT 2, 'b'
;

-------------------------------
table_1 				table_2
id
--						--
1						1
1					    2
2						4
3						NULL 
NULL
NULL 
-----------------
-- Оконные функции
-- Есть группировка, но с ее использованием мы можем выводить только те колонки, по которым делаем группировку
SELECT "name", avg(grade)
	FROM public.student_grades
	GROUP BY "name"
	;
-- С помощью оконной функции:

SELECT "name"
		,avg(grade) over() AS total_avg -- over - это именно про то, что будет использоваться именно оконная функция
		,avg(grade) OVER (PARTITION BY "name") AS avg_by_name
		,* 
		FROM public.student_grades
		ORDER BY "name"
		 ;

SELECT *
	FROM booking.tickets t
	JOIN booking.ticket_flights t2
	  ON t.ticket_no = t2.ticket_no 
	  WHERE t.passenger_name = 'ADELINA ANTONOVA'
	  ;

SELECT t.passenger_name 
		,t2.flight_id 
		,t2.fare_conditions 
		,t2.amount
		, min(amount) over()
	FROM booking.tickets t
	JOIN booking.ticket_flights t2
	  ON t.ticket_no = t2.ticket_no 
	  WHERE t.passenger_name = 'ADELINA ANTONOVA'
	  ;


SELECT title
        FROM episodes
        WHERE topic LIKE '%Fractions%';


SELECT name
        FROM schools
        WHERE id = (
        SELECT school_id
                FROM graduation_rates
                WHERE graduated = 100);

-- НЕПРАВИЛЬНО
SELECT name
        FROM districts
        JOIN expenditures
        ON districts.id = expenditures.districts_id
        WHERE pupils = min(SELECT pupils
                        FROM expenditures);



SELECT first_name, last_name
FROM (
    SELECT first_name, last_name, salaries.salary/performances.H AS ratio
    FROM players
    JOIN salaries ON players.id = salaries.player_id
    JOIN performances ON players.id = performances.player_id AND salaries.year = performances.year
    WHERE salaries.year = 2001 AND performances.H != 0
    ORDER BY ratio, players.id, last_name
    LIMIT 10
) AS top_by_h
INTERSECT
SELECT first_name, last_name
FROM (
    SELECT first_name, last_name, salaries.salary/performances.RBI AS ratio
    FROM players
    JOIN salaries ON players.id = salaries.player_id
    JOIN performances ON players.id = performances.player_id AND salaries.year = performances.year
    WHERE salaries.year = 2001 AND performances.RBI != 0
    ORDER BY ratio,players.id,  last_name
    LIMIT 10
) AS top_by_rbi
ORDER BY last_name;



--Помимо CTE есть ещё такая фигня, как View
CREATE VIEW "average_book_ratings" AS
SELECT "book_id" AS "id", "title", "year", ROUND(AVG("rating"), 2) AS "rating" 
FROM "ratings"
JOIN "books" ON "ratings"."book_id" = "books"."id"
GROUP BY "book_id";

--Each time a view is created, it gets added to the schema. 
--A regular view exists forever in our database schema. 
--A temporary view exists for the duration of our connection with the database.
-- A CTE is a view that exists for a single query alone.

-- Query optimizations:
-- CREATE INDEX "title_index" ON "movies" ("title") -- DROP INDEX "title_index"; тут "movies" - это таблица, "title" -- это колонка (Для первичного ключа индекс создается автоматически)
-- EXPLAIN QUERY PLAN -- показывает, что sql сканирует для поиска
--Глобально индекс в sql - это B-дерево
--Узел B-дерева содержит несколько ключей (массив) и ссылки на дочерние узлы.

--Поиск идёт от корня: в текущем узле смотрим, между какими ключами находится искомое значение, и переходим по соответствующей ссылке.

--Повторяем, пока не дойдём до листа, где лежат данные.

--Благодаря широкой ветвистости (много ключей на узел) дерево получается низким — даже для огромных таблиц нужно всего несколько прыжков по диску.

-- In database terminology, a transaction is an individual unit of work — something that cannot be broken down into smaller pieces.
-- Transactions have some properties, which can be remembered using the acronym ACID:
-- atomicity: can’t be broken down into smaller pieces,
-- consistency: should not violate a database constraint,
-- isolation: if multiple users access a database, their transactions cannot interfere with each other,
-- durability: in case of any failure within the database, all data changed by transactions will remain.

-- Пример создания базы в PostgreSQL
CREATE TABLE users(
    `id` INTEGER AUTO_INCREMENT,
    `first name` VARCHAR(32),
    `last_name` VARCHAR(32),
    `username` VARCHAR(32),
    `password` VARCHAR(128),
    PRIMARY KEY(`id`)
);quir

CREATE TABLE schools(
    `id` INTEGER,
    `school_type` ENUM('Primary','Secondary','Higher Education'),
    `location` VARCHAR(40),
    `year_graduated` YEAR,
    PRIMARY KEY(`id`)
);

CREATE TABLE companies(
    `id` INTEGER,
    `industry` ENUM('Technology', 'Education', 'Business'),
    `locatied` VARCHAR(32),
    PRIMARY KEY(`id`)
);

CREATE TABLE connections(
    `id` INTEGER,
    `user1` INTEGER,
    `user2` INTEGER,
    PRIMARY KEY(`user1`, `user2`),
    FOREIGN KEY(`user1`) REFERENCES `users`(`id`)  ON DELETE CASCADE,
    FOREIGN KEY(`user2`) REFERENCES `users`(`id`) ON DELETE CASCADE
);


INSERT INTO users (`first name`, `last_name`, `username`, `password`)
VALUES ("Claudine", "Gay", "claudine", "password");


INSERT INTO merchants(street, merchant, city_id, merch_lat, merch_long, merch_zipcode)
    SELECT DISTINCT "all".street,"all".merchant, cities.id, "all".merch_lat, "all".merch_long,
    "all".merch_zipcode FROM "all"  JOIN cities
    ON "all".city = cities.city AND "all".state = cities.state AND "all".city_pop = cities.city_pop
    ON CONFLICT DO NOTHING;



CREATE INDEX "title_index" ON "movies" ("title");



--Поиск дубликатов:

SELECT *
FROM (
    SELECT *,
        COUNT(*) OVER (PARTITION BY "all".*) AS cnt
    FROM "all"
) t
WHERE cnt > 1;
