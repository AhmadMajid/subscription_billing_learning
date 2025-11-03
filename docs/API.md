# API Documentation

This API uses OpenAPI 3.0 specification for documentation.

## Viewing the Documentation

### Swagger UI (Interactive)

Access the interactive API documentation at:
- **Development**: http://localhost:3000/api-docs
- **Production**: https://api.example.com/api-docs

The Swagger UI provides:
- Interactive API explorer
- "Try it out" functionality for testing endpoints
- Request/response examples
- Schema definitions
- Authentication testing

### OpenAPI Specification File

The raw OpenAPI specification is available at:
- **File**: `swagger/v1/swagger.yaml`
- **Endpoint**: http://localhost:3000/api-docs/v1/swagger.yaml

## Generating Documentation

Documentation is automatically generated from integration tests using [rswag](https://github.com/rswag/rswag).

### Update Documentation

After adding or modifying integration specs:

```bash
# Generate/update OpenAPI spec
RAILS_ENV=test bundle exec rake rswag:specs:swaggerize
```

### Writing Documented Tests

Integration specs in `spec/integration/` are used to generate documentation. Example:

```ruby
require 'swagger_helper'

RSpec.describe 'Plans API', type: :request do
  path '/plans' do
    get 'List all plans' do
      tags 'Plans'
      description 'Retrieve a list of all available billing plans'
      produces 'application/json'
      security [{ session_auth: [] }]

      response '200', 'plans retrieved' do
        schema type: :array,
          items: { '$ref' => '#/components/schemas/Plan' }

        # Test implementation
        run_test!
      end
    end
  end
end
```

## API Overview

### Authentication

The API uses **session-based authentication** with HTTP-only cookies:

1. **Login**: `POST /login` - Returns session cookie
2. **Logout**: `DELETE /logout` - Destroys session
3. **Current User**: `GET /me` - Returns authenticated user

All authenticated endpoints require a valid session cookie.

### Core Resources

#### Plans
- `GET /plans` - List all plans
- `POST /plans` - Create plan (admin only)
- `GET /plans/:id` - Get plan details
- `PATCH /plans/:id` - Update plan (admin only)
- `DELETE /plans/:id` - Delete plan (admin only)

#### Subscriptions
- `GET /subscriptions` - List tenant subscriptions
- `POST /subscriptions` - Create subscription
- `GET /subscriptions/:id` - Get subscription details
- `PATCH /subscriptions/:id` - Update subscription (upgrade/downgrade)
- `DELETE /subscriptions/:id` - Cancel subscription
- `POST /subscriptions/:id/reactivate` - Reactivate canceled subscription

#### Tenants
- `GET /tenants/:id` - Get tenant details
- `PATCH /tenants/:id` - Update tenant
- `DELETE /tenants/:id` - Delete tenant

#### Users
- `GET /users` - List tenant users
- `POST /users` - Create user
- `GET /users/:id` - Get user details
- `PATCH /users/:id` - Update user
- `DELETE /users/:id` - Delete user

### Response Formats

#### Success Response
```json
{
  "id": 1,
  "name": "Pro Plan",
  "price": "29.99",
  ...
}
```

#### Error Response
```json
{
  "error": "Resource not found"
}
```

#### Validation Error Response
```json
{
  "error": "Validation failed",
  "errors": {
    "name": ["can't be blank"],
    "price": ["must be greater than 0"]
  }
}
```

### Status Codes

- `200 OK` - Successful request
- `201 Created` - Resource created successfully
- `204 No Content` - Successful deletion
- `400 Bad Request` - Invalid request parameters
- `401 Unauthorized` - Authentication required
- `403 Forbidden` - Insufficient permissions
- `404 Not Found` - Resource not found
- `422 Unprocessable Entity` - Validation failed
- `500 Internal Server Error` - Server error

### Multi-Tenancy

All authenticated requests are automatically scoped to the current user's tenant:
- Users can only access resources within their tenant
- Tenant isolation is enforced at the controller level
- Cross-tenant access attempts return 403 Forbidden

### Pagination

List endpoints support pagination (future implementation):
```
GET /subscriptions?page=2&per_page=25
```

Response includes pagination metadata:
```json
{
  "data": [...],
  "meta": {
    "current_page": 2,
    "per_page": 25,
    "total_pages": 10,
    "total_count": 250
  }
}
```

## Testing the API

### Using Swagger UI

1. Start the Rails server: `rails s`
2. Navigate to http://localhost:3000/api-docs
3. Click "Authorize" and enter session credentials
4. Use "Try it out" on any endpoint

### Using cURL

```bash
# Login
curl -X POST http://localhost:3000/login \
  -H "Content-Type: application/json" \
  -d '{"email":"user@example.com","password":"password123"}' \
  -c cookies.txt

# List plans (with session)
curl http://localhost:3000/plans \
  -b cookies.txt

# Create subscription
curl -X POST http://localhost:3000/subscriptions \
  -H "Content-Type: application/json" \
  -b cookies.txt \
  -d '{"plan_id":1}'
```

### Using Postman

1. Import the OpenAPI spec: `swagger/v1/swagger.yaml`
2. Configure authentication cookies
3. Test endpoints interactively

## Schema Definitions

All schema definitions are in `spec/swagger_helper.rb`. Key schemas:

- **Tenant** - Multi-tenant organization
- **User** - Tenant member with role-based access
- **Plan** - Billing plan with pricing and features
- **Subscription** - Active subscription to a plan
- **Invoice** - Generated invoice for subscription
- **Payment** - Payment record for invoice

## Validation Rules

### Plans
- `name`: required, 2-100 characters
- `price`: required, >= 0
- `billing_interval`: required, one of: monthly, yearly

### Subscriptions
- `plan_id`: required, must exist
- `tenant_id`: auto-set from current user
- Status transitions: trial → active → canceled/expired

### Users
- `email`: required, unique per tenant, valid format
- `password`: required on create, 8+ characters
- `role`: one of: owner, admin, member

## Rate Limiting

(Future implementation)
- 1000 requests per hour per tenant
- 100 requests per minute per IP
- Headers: `X-RateLimit-Limit`, `X-RateLimit-Remaining`, `X-RateLimit-Reset`

## Versioning

Current version: **v1**

API versioning via URL path:
- `http://localhost:3000/api/v1/...` (future)
- Current routes are unversioned for simplicity

## Support

For API support:
- Email: support@example.com
- Documentation: https://docs.example.com
- Status: https://status.example.com
