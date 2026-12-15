CREATE PROCEDURE fetisov_food.insert_test_data(value integer)
LANGUAGE plpgsql
SET search_path = pg_catalog, fetisov_food, exts
AS $$
DECLARE
    -- алфавит слов: 16 строчных букв, по одной на каждую hex-цифру md5
    v_hex CONSTANT text := '0123456789abcdef';
    v_cyr CONSTANT text := 'абвгдежзиклмнопр';
    v_client_ids uuid[];
    v_courier_ids uuid[];
    v_category_ids uuid[];
    v_address_ids uuid[];
    v_restaurant_ids uuid[];
    v_product_ids uuid[];
    v_restaurant_statuses fetisov_food.restaurant_status[];
    v_courier_statuses fetisov_food.courier_status[];
    v_active_courier_statuses fetisov_food.courier_status[];
    v_product_statuses fetisov_food.product_status[];
    v_order_statuses fetisov_food.order_status[];
    v_payment_types fetisov_food.payment_type[];
    v_review_types fetisov_food.review_entity_type[];
    v_order_id uuid;
    v_order_ts timestamp without time zone;
    v_month_start timestamp without time zone;
    v_restaurant_no integer;
    v_restaurant_id uuid;
    v_client_no integer;
    v_address_no integer;
    v_courier_id uuid;
    v_status fetisov_food.order_status;
    v_item_count integer;
    v_item_offset integer;
    v_item_products uuid[];
    v_item_quantities integer[];
    v_product_id uuid;
    v_product_price numeric(12, 2);
    v_product_quantity integer;
    v_amount numeric(12, 2);
    v_commission numeric(12, 2);
    v_entity_type fetisov_food.review_entity_type;
    v_entity_id uuid;
