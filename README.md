# Subscription Billing Platform

A multi-tenant subscription billing test built with Ruby on Rails. This application provides subscription management, billing, invoicing, and payment processing capabilities for SaaS businesses.

## Features

### Core Functionality
- **Multi-Tenant Architecture**: Complete tenant isolation with secure data separation
- **Subscription Management**: Full subscription lifecycle (trial → active → canceled/expired)
- **Flexible Billing Plans**: Monthly/yearly billing with configurable pricing and features
- **Invoice Generation**: Automated invoice creation and management
- **Payment Processing**: Payment tracking and reconciliation
- **Background Jobs**: Asynchronous processing with Sidekiq for renewals, reminders, and cleanup

### Security & Compliance
- **Session-Based Authentication**: Secure HTTP-only cookie authentication
- **Role-Based Access Control**: Owner, admin, and member roles with appropriate permissions
- **SQL Injection Protection**: Built-in parameter validation and sanitization
- **Request Logging**: Comprehensive security event logging
- **Rate Limiting Ready**: Infrastructure prepared for production rate limiting

### Developer Experience
- **OpenAPI Documentation**: Interactive API docs with Swagger UI
- **Docker Development**: Complete Docker Compose setup for development and testing
- **Comprehensive Testing**: RSpec test suite with factories and integration tests
- **Background Job Monitoring**: Sidekiq Web UI for job monitoring
- **Health Checks**: Multiple health check endpoints for monitoring

## Requirements

- **Ruby**: 3.2.3
- **Rails**: 7.1.5+
- **Database**: PostgreSQL 15+
- **Background Jobs**: Redis 7+
- **Docker**: Docker and Docker Compose (for development)
- **Node.js**: 18+ (for TypeScript type generation)

## 🛠 Installation

### Quick Start with Docker (Recommended)

```bash
# Clone the repository
git clone <repository-url>
cd subscription_billing

# Start the development environment
./dev.sh up
```

This will:
- Build and start all containers (web, database, Redis)
- Create and migrate the database
- Start the Rails server on http://localhost:3000
- Start Sidekiq for background job processing

### Manual Installation

```bash
# Install dependencies
bundle install
npm install

# Setup database
rails db:create db:migrate db:seed

# Start Redis (required for Sidekiq)
redis-server

# Start Sidekiq (in separate terminal)
bundle exec sidekiq -C config/sidekiq.yml

# Start Rails server
rails server
```

## Docker Development

The `dev.sh` script provides convenient Docker Compose commands:

```bash
# Development commands
./dev.sh up          # Start development environment
./dev.sh down        # Stop development environment
./dev.sh logs        # View container logs
./dev.sh shell       # Open bash shell in web container

# Rails commands
./dev.sh rails generate model Post
./dev.sh rails db:migrate
./dev.sh console     # Rails console

# Database commands
./dev.sh db-setup    # Create, migrate, and seed database
./dev.sh db-reset    # Reset database completely

# Testing
./dev.sh test        # Run full test suite

# Cleanup
./dev.sh clean       # Remove containers and volumes
```

## Architecture

### Database Schema

```
┌─────────────┐    ┌──────────────┐    ┌─────────────┐
│   Tenants   │◄───┤    Users     │    │   Plans     │
│             │    │              │    │             │
│ • name      │    │ • email      │    │ • name      │
│ • slug      │    │ • role       │    │ • price     │
│ • status    │    │ • password   │    │ • interval  │
└─────────────┘    └──────────────┘    └─────────────┘
       │                   │                   │
       │                   │                   │
       └───────────────────┼───────────────────┘
                           │
                    ┌──────▼──────┐
                    │Subscriptions│
                    │             │
                    │ • status    │
                    │ • period_*  │
                    │ • trial_*   │
                    └─────────────┘
                           │
            ┌──────────────┼──────────────┐
            │              │              │
     ┌──────▼──────┐┌─────▼─────┐┌───────▼───────┐
     │  Invoices   ││Line Items ││   Payments    │
     │             ││           ││               │
     │ • amount    ││ • amount  ││ • amount      │
     │ • status    ││ • tax     ││ • status      │
     │ • due_date  ││           ││ • processed_* │
     └─────────────┘└───────────┘└───────────────┘
```

### Service Architecture

- **Controllers**: Handle HTTP requests with proper authentication and authorization
- **Services**: Business logic for subscriptions, billing, and payments
- **Workers**: Background job processing for async operations
- **Models**: ActiveRecord models with comprehensive validations and relationships

### Background Jobs

| Worker | Queue | Purpose | Schedule |
|--------|-------|---------|----------|
| `SubscriptionRenewalWorker` | critical | Process subscription renewals | Hourly |
| `InvoiceGenerationWorker` | default | Generate invoices for billing periods | Daily |
| `PaymentReminderWorker` | low | Send payment reminders | Daily |
| `ExpiredSubscriptionCleanupWorker` | low | Mark expired subscriptions | Daily |
| `ScheduledJobsWorker` | default | Orchestrate recurring jobs | As needed |

## API Documentation

### Interactive Documentation
- **Development**: http://localhost:3000/api-docs
- **Swagger UI**: Full interactive API explorer with authentication

### Core Endpoints

#### Authentication
```bash
POST /login           # Authenticate user
DELETE /logout        # Sign out
GET /me              # Get current user
POST /signup         # Register new user
```

#### Subscriptions
```bash
GET    /subscriptions              # List tenant subscriptions
POST   /subscriptions              # Create subscription
GET    /subscriptions/:id          # Get subscription details
PATCH  /subscriptions/:id          # Update subscription (upgrade/downgrade)
DELETE /subscriptions/:id          # Cancel subscription
POST   /subscriptions/:id/reactivate # Reactivate canceled subscription
```

