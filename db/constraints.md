# обоснование ограничений

структура по `templates/constraints.md`
ссылки `BR-N.M` ведут в `docs/company-rules.md`

## enum-типы

все значения записаны через `CREATE TYPE ... AS ENUM` (BR-11.5), значения взяты из BR без изменений

| тип | значения | BR |
|---|---|---|
| `restaurant_status` | `активен`, `неактивен` | BR-4.3 |
| `product_status` | `доступно`, `нет_в_наличии`, `архив` | BR-5.5 |
| `courier_status` | `свободен`, `занят`, `на_доставке`, `уволен` | BR-6.2 |
| `order_status` | `создан`, `готовится`, `в_доставке`, `доставлен`, `отменён` | BR-7.7 |
| `order_pay_status` | `ожидает`, `оплачен`, `ошибка` | BR-7.9, BR-8.7 |
| `payment_status` | `успех`, `ошибка`, `в_обработке` | BR-8.2 |
| `payment_type` | `карта`, `наличные`, `безнал` | BR-8.2 |
| `review_entity_type` | `блюдо`, `ресторан`, `заказ` | BR-9.1 |

изменений значений относительно BR нет

## первичные ключи

| таблица | ключ | тип |
|---|---|---|
| `client`, `address`, `restaurant`, `courier`, `product_category`, `product`, `"order"`, `payment`, `review` | `<таблица>_id` | `uuid` (BR-11.1) |
| `client_address` | (`client_id`, `address_id`) | `uuid`, `uuid` |
| `order_structure` | (`order_id`, `product_id`) | `uuid`, `uuid` |
| `courier_pay` | (`year`, `month`, `courier_id`) | `smallint`, `smallint`, `uuid` |

`courier_pay` — составной ключ по календарному месяцу и курьеру, одна запись на курьера и месяц (BR-10.3)

## CHECK-ограничения