BEGIN
    IF value IS NULL OR value < 1 THEN
        RAISE EXCEPTION 'value must be a positive integer'
            USING ERRCODE = '22023';
    END IF;

    v_restaurant_statuses := enum_range(NULL::fetisov_food.restaurant_status);
    v_courier_statuses := enum_range(NULL::fetisov_food.courier_status);
    v_active_courier_statuses := array_remove(
        v_courier_statuses,
        'уволен'::fetisov_food.courier_status
    );
    v_product_statuses := enum_range(NULL::fetisov_food.product_status);
    v_order_statuses := enum_range(NULL::fetisov_food.order_status);
    v_payment_types := enum_range(NULL::fetisov_food.payment_type);
    v_review_types := enum_range(NULL::fetisov_food.review_entity_type);

    -- идентификаторы заранее: связи между строками берутся по номеру элемента массива
    v_client_ids := ARRAY(SELECT exts.uuid_generate_v4() FROM generate_series(1, value));
    v_courier_ids := ARRAY(SELECT exts.uuid_generate_v4() FROM generate_series(1, value));
    v_category_ids := ARRAY(SELECT exts.uuid_generate_v4() FROM generate_series(1, value));
    v_restaurant_ids := ARRAY(SELECT exts.uuid_generate_v4() FROM generate_series(1, value));
    v_address_ids := ARRAY(SELECT exts.uuid_generate_v4() FROM generate_series(1, value * 5));
    v_product_ids := ARRAY(SELECT exts.uuid_generate_v4() FROM generate_series(1, value * 5));

    INSERT INTO fetisov_food.client (client_id, login, password, phone_number)
    SELECT v_client_ids[g.n],
           substr(md5(random()::text), 1, 12),
           md5(random()::text),
           '+79' || lpad(floor(random() * 1000000000)::bigint::text, 9, '0')
      FROM generate_series(1, value) AS g(n);

    -- минимум один активный курьер: первый курьер никогда не уволен (BR-6.6)
    INSERT INTO fetisov_food.courier (
        courier_id,
        last_name,
        first_name,
        patronymic,
        phone_number,
        status,
        hire_date,
        dismissal_date
    )
    SELECT s.courier_id,
           s.last_name,
           s.first_name,
           s.patronymic,
           s.phone_number,
           s.status,
           s.hire_date,
           CASE WHEN s.status = 'уволен'::fetisov_food.courier_status
                THEN s.hire_date + floor(random() * (current_date - s.hire_date))::integer
           END
      FROM (
          SELECT v_courier_ids[g.n] AS courier_id,
                 translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr) AS last_name,
                 translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr) AS first_name,
                 translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr) AS patronymic,
                 '+79' || lpad(floor(random() * 1000000000)::bigint::text, 9, '0') AS phone_number,
                 CASE WHEN g.n = 1
                      THEN v_active_courier_statuses[
                          1 + floor(random() * cardinality(v_active_courier_statuses))::integer
                      ]
                      ELSE v_courier_statuses[
                          1 + floor(random() * cardinality(v_courier_statuses))::integer
                      ]
                 END AS status,
                 current_date - floor(random() * 180)::integer AS hire_date
            FROM generate_series(1, value) AS g(n)
      ) AS s;

    INSERT INTO fetisov_food.product_category (product_category_id, product_category_name)
    SELECT v_category_ids[g.n],
           translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
      FROM generate_series(1, value) AS g(n);

    -- номера 1..value — адреса ресторанов, остальные value*4 — адреса клиентов
    INSERT INTO fetisov_food.address (address_id, street, house_number, apartment_office)
    SELECT v_address_ids[g.n],
           translate(left(md5(random()::text), 6 + floor(random() * 6)::integer), v_hex, v_cyr),
           (1 + floor(random() * 200)::integer)::text
               || CASE WHEN random() < 0.2
                       THEN 'к' || (1 + floor(random() * 4)::integer)::text
                       ELSE ''
                  END,
           CASE WHEN random() < 0.5
                THEN (1 + floor(random() * 300)::integer)::text
           END
      FROM generate_series(1, value * 5) AS g(n);

    INSERT INTO fetisov_food.client_address (client_id, address_id)
    SELECT v_client_ids[c.n],
           v_address_ids[value + (c.n - 1) * 4 + s.n]
      FROM generate_series(1, value) AS c(n)
      CROSS JOIN generate_series(1, 4) AS s(n);

    INSERT INTO fetisov_food.restaurant (
        restaurant_id,
        restaurant_name,
        address_id,
        description,
        work_start,
        work_end,
        inn,
        ogrn,
        settlement_account,
        rating,
        status
    )
    SELECT v_restaurant_ids[g.n],
           translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
               || ' '
               || translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr),
           v_address_ids[g.n],
           translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
               || ' '
               || translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr),
           make_time(8 + floor(random() * 4)::integer, 0, 0),
           make_time(20 + floor(random() * 3)::integer, 0, 0),
           lpad(floor(random() * 10000000000)::bigint::text, 10, '0'),
           lpad(floor(random() * 10000000000000)::bigint::text, 13, '0'),
           lpad(floor(random() * 10000000000)::bigint::text, 10, '0')
               || lpad(floor(random() * 10000000000)::bigint::text, 10, '0'),
           NULL,
           v_restaurant_statuses[1 + floor(random() * cardinality(v_restaurant_statuses))::integer]
      FROM generate_series(1, value) AS g(n);

    -- блюда 5 на ресторан: блюдо n принадлежит ресторану ((n - 1) / 5) + 1
    -- цена от 1 000 до 8 000 000 ₽ (логарифмически равномерно), минимум совпадает с BR-1.8
    INSERT INTO fetisov_food.product (
        product_id,
        product_name,
        product_category_id,
        price,
        restaurant_id,
        photo_url,
        rating,
        status,
        description
    )
    SELECT v_product_ids[g.n],
           translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
               || ' '
               || translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr),
           v_category_ids[1 + floor(random() * value)::integer],
           round((1000 * power(8000, random()))::numeric, 2),
           v_restaurant_ids[((g.n - 1) / 5) + 1],
           CASE WHEN random() < 0.5
                THEN 'https://photos.example.com/' || md5(random()::text) || '.jpg'
           END,
           NULL,
           v_product_statuses[1 + floor(random() * cardinality(v_product_statuses))::integer],
           translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
               || ' '
               || translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
               || ' '
               || translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
      FROM generate_series(1, value * 5) AS g(n);

    -- заказы: по одному на номер, каждый с одним успешным платежом и одним отзывом
    FOR i IN 1..value * 5 LOOP
        v_order_id := exts.uuid_generate_v4();
        v_restaurant_no := ((i - 1) % value) + 1;
        v_restaurant_id := v_restaurant_ids[v_restaurant_no];
        v_client_no := 1 + floor(random() * value)::integer;
        v_address_no := value + (v_client_no - 1) * 4 + 1 + floor(random() * 4)::integer;
        v_courier_id := v_courier_ids[1 + floor(random() * value)::integer];
        v_status := v_order_statuses[1 + floor(random() * cardinality(v_order_statuses))::integer];

        -- время заказа внутри одного из 6 последних месяцев (текущий — до текущего момента)
        v_month_start := date_trunc('month', localtimestamp)
                         - make_interval(months => floor(random() * 6)::integer);
        v_order_ts := v_month_start + random() * (
            LEAST(v_month_start + interval '1 month', localtimestamp) - v_month_start
        );

        -- 1–3 разных блюда из ресторана заказа, количество 1–3
        v_item_count := 1 + floor(random() * 3)::integer;
        v_item_offset := floor(random() * 5)::integer;
        v_item_products := '{}';
        v_item_quantities := '{}';
        v_amount := 0;
        FOR s IN 0 .. v_item_count - 1 LOOP
            v_product_id := v_product_ids[(v_restaurant_no - 1) * 5 + ((v_item_offset + s) % 5) + 1];
            v_product_quantity := 1 + floor(random() * 3)::integer;
            SELECT p.price
              INTO v_product_price
              FROM fetisov_food.product AS p
             WHERE p.product_id = v_product_id;
            v_item_products := v_item_products || v_product_id;
            v_item_quantities := v_item_quantities || v_product_quantity;
            v_amount := v_amount + v_product_price * v_product_quantity;
        END LOOP;
        v_commission := round(v_amount * 0.10, 2);

        -- курьер назначен каждому заказу (BR-7.5: доставку выполняет курьер)
        INSERT INTO fetisov_food."order" (
            order_id,
            courier_id,
            client_id,
            address_id,
            restaurant_id,
            order_timestamp,
            delivery_timestamp,
            order_amount,
            commission,
            total_amount,
            status,
            description
        )
        VALUES (
            v_order_id,
            v_courier_id,
            v_client_ids[v_client_no],
            v_address_ids[v_address_no],
            v_restaurant_id,
            v_order_ts,
            CASE WHEN v_status = 'доставлен'
                 THEN LEAST(v_order_ts + random() * interval '90 minutes', localtimestamp)
            END,
            v_amount,
            v_commission,
            v_amount + v_commission,
            v_status,
            translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
                || ' '
                || translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
                || ' '
                || translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
        );

        INSERT INTO fetisov_food.order_structure (order_id, product_id, quantity)
        SELECT v_order_id, t.product_id, t.quantity
          FROM unnest(v_item_products, v_item_quantities) AS t(product_id, quantity);

        -- ровно одна попытка оплаты на заказ и она успешна (BR-8.1), сумма = total_amount (BR-8.4)
        INSERT INTO fetisov_food.payment (
            order_id,
            payment_type,
            amount,
            transaction_id,
            transaction_timestamp,
            status
        )
        VALUES (
            v_order_id,
            v_payment_types[1 + floor(random() * cardinality(v_payment_types))::integer],
            v_amount + v_commission,
            md5(random()::text),
            LEAST(v_order_ts + random() * interval '1 hour', localtimestamp),
            'успех'::fetisov_food.payment_status
        );

        v_entity_type := v_review_types[1 + floor(random() * cardinality(v_review_types))::integer];
        v_entity_id := CASE v_entity_type
                           WHEN 'блюдо' THEN v_item_products[
                               1 + floor(random() * cardinality(v_item_products))::integer
                           ]
                           WHEN 'ресторан' THEN v_restaurant_id
                           ELSE v_order_id
                       END;

        INSERT INTO fetisov_food.review (
            client_id,
            review_timestamp,
            entity_id,
            entity_type,
            order_id,
            description,
            photo_url,
            rating
        )
        VALUES (
            v_client_ids[v_client_no],
            LEAST(v_order_ts + random() * interval '1 day', localtimestamp),
            v_entity_id,
            v_entity_type,
            v_order_id,
            translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr)
                || ' '
                || translate(left(md5(random()::text), 4 + floor(random() * 6)::integer), v_hex, v_cyr),
            CASE WHEN random() < 0.5
                 THEN 'https://photos.example.com/' || md5(random()::text) || '.jpg'
            END,
            (1 + floor(random() * 5))::numeric(2, 1)
        );
    END LOOP;

    -- courier_pay: 6 месяцев на каждого курьера (текущий = 0, самый давний = 5)
    -- коэффициент месяца задаётся числом доставок предыдущего месяца (BR-10.2);
    -- для самого давнего месяца — начальный 0.1 (BR-6.5)
    INSERT INTO fetisov_food.courier_pay (year, month, courier_id, amount, coefficient_used)
    WITH months AS (
        SELECT g.k,
               date_trunc('month', localtimestamp) - make_interval(months => g.k) AS month_start
          FROM generate_series(0, 5) AS g(k)
    ),
    monthly AS (
        SELECT c.courier_id,
               m.k,
               m.month_start,
               count(o.order_id) AS delivered_count,
               coalesce(sum(o.commission), 0::numeric) AS commission_sum
          FROM unnest(v_courier_ids) AS c(courier_id)
          CROSS JOIN months AS m
          LEFT JOIN fetisov_food."order" AS o
            ON o.courier_id = c.courier_id
           AND o.status = 'доставлен'
           AND o.order_timestamp >= m.month_start
           AND o.order_timestamp < m.month_start + interval '1 month'
         GROUP BY c.courier_id, m.k, m.month_start
    ),
    with_previous AS (
        SELECT mo.courier_id,
               mo.month_start,
               mo.commission_sum,
               coalesce(
                   lead(mo.delivered_count) OVER (PARTITION BY mo.courier_id ORDER BY mo.k),
                   0
               ) AS previous_delivered
          FROM monthly AS mo
    )
    SELECT extract(year FROM wp.month_start)::smallint,
           extract(month FROM wp.month_start)::smallint,
           wp.courier_id,
           round(
               (CASE
                    WHEN wp.previous_delivered <= 150 THEN 0.1
                    WHEN wp.previous_delivered <= 250 THEN 0.2
                    WHEN wp.previous_delivered <= 500 THEN 0.3
                    ELSE 0.5
                END) * wp.commission_sum,
               2
           ),
           CASE
               WHEN wp.previous_delivered <= 150 THEN 0.1
               WHEN wp.previous_delivered <= 250 THEN 0.2
               WHEN wp.previous_delivered <= 500 THEN 0.3
               ELSE 0.5
           END
      FROM with_previous AS wp;

    -- courier.coefficient — коэффициент на следующий месяц по доставкам текущего месяца
    UPDATE fetisov_food.courier AS c
       SET coefficient = CASE
           WHEN cm.delivered_count <= 150 THEN 0.1
           WHEN cm.delivered_count <= 250 THEN 0.2
           WHEN cm.delivered_count <= 500 THEN 0.3
           ELSE 0.5
       END
      FROM (
          SELECT o.courier_id,
                 count(*)::integer AS delivered_count
            FROM fetisov_food."order" AS o
           WHERE o.status = 'доставлен'
             AND o.order_timestamp >= date_trunc('month', localtimestamp)
             AND o.order_timestamp < date_trunc('month', localtimestamp) + interval '1 month'
           GROUP BY o.courier_id
      ) AS cm
     WHERE c.courier_id = cm.courier_id
       AND c.status <> 'уволен';
END;
$$;