#### Plans
```bash
GET    /plans         # List all plans
POST   /plans         # Create plan (admin only)
GET    /plans/:id     # Get plan details
PATCH  /plans/:id     # Update plan (admin only)
DELETE /plans/:id     # Delete plan (admin only)
```

### Example Usage

```bash
# Login
curl -X POST http://localhost:3000/login \
  -H "Content-Type: application/json" \
  -d '{"email":"user@example.com","password":"password"}' \
  -c cookies.txt

# Create subscription
curl -X POST http://localhost:3000/subscriptions \
  -H "Content-Type: application/json" \
  -b cookies.txt \
  -d '{"subscription":{"plan_id":1}}'
```

## Testing

### Running Tests

```bash
# With Docker
./dev.sh test

# Manual
bundle exec rspec
```

### Test Structure

- **Models**: `spec/models/` - Unit tests for ActiveRecord models
- **Controllers**: `spec/requests/` - Integration tests for API endpoints
- **Services**: `spec/services/` - Business logic testing
- **Workers**: `spec/workers/` - Background job testing
- **Factories**: `spec/factories/` - Test data generation with FactoryBot

### Test Database

Tests use a separate PostgreSQL database (`subscription_billing_test`) with automatic cleanup between tests.

## Configuration

### Environment Variables

Create `.env.development` and `.env.test` files:

```env
# Database
DATABASE_URL=postgresql://postgres:password@db:5432/subscription_billing_development

# Redis (for Sidekiq)
REDIS_URL=redis://redis:6379/0

# Rails
RAILS_ENV=development
SECRET_KEY_BASE=your-secret-key

# Optional
RAILS_MAX_THREADS=5
```

### Key Configuration Files

- `config/database.yml` - Database configuration
- `config/sidekiq.yml` - Background job configuration
- `config/routes.rb` - API routing
- `docker-compose.yml` - Development environment setup

## Monitoring

### Health Checks
- `GET /health` - Basic health check
- `GET /health/readiness` - Readiness probe
- `GET /health/liveness` - Liveness probe
- `GET /health/metrics` - Application metrics

### Sidekiq Monitoring
- **Web UI**: http://localhost:3000/sidekiq
- **Metrics**: Job queues, processing times, failures
- **Note**: Secure this endpoint in production

### Logging

Structured JSON logging with:
- Request/response logging
- Security event tracking
- Error monitoring with full context
- Background job execution logs

## Deployment

### Production Checklist

1. **Environment Variables**:
   Ask Ahmad

2. **Database Migration**:
   ```bash
   rails db:migrate RAILS_ENV=production
   ```

3. **Asset Compilation** (if needed):
   ```bash
   rails assets:precompile RAILS_ENV=production
   ```

4. **Background Jobs**:
   ```bash
   bundle exec sidekiq -C config/sidekiq.yml -e production -d
   ```

5. **Scheduled Jobs** (Cron):
   ```cron
   # Process renewals hourly
   0 * * * * cd /app && bundle exec rails jobs:process_renewals
   
   # Generate invoices daily at 2 AM
   0 2 * * * cd /app && bundle exec rails jobs:generate_invoices
   
   # Payment reminders daily at 9 AM
   0 9 * * * cd /app && bundle exec rails jobs:payment_reminders
   
   # Cleanup expired subscriptions daily at 1 AM
   0 1 * * * cd /app && bundle exec rails jobs:cleanup_expired
   ```

### Docker Production

```dockerfile
# Use production Dockerfile
docker build -f Dockerfile -t subscription-billing:production .

# Run with proper environment
docker run -p 3000:3000 \
  -e DATABASE_URL=... \
  -e REDIS_URL=... \
  -e SECRET_KEY_BASE=... \
  subscription-billing:production
```

## Security

### Authentication & Authorization
- Session-based authentication with HTTP-only cookies
- Role-based access control (owner, admin, member)
- Multi-tenant data isolation
- SQL injection protection

### Security Headers
- Configured in `config/initializers/security.rb`
- CORS policy in `config/initializers/cors.rb`
- Rate limiting middleware ready for production

### Security Monitoring
- Request validation and sanitization
- Comprehensive security event logging
- Failed authentication attempt tracking

## Performance

### Database Optimization
- Strategic indexes on foreign keys and query columns
- Connection pooling configured
- Query optimization with includes/joins

### Background Processing
- Queue prioritization (critical, default, low)
- Retry logic for failed jobs
- Efficient bulk operations

### Caching (Future)
- Redis caching infrastructure ready
- Fragment caching for API responses
- Database query caching

## Support

For support and questions:
- **Documentation**: See `/docs` directory
- **API Docs**: http://localhost:3000/api-docs
- **Issues**: Create GitHub issues for bugs and feature requests
- **Security**: Report security issues privately

## Quick Development Guide

### First Time Setup
```bash
git clone <repo>
cd subscription_billing
./dev.sh up
```

### Daily Development
```bash
./dev.sh up          # Start everything
./dev.sh logs        # Monitor logs
./dev.sh console     # Rails console for debugging
./dev.sh test        # Run tests before commits
```

### Common Tasks
```bash
# Generate new migration
./dev.sh rails generate migration AddFieldToModel field:type

# Create new model
./dev.sh rails generate model ModelName field:type

# Generate API documentation
RAILS_ENV=test bundle exec rake rswag:specs:swaggerize
```

The application will be available at:
- **API**: http://localhost:3000
- **API Docs**: http://localhost:3000/api-docs
- **Sidekiq UI**: http://localhost:3000/sidekiq
- **Database**: PostgreSQL on port 5433
- **Redis**: Redis on port 6380
