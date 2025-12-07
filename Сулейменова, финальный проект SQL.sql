UPDATE customers SET Gender = NULL WHERE Gender = '';
UPDATE customers SET Age = NULL WHERE Age = '';
ALTER TABLE customers MODIFY Age INT NULL;
SELECT * FROM customers;

DROP TABLE transactions;
CREATE TABLE transactions
(date_new DATE,
ID_check INT,
Id_client INT,
Count_products DECIMAL(10,3),
Sum_payment DECIMAL(10,2));

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\transactions_info.xlsx - TRANSACTIONS.csv"
INTO TABLE transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SHOW VARIABLES LIKE 'secure_file_priv';

SELECT * FROM transactions;


#список клиентов с непрерывной историей за год, то есть каждый месяц на регулярной основе без пропусков за указанный годовой период
SELECT t.Id_client,
AVG(t.check_total) AS avg_check,
SUM(t.check_total)/COUNT(DISTINCT t.month) AS avg_purchase,
COUNT(DISTINCT t.ID_check) AS total_operations
FROM (
SELECT Id_client, ID_check, SUM(Sum_payment) AS check_total, MONTH(date_new) AS month
FROM transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01' 
GROUP BY Id_client, ID_check, month
) AS t
GROUP BY Id_client
HAVING COUNT(DISTINCT t.month) = 12
ORDER BY Id_client;



#информацию в разрезе месяцев:
#средняя сумма чека в месяц;

SELECT t.Id_client, MONTH(t.date_new) AS month, AVG(t.check_total) AS avg_check_month
FROM
(SELECT 
Id_client, ID_check, SUM(Sum_payment) AS check_total, date_new
FROM transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01' 
GROUP BY ID_check, Id_client, date_new
) AS t
GROUP BY t.Id_client, month
ORDER BY t.Id_client, month;

#среднее количество операций в месяц;

SELECT Id_client, COUNT(DISTINCT ID_check)/12 AS avg_operations_per_month
FROM transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY Id_client
HAVING COUNT(DISTINCT MONTH(date_new)) = 12
ORDER BY Id_client;

#среднее количество клиентов, которые совершали операции;

SELECT AVG(client_per_month) AS avg_client_per_month
FROM
(SELECT COUNT(DISTINCT Id_client) AS client_per_month,
MONTH(date_new) AS month
FROM transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY month) AS t;

#долю от общего количества операций за год и долю в месяц от общей суммы операций;

SELECT ID_client, COUNT(DISTINCT ID_check) AS client_operations_annual,
COUNT(DISTINCT ID_check) * 100.0 / SUM(COUNT(DISTINCT ID_check)) OVER () AS annual_operations_share_percent
FROM transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY ID_client
ORDER BY annual_operations_share_percent;

SELECT MONTH(date_new) AS month, COUNT(DISTINCT ID_check) AS operations_per_month, 
COUNT(DISTINCT ID_check) * 100.0 / SUM(COUNT(DISTINCT ID_check)) OVER () AS operations_share_percent
FROM transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY MONTH(date_new)
ORDER BY month;

#вывести % соотношение M/F/NA в каждом месяце с их долей затрат;

WITH monthly_gender_stats AS 
(SELECT 
MONTH(t.date_new) AS month, 
IFNULL(c.Gender, 'NA') AS gender,
COUNT(DISTINCT t.ID_client) AS clients_count, 
SUM(t.Sum_payment) AS total_sum
FROM transactions t
LEFT JOIN customers c ON t.ID_client = c.ID_client
WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
GROUP BY MONTH(t.date_new), IFNULL(c.Gender, 'NA')
)
SELECT month, gender, clients_count, total_sum,
clients_count * 100.0 / SUM(clients_count) OVER (PARTITION BY month) AS clients_share_percent,
total_sum * 100.0 / SUM(total_sum) OVER (PARTITION BY month) AS sum_share_percent
FROM monthly_gender_stats
ORDER BY month, gender;

# возрастные группы клиентов с шагом 10 лет и отдельно клиентов, у которых нет данной информации, с параметрами сумма и количество операций за весь период, и поквартально - средние показатели и %.

SELECT
(CASE 
WHEN c.Age IS NULL THEN 'Unknown'
WHEN c.Age BETWEEN 0 AND 19 THEN '0-19'
WHEN c.Age BETWEEN 20 AND 29 THEN '20-29'
WHEN c.Age BETWEEN 30 AND 39 THEN '30-39'
WHEN c.Age BETWEEN 40 AND 49 THEN '40-49'
WHEN c.Age BETWEEN 50 AND 59 THEN '50-59'
WHEN c.Age BETWEEN 61 AND 70 THEN '61-70'
ELSE '71+' 
END) AS age_group,
SUM(t.Sum_payment) AS total_revenue,
COUNT(t.ID_check) AS total_operations,
(SUM(t.Sum_payment) * 100.0) / SUM(SUM(t.Sum_payment)) OVER () AS annual_revenue_share_percent,
(COUNT(t.ID_check) * 100.0) / SUM(COUNT(t.ID_check)) OVER () AS annual_operations_share_percent
FROM transactions t
JOIN customers c 
ON t.ID_client = c.ID_client
GROUP BY age_group
ORDER BY age_group;

# поквартально 

SELECT
(CASE 
WHEN c.Age IS NULL THEN 'Unknown'
WHEN c.Age BETWEEN 0 AND 19 THEN '0-19'
WHEN c.Age BETWEEN 20 AND 29 THEN '20-29'
WHEN c.Age BETWEEN 30 AND 39 THEN '30-39'
WHEN c.Age BETWEEN 40 AND 49 THEN '40-49'
WHEN c.Age BETWEEN 50 AND 59 THEN '50-59'
WHEN c.Age BETWEEN 61 AND 70 THEN '61-70'
ELSE '71+' 
END) AS age_group,
CONCAT(YEAR(t.date_new), '-Q', QUARTER(t.date_new)) AS quarter,
AVG(t.Sum_payment) AS avg_quarterly_revenue,
SUM(t.Sum_payment) * 100.0 / SUM(SUM(t.Sum_payment)) OVER (PARTITION BY CONCAT(YEAR(t.date_new), '-Q', QUARTER(t.date_new))) AS quarterly_revenue_share_percent,
COUNT(t.ID_check) * 100.0 / SUM(COUNT(t.ID_check)) OVER (PARTITION BY CONCAT(YEAR(t.date_new), '-Q', QUARTER(t.date_new))) AS quarterly_operations_share_percent
FROM transactions t
JOIN customers c 
ON t.ID_client = c.ID_client
GROUP BY age_group, quarter
ORDER BY quarter, age_group;