| таблица | столбец | условие | BR | обоснование |
|---|---|---|---|---|
| `client` | `login` | `length(btrim(login)) > 0` | BR-2.1, BR-11.3 | у клиента должен быть непустой логин |
| `client` | `password` | `password ~ '^[0-9a-f]{32}$'` | BR-2.3 | по BR-2.3 хранится сгенерированный MD5-хеш (32 hex-символа) |
| `client` | `phone_number` | `length(btrim(phone_number)) > 0` | BR-2.1, BR-11.3 | у клиента должен быть непустой телефон |
| `address` | `street` | `length(btrim(street)) > 0` | BR-3.1, BR-11.3 | у адреса должна быть улица |
| `address` | `house_number` | `length(btrim(house_number)) > 0` | BR-3.1, BR-11.3 | у адреса должен быть номер дома |
| `address` | `apartment_office` | `apartment_office IS NULL OR length(btrim(apartment_office)) > 0` | BR-3.2 | квартира или офис может отсутствовать, но пустая строка вместо отсутствия запрещена |
| `restaurant` | `restaurant_name` | `length(btrim(restaurant_name)) > 0` | BR-4.1, BR-11.3 | у ресторана должно быть название |
| `restaurant` | `description` | `length(btrim(description)) > 0` | BR-4.1, BR-11.3 | у ресторана должно быть описание |
| `restaurant` | `inn` | `inn ~ '^[0-9]{10}$'` | BR-4.5 | ИНН — ровно 10 цифр, атомарное поле (1НФ) |
| `restaurant` | `ogrn` | `ogrn ~ '^[0-9]{13}$'` | BR-4.5 | ОГРН — ровно 13 цифр, атомарное поле (1НФ) |
| `restaurant` | `settlement_account` | `settlement_account ~ '^[0-9]{20}$'` | BR-4.5 | расчётный счёт — ровно 20 цифр, атомарное поле (1НФ) |
| `restaurant` | `rating` | `rating IS NULL OR rating BETWEEN 0 AND 5` | BR-4.2, BR-9.6 | средний рейтинг в диапазоне 0–5, пусто до первого отзыва |
| `restaurant` | `work_start`, `work_end` | `work_end > work_start` | BR-4.4 | ресторан закрывается позже, чем открывается |
| `courier` | `last_name`, `first_name`, `patronymic` | все три `length(btrim(...)) > 0` | BR-6.1 | ФИО курьера непустое; разбито на три атомарных поля (1НФ) |
| `courier` | `phone_number` | `length(btrim(phone_number)) > 0` | BR-6.1 | у курьера должен быть телефон |
| `courier` | `coefficient` | `coefficient BETWEEN 0.1 AND 0.5` | BR-6.4 | коэффициент выплаты ограничен диапазоном 0.1–0.5 |
| `courier` | `status`, `dismissal_date` | `status <> 'уволен' OR dismissal_date IS NOT NULL` | BR-6.3 | уволенному курьеру нужна дата увольнения |
| `courier` | `dismissal_date`, `hire_date` | `dismissal_date IS NULL OR dismissal_date >= hire_date` | BR-6.3 | курьер не может быть уволен раньше найма |
| `courier_pay` | `month` | `month BETWEEN 1 AND 12` | BR-10.2 | календарный месяц |
| `courier_pay` | `amount` | `amount >= 0` | BR-10.4 | зарплата не отрицательна |
| `courier_pay` | `coefficient_used` | `coefficient_used BETWEEN 0.1 AND 0.5` | BR-6.4, BR-10.2 | применённый коэффициент из допустимого диапазона |
| `product_category` | `product_category_name` | `length(btrim(product_category_name)) > 0` | BR-5.7, BR-11.3 | у категории должно быть название |
| `product` | `product_name` | `length(btrim(product_name)) > 0` | BR-5.2, BR-11.3 | у блюда должно быть название |
| `product` | `description` | `length(btrim(description)) > 0` | BR-5.2, BR-11.3 | у блюда должно быть описание |
| `product` | `price` | `price >= 0` | BR-5.3 | цена не отрицательна; минимум 1000 не задан, поэтому 0 допустим |
| `product` | `rating` | `rating IS NULL OR rating BETWEEN 0 AND 5` | BR-5.4, BR-9.6 | средний рейтинг 0–5, пусто до первого отзыва |
| `"order"` | `description` | `length(btrim(description)) > 0` | BR-7.1, BR-11.3 | у заказа должно быть описание |
| `"order"` | `order_amount` | `order_amount >= 0` | BR-7.10 | сумма блюд не отрицательна |
| `"order"` | `commission` | `commission = round(order_amount * 0.10, 2)` | BR-1.4, BR-7.10 | комиссия 10% суммы блюд, округление до копеек |
| `"order"` | `total_amount` | `total_amount = order_amount + commission` | BR-7.10 | общая сумма — сумма блюд и комиссии |
| `"order"` | `total_amount` | `total_amount >= 1000` | BR-1.8, BR-7.11 | минимальный заказ 1000 ₽ |
| `"order"` | `delivery_timestamp` | `delivery_timestamp IS NULL OR delivery_timestamp >= order_timestamp` | BR-7.13 | доставка не раньше создания заказа |
| `"order"` | `status`, `delivery_timestamp` | `status <> 'доставлен' OR delivery_timestamp IS NOT NULL` | BR-7.12 | у доставленного заказа есть время доставки |
| `"order"` | `status`, `courier_id` | `status NOT IN ('в_доставке', 'доставлен') OR courier_id IS NOT NULL` | BR-7.5, FOOD-101 | заказ в доставке или доставленный имеет курьера; у созданного курьера может не быть |
| `payment` | `amount` | `amount > 0` | BR-8.2, BR-8.4 | сумма попытки положительна; равенство сумме заказа проверяет триггер `validate_payment_amount` |
| `payment` | `transaction_id` | `length(btrim(transaction_id)) > 0` | BR-8.2, BR-8.3 | внешний идентификатор транзакции не пустой |
| `order_structure` | `quantity` | `quantity > 0` | BR-7.15 | количество положительно |
| `review` | `description` | `length(btrim(description)) > 0` | BR-9.3, BR-11.3 | у отзыва должен быть текст |
| `review` | `rating` | `rating BETWEEN 1 AND 5` | BR-9.4 | рейтинг отзыва от 1 до 5 |

## UNIQUE-ограничения и индексы

