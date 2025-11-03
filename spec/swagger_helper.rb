# frozen_string_literal: true

require 'rails_helper'

RSpec.configure do |config|
  # Specify a root folder where Swagger JSON files are generated
  # NOTE: If you're using the rswag-api to serve API descriptions, you'll need
  # to ensure that it's configured to serve Swagger from the same folder
  config.openapi_root = Rails.root.join('swagger').to_s

  # Define one or more Swagger documents and provide global metadata for each one
  # When you run the 'rswag:specs:swaggerize' rake task, the complete Swagger will
  # be generated at the provided relative path under openapi_root
  # By default, the operations defined in spec files are added to the first
  # document below. You can override this behavior by adding a openapi_spec tag to the
  # the root example_group in your specs, e.g. describe '...', openapi_spec: 'v2/swagger.json'
  config.openapi_specs = {
    'v1/swagger.yaml' => {
      openapi: '3.0.1',
      info: {
        title: 'Subscription Billing API',
        version: 'v1',
        description: 'Multi-tenant subscription billing system with comprehensive tenant isolation, flexible billing plans, and automated payment processing.',
        contact: {
          name: 'API Support',
          email: 'support@example.com'
        }
      },
      paths: {},
      servers: [
        {
          url: 'http://localhost:3000',
          description: 'Development server'
        },
        {
          url: 'https://api.example.com',
          description: 'Production server'
        }
      ],
      components: {
        schemas: {
          Tenant: {
            type: :object,
            properties: {
              id: { type: :integer },
              name: { type: :string },
              slug: { type: :string },
              status: { type: :string, enum: ['active', 'inactive', 'suspended'] },
              metadata: { type: :object },
              created_at: { type: :string, format: :datetime },
              updated_at: { type: :string, format: :datetime }
            },
            required: ['id', 'name', 'slug', 'status']
          },
          User: {
            type: :object,
            properties: {
              id: { type: :integer },
              tenant_id: { type: :integer },
              email: { type: :string, format: :email },
              role: { type: :string, enum: ['user', 'admin', 'owner'] },
              created_at: { type: :string, format: :datetime },
              updated_at: { type: :string, format: :datetime }
            },
            required: ['id', 'tenant_id', 'email', 'role']
          },
          Plan: {
            type: :object,
            properties: {
              id: { type: :integer },
              name: { type: :string },
              description: { type: :string },
              price: { type: :number, format: :decimal },
              billing_interval: { type: :string, enum: ['monthly', 'yearly'] },
              trial_period_days: { type: :integer, nullable: true },
              features: { type: :object },
              user_limit: { type: :integer, nullable: true },
              storage_limit_gb: { type: :integer, nullable: true },
              is_active: { type: :boolean },
              created_at: { type: :string, format: :datetime },
              updated_at: { type: :string, format: :datetime }
            },
            required: ['id', 'name', 'price', 'billing_interval']
          },
          Subscription: {
            type: :object,
            properties: {
              id: { type: :integer },
              tenant_id: { type: :integer },
              plan_id: { type: :integer },
              status: { type: :string, enum: ['trial', 'active', 'canceled', 'suspended', 'expired'] },
              current_period_start: { type: :string, format: :datetime },
              current_period_end: { type: :string, format: :datetime },
              trial_ends_at: { type: :string, format: :datetime, nullable: true },
              canceled_at: { type: :string, format: :datetime, nullable: true },
              metadata: { type: :object },
              created_at: { type: :string, format: :datetime },
              updated_at: { type: :string, format: :datetime }
            },
            required: ['id', 'tenant_id', 'plan_id', 'status']
          },
          Invoice: {
            type: :object,
            properties: {
              id: { type: :integer },
              tenant_id: { type: :integer },
              subscription_id: { type: :integer },
              invoice_number: { type: :string },
              status: { type: :string, enum: ['draft', 'open', 'paid', 'void'] },
              subtotal: { type: :number, format: :decimal },
              tax_rate: { type: :number, format: :decimal },
              tax_amount: { type: :number, format: :decimal },
              total: { type: :number, format: :decimal },
              due_date: { type: :string, format: :date, nullable: true },
              paid_at: { type: :string, format: :datetime, nullable: true },
              voided_at: { type: :string, format: :datetime, nullable: true },
              metadata: { type: :object },
              created_at: { type: :string, format: :datetime },
              updated_at: { type: :string, format: :datetime }
            },
            required: ['id', 'tenant_id', 'invoice_number', 'status', 'total']
          },
          Payment: {
            type: :object,
            properties: {
              id: { type: :integer },
              tenant_id: { type: :integer },
              invoice_id: { type: :integer },
              amount: { type: :number, format: :decimal },
              payment_method: { type: :string, enum: ['credit_card', 'debit_card', 'bank_transfer', 'paypal', 'stripe', 'cash'] },
              status: { type: :string, enum: ['pending', 'completed', 'failed', 'refunded'] },
              transaction_id: { type: :string, nullable: true },
              failure_reason: { type: :string, nullable: true },
              metadata: { type: :object },
              processed_at: { type: :string, format: :datetime, nullable: true },
              created_at: { type: :string, format: :datetime },
              updated_at: { type: :string, format: :datetime }
            },
            required: ['id', 'tenant_id', 'invoice_id', 'amount', 'payment_method', 'status']
          },
          Error: {
            type: :object,
            properties: {
              error: { type: :string },
              errors: { 
                type: :object,
                additionalProperties: {
                  type: :array,
                  items: { type: :string }
                }
              }
            }
          }
        }
      }
    }
  }

  # Specify the format of the output Swagger file when running 'rswag:specs:swaggerize'.
  # The openapi_specs configuration option has the filename including format in
  # the key, this may want to be changed to avoid putting yaml in json files.
  # Defaults to json. Accepts ':json' and ':yaml'.
  config.openapi_format = :yaml
end
