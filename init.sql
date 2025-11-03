-- Create test database (development is created by POSTGRES_DB env var)
CREATE DATABASE subscription_billing_test;

-- Grant privileges
GRANT ALL PRIVILEGES ON DATABASE subscription_billing_development TO postgres;
GRANT ALL PRIVILEGES ON DATABASE subscription_billing_test TO postgres;