| таблица | столбцы | BR | обоснование |
|---|---|---|---|
| `client` | `login` | BR-2.2 | логин уникален |
| `client` | `phone_number` | BR-2.2 | телефон уникален |
| `address` | `street`, `house_number`, `apartment_office` | BR-3.3, BR-3.4 | `NULLS NOT DISTINCT`: адрес без квартиры (`NULL`) тоже хранится один раз; клиенты делят адрес через `client_address`, а не дублями строк |
| `restaurant` | `address_id` | BR-3.3 | два ресторана не делят один адрес |
| `payment` | `transaction_id` | BR-8.3 | внешний идентификатор транзакции уникален |
| `payment` | `order_id` при `WHERE status = 'успех'` | BR-8.1 | частичный уникальный индекс: не больше одной успешной попытки на заказ |
| `review` | `order_id`, `entity_type`, `entity_id` | BR-9.5 | не больше одного отзыва на объект в рамках заказа |
| `client_address` | (`client_id`, `address_id`) первичный ключ | BR-2.5 | адрес связан с клиентом не больше одного раза |
| `order_structure` | (`order_id`, `product_id`) первичный ключ | BR-7.16 | блюдо встречается в заказе один раз, количество растёт |
| `courier_pay` | (`year`, `month`, `courier_id`) первичный ключ | BR-10.3 | одна запись выплаты на курьера и месяц |

## FK-ограничения

| таблица | столбцы | → таблица | BR | обоснование |
|---|---|---|---|---|
| `client_address` | `client_id` | `client` | BR-2.4 | связь адреса относится к клиенту |
| `client_address` | `address_id` | `address` | BR-2.4 | связь клиента относится к адресу |
| `restaurant` | `address_id` | `address` | BR-3.3 | у ресторана есть адрес |
| `courier_pay` | `courier_id` | `courier` | BR-10.2 | выплата относится к курьеру |
| `product` | `product_category_id` | `product_category` | BR-5.1 | у блюда есть категория |
| `product` | `restaurant_id` | `restaurant` | BR-5.1 | блюдо принадлежит ресторану |
| `"order"` | `courier_id` | `courier` | BR-7.5 | назначенный курьер доставляет заказ |
| `"order"` | `client_id` | `client` | BR-7.1, BR-7.2 | заказ оформил клиент |
| `"order"` | `address_id` | `address` | BR-7.4 | у заказа есть адрес доставки |
| `"order"` | `restaurant_id` | `restaurant` | BR-7.2 | заказ относится к одному ресторану |
| `"order"` | `client_id`, `address_id` | `client_address` | BR-7.4 | адрес доставки принадлежит клиенту заказа (ловушка 2) |
| `payment` | `order_id` | `"order"` | BR-8.1 | попытка оплаты относится к заказу |
| `order_structure` | `order_id` | `"order"` | BR-7.14 | позиция относится к заказу |
| `order_structure` | `product_id` | `product` | BR-7.14 | позиция ссылается на существующее блюдо |
| `review` | `client_id` | `client` | BR-9.2 | отзыв оставил клиент |
| `review` | `order_id` | `"order"` | BR-9.2 | отзыв связан с заказом |

цели отзыва (`review.entity_id`) внешним ключом не проверяются, см. ловушку 4

## NOT NULL: только бизнес-обязательные

по BR-11.3 всё, что не перечислено в разделе NULL, обязательно
ниже только поля, где бизнес требует явно

| таблица | столбец | BR | обоснование |
|---|---|---|---|
| `client` | `login`, `password`, `phone_number` | BR-2.1, BR-2.3 | регистрация требует логин, пароль и телефон |
| `restaurant` | `inn`, `ogrn`, `settlement_account` | BR-4.5 | реквизиты ресторана обязательны (1НФ, отдельные поля) |
| `courier` | `last_name`, `first_name`, `patronymic`, `phone_number`, `hire_date` | BR-6.1 | ФИО, телефон и дата найма обязательны |
| `product` | `price`, `status` | BR-5.3, BR-5.5 | цена и статус блюда обязательны |
| `"order"` | `status`, `order_amount`, `commission`, `total_amount` | BR-7.7, BR-7.10 | статус и суммы заказа обязательны |
| `payment` | `payment_type`, `amount`, `transaction_id`, `status` | BR-8.2, BR-8.3 | тип, сумма, внешний ID и статус попытки обязательны |
| `order_structure` | `quantity` | BR-7.15 | количество положительно и обязательно |
| `review` | `rating`, `description` | BR-9.3, BR-9.4 | текст и рейтинг отзыва обязательны |

## NULL: осознанно разрешено

