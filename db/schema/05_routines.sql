CREATE PROCEDURE fetisov_food.erase_test_data()
LANGUAGE plpgsql
SET search_path = pg_catalog, fetisov_food, exts
AS $$
BEGIN
    TRUNCATE TABLE
        fetisov_food.review,
        fetisov_food.order_structure,
        fetisov_food.payment,
        fetisov_food.courier_pay,
        fetisov_food."order",
        fetisov_food.product,
        fetisov_food.restaurant,
        fetisov_food.courier,
        fetisov_food.client_address,
        fetisov_food.address,
        fetisov_food.product_category,
        fetisov_food.client;
END;
$$;

-- ограничения таблицы product (FK на restaurant и product_category, CHECK на price и rating)
-- сами отклоняют неверные значения с понятным сообщением об ошибке
CREATE PROCEDURE fetisov_food.add_product(
    p_name varchar,
    p_product_category_id uuid,
    p_price numeric,
    p_restaurant_id uuid,
    p_status fetisov_food.product_status,
    p_description text,
    p_photo_url text DEFAULT NULL,
    p_rating numeric DEFAULT NULL
)
LANGUAGE plpgsql
SET search_path = pg_catalog, fetisov_food, exts
AS $$
BEGIN
    INSERT INTO fetisov_food.product (
        product_name,
        product_category_id,
        price,
        restaurant_id,
        photo_url,
        rating,
        status,
        description
    )
    VALUES (
        p_name,
        p_product_category_id,
        p_price,
        p_restaurant_id,
        p_photo_url,
        p_rating,
        p_status,
        p_description
    );
END;
$$;

CREATE FUNCTION fetisov_food.get_statistic()
RETURNS TABLE (
    restaurant_name text,
    best_product_name text,
    total_amount numeric,
    avg_amount numeric,
    best_user text
)
LANGUAGE sql
VOLATILE
SET search_path = pg_catalog, fetisov_food, exts
AS $$
    WITH delivered_orders AS MATERIALIZED (
        SELECT o.order_id, o.restaurant_id, o.client_id, o.total_amount
          FROM fetisov_food."order" AS o
         WHERE o.status = 'доставлен'
    ),
    restaurant_totals AS (
        SELECT d.restaurant_id,
               sum(d.total_amount) AS total_amount,
               avg(d.total_amount) AS avg_amount
          FROM delivered_orders AS d
         GROUP BY d.restaurant_id
    ),
    product_totals AS (
        SELECT d.restaurant_id,
               p.product_id,
               p.product_name,
               sum(os.quantity) AS quantity
          FROM delivered_orders AS d
          JOIN fetisov_food.order_structure AS os ON os.order_id = d.order_id
          JOIN fetisov_food.product AS p ON p.product_id = os.product_id
         GROUP BY d.restaurant_id, p.product_id, p.product_name
    ),
    top_product AS (
        -- DISTINCT ON берёт одну строку на ресторан; random() разрывает ничью по количеству
        SELECT DISTINCT ON (pt.restaurant_id)
               pt.restaurant_id,
               pt.product_name
          FROM product_totals AS pt
         ORDER BY pt.restaurant_id, pt.quantity DESC, random()
    ),
    client_totals AS (
        SELECT d.restaurant_id,
               c.client_id,
               c.login,
               count(*) AS order_count
          FROM delivered_orders AS d
          JOIN fetisov_food.client AS c ON c.client_id = d.client_id
         GROUP BY d.restaurant_id, c.client_id, c.login
    ),
    top_client AS (
        -- random() разрывает ничью по количеству заказов
        SELECT DISTINCT ON (ct.restaurant_id)
               ct.restaurant_id,
               ct.login
          FROM client_totals AS ct
         ORDER BY ct.restaurant_id, ct.order_count DESC, random()
    )
    SELECT r.restaurant_name::text,
           tp.product_name::text,
           coalesce(rt.total_amount, 0::numeric),
           rt.avg_amount,
           tc.login::text
      FROM fetisov_food.restaurant AS r
      LEFT JOIN restaurant_totals AS rt ON rt.restaurant_id = r.restaurant_id
      LEFT JOIN top_product AS tp ON tp.restaurant_id = r.restaurant_id
      LEFT JOIN top_client AS tc ON tc.restaurant_id = r.restaurant_id
     ORDER BY r.restaurant_name, r.restaurant_id;
$$;

CREATE PROCEDURE fetisov_food.courier_salary()
LANGUAGE plpgsql
SET search_path = pg_catalog, fetisov_food, exts
AS $$
DECLARE
    v_month_start timestamp without time zone := date_trunc('month', localtimestamp);
    v_year smallint := extract(year FROM localtimestamp)::smallint;
    v_month smallint := extract(month FROM localtimestamp)::smallint;
    v_row record;
    v_new_coefficient numeric(2, 1);
BEGIN
    FOR v_row IN
        SELECT c.courier_id,
               c.status,
               c.coefficient AS current_coefficient,
               cp.coefficient_used AS saved_coefficient,
               count(o.order_id)::integer AS delivered_count,
               coalesce(sum(o.commission), 0::numeric) AS commission_total
          FROM fetisov_food.courier AS c
          LEFT JOIN fetisov_food."order" AS o
            ON o.courier_id = c.courier_id
           AND o.status = 'доставлен'
           AND o.order_timestamp >= v_month_start
           AND o.order_timestamp < v_month_start + interval '1 month'
          LEFT JOIN fetisov_food.courier_pay AS cp
            ON cp.courier_id = c.courier_id
           AND cp.year = v_year
           AND cp.month = v_month
         GROUP BY c.courier_id, c.status, c.coefficient, cp.coefficient_used
    LOOP
        INSERT INTO fetisov_food.courier_pay (
            year,
            month,
            courier_id,
            amount,
            coefficient_used
        )
        VALUES (
            v_year,
            v_month,
            v_row.courier_id,
            round(
                coalesce(v_row.saved_coefficient, v_row.current_coefficient)
                * v_row.commission_total,
                2
            ),
            coalesce(v_row.saved_coefficient, v_row.current_coefficient)
        )
        ON CONFLICT (year, month, courier_id)
        DO UPDATE SET amount = EXCLUDED.amount;

        IF v_row.status <> 'уволен' THEN
            v_new_coefficient := CASE
                WHEN v_row.delivered_count <= 150 THEN 0.1
                WHEN v_row.delivered_count <= 250 THEN 0.2
                WHEN v_row.delivered_count <= 500 THEN 0.3
                ELSE 0.5
            END;

            UPDATE fetisov_food.courier
               SET coefficient = v_new_coefficient
             WHERE courier_id = v_row.courier_id;
        END IF;
    END LOOP;
END;
$$;
