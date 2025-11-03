#!/bin/bash
set -e

# Remove a potentially pre-existing server.pid for Rails.
rm -f /app/tmp/pids/server.pid

# Only wait for PostgreSQL if we're running a Rails command that needs the database
if [[ "$1" == "rails" && ("$2" == "server" || "$2" == "console" || "$2" == "db:migrate" || "$2" == "db:seed" || "$2" == "db:setup") ]]; then
  # Check if pg_isready is available (only when running with database services)
  if command -v pg_isready &> /dev/null; then
    until pg_isready -h db -p 5432 -U postgres; do
      echo "Waiting for PostgreSQL..."
      sleep 2
    done
  fi
fi

# Run the command
exec "$@"
