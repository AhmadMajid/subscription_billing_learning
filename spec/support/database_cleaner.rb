require 'database_cleaner/active_record'

RSpec.configure do |config|
  config.before(:suite) do
    # Allow remote database URL for Docker setup
    DatabaseCleaner.allow_remote_database_url = true
    # Clean the database completely before running the test suite
    DatabaseCleaner.clean_with(:truncation)
  end

  config.before(:each) do
    # Use transactions for speed, unless the test is tagged otherwise
    DatabaseCleaner.strategy = :transaction
    DatabaseCleaner.start
  end

  config.before(:each, type: :feature) do
    # Features tests often need to share data between threads
    # Use truncation instead of transactions
    DatabaseCleaner.strategy = :truncation
  end

  config.before(:each, js: true) do
    # JavaScript tests also need truncation
    DatabaseCleaner.strategy = :truncation
  end

  config.after(:each) do
    DatabaseCleaner.clean
  end
end