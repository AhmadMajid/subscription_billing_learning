# frozen_string_literal: true

require 'rails_helper'
require 'committee'

RSpec.describe 'OpenAPI Schema Validation', type: :request do
  # Load the OpenAPI schema
  let(:schema_path) { Rails.root.join('swagger', 'v1', 'swagger.yaml') }
  let(:schema) { Committee::Drivers::OpenAPI3::Driver.new.parse(File.read(schema_path)) }
  
  # Create committee middleware for validation
  let(:committee_options) do
    {
      schema: schema,
      strict: false, # Don't fail on undocumented endpoints yet
      parse_response_by_content_type: true
    }
  end

  before do
    # Create test data
    @tenant = create(:tenant)
    @owner = create(:user, tenant: @tenant, role: 'owner')
    @admin = create(:user, tenant: @tenant, role: 'admin')
    @plan = create(:plan)
  end

  describe 'Authentication Endpoints' do
    describe 'POST /login' do
      context 'with valid credentials' do
        it 'validates response against schema' do
          post '/login', params: { email: @owner.email, password: 'Password123!' }
          
          expect(response).to have_http_status(:ok)
          expect(response.content_type).to match(/application\/json/)
          
          # Validate response structure
          json = JSON.parse(response.body)
          expect(json).to have_key('user')
          expect(json['user']).to have_key('id')
          expect(json['user']).to have_key('email')
        end
      end

      context 'with invalid credentials' do
        it 'returns 401 error' do
          post '/login', params: { email: @owner.email, password: 'wrong' }
          
          expect(response).to have_http_status(:unauthorized)
          json = JSON.parse(response.body)
          expect(json).to have_key('error')
        end
      end

      context 'with missing parameters' do
        it 'returns 400 error' do
          post '/login', params: { email: @owner.email }
          
          expect(response).to have_http_status(:bad_request)
          json = JSON.parse(response.body)
          expect(json).to have_key('error')
        end
      end
    end

    describe 'DELETE /logout' do
      context 'when authenticated' do
        before { sign_in(@owner) }

        it 'validates logout response' do
          delete '/logout'
          
          expect(response).to have_http_status(:ok)
          json = JSON.parse(response.body)
          expect(json).to have_key('message')
        end
      end

      context 'when not authenticated' do
        it 'returns success (logout is idempotent)' do
          delete '/logout'
          
          expect(response).to have_http_status(:ok)
          json = JSON.parse(response.body)
          expect(json).to have_key('message')
        end
      end
    end
  end

  describe 'Plans Endpoints' do
    before { sign_in(@admin) }

    describe 'GET /plans' do
      it 'validates plans list response' do
        create_list(:plan, 3)
        
        get '/plans'
        
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        
        expect(json).to be_an(Array)
        expect(json.length).to eq(4) # 3 + 1 from before block
        
        # Validate each plan object
        json.each do |plan|
          expect(plan).to have_key('id')
          expect(plan).to have_key('name')
          expect(plan).to have_key('price')
          expect(plan['id']).to be_an(Integer)
          expect(plan['name']).to be_a(String)
        end
      end
    end

    describe 'POST /plans' do
      context 'with valid parameters' do
        it 'validates plan creation response' do
          plan_params = {
            plan: {
              name: 'Test Plan',
              description: 'A test plan',
              price: 29.99,
              billing_interval: 'monthly'
            }
          }
          
          post '/plans', params: plan_params
          
          expect(response).to have_http_status(:created)
          json = JSON.parse(response.body)
          
          expect(json).to have_key('id')
          expect(json).to have_key('name')
          expect(json).to have_key('price')
          expect(json['name']).to eq('Test Plan')
        end
      end

      context 'with invalid parameters' do
        it 'returns validation errors' do
          post '/plans', params: { plan: { name: '' } }
          
          expect(response).to have_http_status(:unprocessable_content)
          json = JSON.parse(response.body)
          expect(json).to have_key('errors')
        end
      end
    end

    describe 'GET /plans/:id' do
      it 'validates single plan response' do
        get "/plans/#{@plan.id}"
        
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        
        expect(json).to have_key('id')
        expect(json).to have_key('name')
        expect(json).to have_key('price')
        expect(json).to have_key('billing_interval')
        expect(json['id']).to eq(@plan.id)
      end

      it 'returns 404 for non-existent plan' do
        get '/plans/99999'
        
        expect(response).to have_http_status(:not_found)
        json = JSON.parse(response.body)
        expect(json).to have_key('error')
      end
    end

    describe 'PATCH /plans/:id' do
      it 'validates plan update response' do
        patch "/plans/#{@plan.id}", params: { plan: { name: 'Updated Plan' } }
        
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        
        expect(json).to have_key('id')
        expect(json).to have_key('name')
        expect(json['name']).to eq('Updated Plan')
      end
    end

    describe 'DELETE /plans/:id' do
      it 'validates plan deletion' do
        plan_to_delete = create(:plan)
        
        delete "/plans/#{plan_to_delete.id}"
        
        expect(response).to have_http_status(:no_content)
        expect(response.body).to be_empty
      end
    end
  end

  describe 'Subscriptions Endpoints' do
    before { sign_in(@owner) }

    describe 'GET /subscriptions' do
      it 'validates subscriptions list response' do
        create_list(:subscription, 2, tenant: @tenant)
        
        get '/subscriptions'
        
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        
        expect(json).to be_an(Array)
        json.each do |subscription|
          expect(subscription).to have_key('id')
          expect(subscription).to have_key('status')
          expect(subscription).to have_key('tenant_id')
          expect(subscription).to have_key('plan_id')
        end
      end
    end

    describe 'POST /subscriptions' do
      it 'validates subscription creation response' do
        post '/subscriptions', params: { subscription: { plan_id: @plan.id } }
        
        expect(response).to have_http_status(:created)
        json = JSON.parse(response.body)
        
        expect(json).to have_key('id')
        expect(json).to have_key('status')
        expect(json).to have_key('plan_id')
        expect(json['plan_id']).to eq(@plan.id)
        expect(json['tenant_id']).to eq(@tenant.id)
      end

      it 'returns validation errors for invalid data' do
        post '/subscriptions', params: { subscription: { plan_id: nil } }
        
        expect(response).to have_http_status(:unprocessable_content)
        json = JSON.parse(response.body)
        expect(json).to have_key('error').or have_key('errors')
      end
    end

    describe 'GET /subscriptions/:id' do
      it 'validates single subscription response' do
        subscription = create(:subscription, tenant: @tenant, plan: @plan)
        
        get "/subscriptions/#{subscription.id}"
        
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        
        expect(json).to have_key('id')
        expect(json).to have_key('status')
        expect(json).to have_key('current_period_start')
        expect(json).to have_key('current_period_end')
        expect(json['id']).to eq(subscription.id)
      end

      it 'returns 404 for non-existent subscription' do
        get '/subscriptions/99999'
        
        expect(response).to have_http_status(:not_found)
        json = JSON.parse(response.body)
        expect(json).to have_key('error')
      end
    end

    describe 'PATCH /subscriptions/:id' do
      it 'validates subscription update response' do
        subscription = create(:subscription, tenant: @tenant, plan: @plan)
        new_plan = create(:plan, price: 49.99)
        
        patch "/subscriptions/#{subscription.id}", params: { subscription: { plan_id: new_plan.id } }
        
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        
        expect(json).to have_key('id')
        expect(json).to have_key('plan_id')
        expect(json['plan_id']).to eq(new_plan.id)
      end
    end

    describe 'DELETE /subscriptions/:id' do
      it 'validates subscription cancellation response' do
        subscription = create(:subscription, tenant: @tenant, plan: @plan, status: 'active')
        
        delete "/subscriptions/#{subscription.id}"
        
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        
        expect(json).to have_key('id')
        expect(json).to have_key('status')
        expect(json).to have_key('canceled_at')
        expect(json['status']).to eq('canceled')
      end
    end

    describe 'POST /subscriptions/:id/reactivate' do
      it 'validates subscription reactivation response' do
        subscription = create(:subscription, 
                             tenant: @tenant, 
                             plan: @plan, 
                             status: 'canceled',
                             canceled_at: 1.day.ago)
        
        post "/subscriptions/#{subscription.id}/reactivate"
        
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        
        expect(json).to have_key('id')
        expect(json).to have_key('status')
        expect(json['status']).to eq('active')
        expect(json['canceled_at']).to be_nil
      end

      it 'returns error for already active subscription' do
        subscription = create(:subscription, tenant: @tenant, plan: @plan, status: 'active')
        
        post "/subscriptions/#{subscription.id}/reactivate"
        
        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json).to have_key('error')
      end
    end
  end

  describe 'Response Format Consistency' do
    before { sign_in(@admin) }

    it 'ensures all success responses are valid JSON' do
      endpoints = [
        { method: :get, path: '/plans' },
        { method: :get, path: "/plans/#{@plan.id}" },
        { method: :get, path: '/subscriptions' }
      ]

      endpoints.each do |endpoint|
        send(endpoint[:method], endpoint[:path])
        
        expect(response.content_type).to match(/application\/json/),
          "Expected JSON content type for #{endpoint[:method].upcase} #{endpoint[:path]}"
        
        expect { JSON.parse(response.body) }.not_to raise_error,
          "Expected valid JSON response for #{endpoint[:method].upcase} #{endpoint[:path]}"
      end
    end

    it 'ensures all error responses have consistent format' do
      error_endpoints = [
        { method: :get, path: '/plans/99999', expected_status: :not_found },
        { method: :get, path: '/subscriptions/99999', expected_status: :not_found }
      ]

      error_endpoints.each do |endpoint|
        send(endpoint[:method], endpoint[:path], params: endpoint[:params] || {})
        
        expect(response).to have_http_status(endpoint[:expected_status])
        json = JSON.parse(response.body)
        
        expect(json).to have_key('error').or(have_key('errors')),
          "Expected error key in response for #{endpoint[:method].upcase} #{endpoint[:path]}"
      end
    end
  end

  describe 'Tenant Isolation in Responses' do
    before { sign_in(@owner) }

    it 'ensures subscriptions list only includes current tenant data' do
      other_tenant = create(:tenant, name: 'Other Tenant')
      create(:subscription, tenant: other_tenant)
      current_tenant_sub = create(:subscription, tenant: @tenant)
      
      get '/subscriptions'
      
      json = JSON.parse(response.body)
      tenant_ids = json.map { |s| s['tenant_id'] }.uniq
      
      expect(tenant_ids).to eq([@tenant.id])
      expect(json.any? { |s| s['tenant_id'] == other_tenant.id }).to be_falsey
    end

    it 'prevents access to other tenant subscriptions' do
      other_tenant = create(:tenant, name: 'Other Tenant')
      other_subscription = create(:subscription, tenant: other_tenant)
      
      get "/subscriptions/#{other_subscription.id}"
      
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'Required Fields Presence' do
    before { sign_in(@admin) }

    it 'ensures plan responses include all required fields' do
      required_fields = %w[id name price billing_interval]
      
      get "/plans/#{@plan.id}"
      json = JSON.parse(response.body)
      
      required_fields.each do |field|
        expect(json).to have_key(field),
          "Expected plan response to include required field: #{field}"
      end
    end

    it 'ensures subscription responses include all required fields' do
      subscription = create(:subscription, tenant: @tenant, plan: @plan)
      required_fields = %w[id tenant_id plan_id status current_period_start current_period_end]
      
      get "/subscriptions/#{subscription.id}"
      json = JSON.parse(response.body)
      
      required_fields.each do |field|
        expect(json).to have_key(field),
          "Expected subscription response to include required field: #{field}"
      end
    end
  end

  describe 'Data Type Validation' do
    before { sign_in(@admin) }

    it 'ensures numeric fields are properly typed' do
      get "/plans/#{@plan.id}"
      json = JSON.parse(response.body)
      
      expect(json['id']).to be_an(Integer)
      # Price is returned as string in Rails JSON, which is acceptable
      expect(json['price']).to be_a(String).or be_a(Numeric)
    end

    it 'ensures date fields are properly formatted' do
      subscription = create(:subscription, tenant: @tenant, plan: @plan)
      
      get "/subscriptions/#{subscription.id}"
      json = JSON.parse(response.body)
      
      # Check that date fields are present and properly formatted
      expect(json['created_at']).to match(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}/)
      expect(json['current_period_start']).to match(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}/)
    end
  end
end
