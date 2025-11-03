#!/bin/bash

# Docker Compose Helper Script for Subscription Billing App

set -e

case "$1" in
  up)
    echo "Starting development environment..."
    docker compose up --build
    ;;
  down)
    echo "Stopping development environment..."
    docker compose down
    ;;
  build)
    echo "Building containers..."
    docker compose build
    ;;
  rails)
    shift
    echo "Running Rails command: rails $*"
    docker compose run --rm web rails "$@"
    ;;
  bundle)
    shift
    echo "Running Bundle command: bundle $*"
    docker compose run --rm web bundle "$@"
    ;;
  test)
    echo "Running tests..."
    docker compose --profile test run --rm test
    ;;
  console)
    echo "Opening Rails console..."
    docker compose run --rm web rails console
    ;;
  db-setup)
    echo "Setting up database..."
    docker compose run --rm web rails db:create db:migrate db:seed
    ;;
  db-reset)
    echo "Resetting database..."
    docker compose run --rm web rails db:drop db:create db:migrate db:seed
    ;;
  logs)
    echo "Showing logs..."
    docker compose logs -f
    ;;
  shell)
    echo "Opening shell in web container..."
    docker compose run --rm web bash
    ;;
  clean)
    echo "Cleaning up containers and volumes..."
    docker compose down -v
    docker system prune -f
    ;;
  *)
    echo "Usage: $0 {up|down|build|rails|bundle|test|console|db-setup|db-reset|logs|shell|clean}"
    echo ""
    echo "Commands:"
    echo "  up        - Start development environment"
    echo "  down      - Stop development environment"
    echo "  build     - Build containers"
    echo "  rails     - Run rails commands (e.g., ./dev.sh rails generate model User)"
    echo "  bundle    - Run bundle commands"
    echo "  test      - Run test suite"
    echo "  console   - Open Rails console"
    echo "  db-setup  - Create and migrate database"
    echo "  db-reset  - Reset database completely"
    echo "  logs      - Show container logs"
    echo "  shell     - Open bash shell in web container"
    echo "  clean     - Clean up containers and volumes"
    exit 1
    ;;
esac