| таблица | столбец | BR | почему NULL |
|---|---|---|---|
| `address` | `apartment_office` | BR-3.2 | в адресе может не быть квартиры или офиса |
| `restaurant` | `rating` | BR-4.2, BR-9.6 | до первого отзыва рейтинга нет |
| `courier` | `dismissal_date` | BR-6.3 | у работающего курьера даты увольнения нет |
| `product` | `photo_url` | BR-5.6 | фотография блюда необязательна |
| `product` | `rating` | BR-5.4, BR-9.6 | до первого отзыва рейтинга нет |
| `"order"` | `courier_id` | BR-7.5, FOOD-101 | курьер назначается после оформления; пока заказ `создан` или `готовится`, курьера может не быть |
| `"order"` | `delivery_timestamp` | BR-7.12 | до доставки времени доставки нет |
| `review` | `photo_url` | BR-9.3 | фотография отзыва необязательна |

тестовые данные назначают курьера всем заказам, поэтому `courier_id IS NULL` в генерации не встречается (проверка C.6)

## DEFAULT и GENERATED

| таблица | столбец | значение | обоснование |
|---|---|---|---|
| одиночные первичные ключи `*_id` | значение по умолчанию | `exts.uuid_generate_v4()` | BR-11.1 |
| `courier` | `coefficient` | `0.1` | BR-6.5, начальный коэффициент |
| `"order"` | `order_timestamp` | `localtimestamp` | BR-7.1, BR-11.2 |
| `"order"` | `pay_status` | `'ожидает'` | BR-8.7, до первой попытки оплаты |
| `payment` | `transaction_timestamp` | `localtimestamp` | BR-8.2, BR-11.2 |
| `review` | `review_timestamp` | `localtimestamp` | BR-9.3, BR-11.2 |

`GENERATED ALWAYS AS` не используется для `commission` и `total_amount`: приложение записывает эти значения по BR-7.10, а CHECK проверяет формулу. так значения видны в записи заказа и не пересчитываются молча. открытый вопрос: если преподаватель ждёт `GENERATED`, замена делается в `02_tables.sql` и `03_constraints.sql`

## ловушки

### ловушка 1: `payment` — неполная сущность

атрибуты попытки оплаты (BR-8.2): `payment_id` (ключ), `order_id` (FK на заказ), `payment_type`, `amount`, `transaction_id`, `transaction_timestamp`, `status`
- `payment_type` добавлен в `payment`, потому что BR-8.6 относит тип оплаты к попытке
- `transaction_id` уникален и не пуст (BR-8.3), идентификатор приходит от провайдера, карта не хранится (BR-8.5)
- `pay_status` — производное поле: `sync_order_pay_status` поддерживает его по попыткам (BR-8.7), `validate_order_pay_status` не даёт записать значение, которое не совпадает с попытками

### ловушка 2: `order.address_id` — принадлежность клиенту (BR-7.4)

составной внешний ключ `fk_order_client_address` (`client_id`, `address_id`) → `client_address` (`client_id`, `address_id`)
- составной ключ `client_address` уже запрещает дубликаты (BR-2.5)
- отдельного триггера нет, проверка выполняется самой БД

### ловушка 3: `order_structure` — один ресторан в заказе (BR-7.3)

внешний ключ не выразит правило, потому что ресторан заказа (`order.restaurant_id`) и ресторан блюда (`product.restaurant_id`) лежат в разных таблицах
- `validate_order_structure_restaurant` проверяет при вставке и при смене заказа или блюда в позиции, что блюдо принадлежит ресторану заказа
- `validate_order_restaurant_update` не даёт поменять ресторан заказа, если позиции относятся к другому ресторану
- `validate_product_restaurant_update` не даёт перенести блюдо в ресторан, отличный от ресторана заказов, в которых оно уже есть

### ловушка 4: `review` — полиморфизм (BR-9.1)

`entity_type` и `entity_id` указывают на `product`, `restaurant` или `"order"`, поэтому один внешний ключ невозможен
- `validate_review_target` проверяет при вставке и изменении: отзыв оставил клиент этого заказа, а цель — сам заказ, его ресторан или одно из его блюд (BR-9.2)
- `fk_review_client` и `fk_review_order` проверяют клиента и заказ по обычным ключам
- `uq_review_order_entity` не даёт два отзыва на один объект в заказе (BR-9.5)
- `validate_order_structure_review_integrity` запрещает менять или удалять позицию заказа, на которую есть отзыв на блюдо (BR-9.2)

