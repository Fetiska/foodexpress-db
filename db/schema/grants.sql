DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
          FROM pg_catalog.pg_roles
         WHERE rolname = 'inspector'
    ) THEN
        CREATE ROLE inspector LOGIN PASSWORD 'NetoSQL2025';
    ELSE
        RAISE NOTICE 'role inspector already exists: password and attributes left unchanged';
    END IF;
END;
$$;

GRANT ALL PRIVILEGES ON SCHEMA fetisov_food TO inspector;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA fetisov_food TO inspector;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA fetisov_food TO inspector;
GRANT EXECUTE ON ALL ROUTINES IN SCHEMA fetisov_food TO inspector;

GRANT USAGE ON SCHEMA information_schema, pg_catalog, exts TO inspector;
GRANT EXECUTE ON FUNCTION exts.uuid_generate_v4() TO inspector;