## попытки оплаты в тестовых данных

BR-8.1 требует ровно одну успешную попытку на заказ. шаблон преподавателя (`C.3`, `D.8`) ждёт 50 платежей на 50 заказов
- причина: BR-8.1 требует ровно одну успешную попытку на заказ, BR-11.7 задаёт 50 платежей на 50 заказов, шаблон `C.3` ждёт 50 строк; значит у каждого заказа ровно одна попытка, и она успешна
- поэтому генератор создаёт одну попытку на заказ, её статус `успех`, тип оплаты случайный из `enum_range()`; это единственный статус, который генератор не варьирует (открытый вопрос в `review.md`, пункт 7)
- статус `ошибка` проверяет `payments.sql`: неуспешная попытка рядом с успешной не меняет `pay_status`, вторая успешная отклоняется индексом, а без успешной попытки статус становится `ошибка` (BR-8.7); статус `в_обработке` схема допускает, отдельно не проверено
- в `samples/all_examples.sql` (пункт 8c) предложено 1–3 попытки на заказ; этот вариант расходится с `C.3` и BR-11.7, поэтому не выбран

## бизнес-правила, которые проверяют триггеры

- `validate_order_structure_restaurant`, `validate_order_restaurant_update`, `validate_product_restaurant_update` — блюда заказа принадлежат ресторану заказа (BR-7.3)
- `ensure_order_has_items` — в конце транзакции у каждого заказа есть хотя бы одна позиция (BR-7.14)
- `validate_review_target` — цель отзыва принадлежит заказу клиента (BR-9.1, BR-9.2)
- `validate_order_structure_review_integrity` — изменение позиции не отрывает отзыв от блюда (BR-9.2)
- `validate_payment_amount`, `validate_order_payment_amounts` — сумма каждой попытки равна сумме заказа (BR-8.4)
- `sync_order_pay_status`, `validate_order_pay_status` — статус оплаты по попыткам (BR-8.7)
- `rating_change` — пересчитывает средние рейтинги блюд и ресторанов при вставке, удалении и изменении `entity_type`, `entity_id` или `rating` отзыва (BR-9.6); `recalc_entity_rating` пересчитывает один объект
- при `UPDATE` без смены цели пересчитывается один объект, при переносе отзыва на другой объект — оба: старый теряет отзыв, новый получает его

## нормализация (3НФ)

- схема содержит 12 таблиц и представление `how_much_money` (BR-11.9)
- все столбцы атомарны (1НФ): ФИО курьера разбито на фамилию, имя и отчество, реквизиты ресторана — на ИНН, ОГРН и расчётный счёт
- неключевые поля связей и выплат зависят от полного ключа (2НФ): `courier_pay.amount` и `coefficient_used` зависят от `(year, month, courier_id)`
- транзитивных зависимостей между неключевыми полями нет, кроме перечисленных ниже исключений (3НФ)

исключения:
- `order.commission` и `order.total_amount` — производные поля по BR-7.10, хранятся для записи заказа и отчёта; формулы проверяет CHECK
- `product.rating` и `restaurant.rating` — агрегаты по отзывам (BR-9.6), поддерживаются `rating_change`; это денормализация для скорости чтения
- `order.pay_status` — агрегат по попыткам оплаты (BR-8.7), поддерживается триггерами
- `review.client_id` дублирует `order.client_id` через `order_id`: это транзитивная зависимость. ERD требует этот внешний ключ, равенство проверяет `validate_review_target`. открытый вопрос к преподавателю: допустимо ли это в 3НФ
- `review.entity_type` и `review.entity_id` — полиморфная связь, см. ловушку 4

## числовые диапазоны

- `courier_pay.amount` и все суммы заказов — `numeric(12, 2)`, до 9 999 999 999,99 ₽: допускают блюдо за 8 000 000 ₽ и выплату в миллионы
- `courier.coefficient` и `courier_pay.coefficient_used` — `numeric(2, 1)`: значения 0.1–0.5 точны
- `review.rating` — `numeric(2, 1)` с CHECK 1–5, `restaurant.rating` и `product.rating` — `numeric(3, 2)` с CHECK 0–5
