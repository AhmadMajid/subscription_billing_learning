require 'rails_helper'

RSpec.describe 'Plans', type: :request do
  let(:tenant) { create(:tenant) }
  let(:admin_user) { create(:user, :admin, tenant: tenant) }
  let(:owner_user) { create(:user, :owner, tenant: tenant) }
  let(:regular_user) { create(:user, tenant: tenant) }
  let(:other_tenant) { create(:tenant) }
  let(:other_tenant_admin) { create(:user, :admin, tenant: other_tenant) }

  describe 'GET /plans' do
    context 'when authenticated' do
      before { sign_in(regular_user) }

      it 'returns all active plans' do
        active_plans = create_list(:plan, 3, active: true)
        inactive_plan = create(:plan, active: false)
        
        get '/plans'

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.length).to eq(3)
        expect(json.map { |p| p['id'] }).not_to include(inactive_plan.id)
      end

      it 'returns plans with pricing information' do
        create(:plan, name: 'Basic', price: 9.99)
        get '/plans'

        json = JSON.parse(response.body)
        plan = json.first
        expect(plan).to have_key('name')
        expect(plan).to have_key('price')
        expect(plan).to have_key('billing_interval')
      end

      it 'returns plans with feature limits' do
        create(:plan, features: { storage_gb: 10, api_calls: 1000 })
        get '/plans'

        json = JSON.parse(response.body)
        expect(json.first['features']).to be_present
      end

      it 'orders plans by price ascending' do
        create(:plan, name: 'Enterprise', price: 99.99)
        create(:plan, name: 'Basic', price: 9.99)
        create(:plan, name: 'Pro', price: 49.99)
        
        get '/plans'

        json = JSON.parse(response.body)
        expect(json[0]['name']).to eq('Basic')
        expect(json[1]['name']).to eq('Pro')
        expect(json[2]['name']).to eq('Enterprise')
      end
    end

    context 'when not authenticated' do
      it 'still returns plans (public endpoint)' do
        create_list(:plan, 2, active: true)
        get '/plans'

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.length).to eq(2)
      end
    end
  end

  describe 'GET /plans/:id' do
    let(:plan) { create(:plan, active: true) }

    context 'when authenticated' do
      before { sign_in(regular_user) }

      it 'returns the plan' do
        get "/plans/#{plan.id}"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['id']).to eq(plan.id)
        expect(json['name']).to eq(plan.name)
      end

      it 'returns plan with full details' do
        get "/plans/#{plan.id}"

        json = JSON.parse(response.body)
        expect(json).to have_key('description')
        expect(json).to have_key('features')
      end
    end

    context 'when plan is inactive' do
      before { sign_in(regular_user) }

      it 'returns not found for inactive plans' do
        inactive_plan = create(:plan, active: false)
        get "/plans/#{inactive_plan.id}"

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when not authenticated' do
      it 'still returns plan (public endpoint)' do
        get "/plans/#{plan.id}"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['id']).to eq(plan.id)
      end
    end
  end

  describe 'POST /plans' do
    let(:valid_params) do
      {
        plan: {
          name: 'New Plan',
          description: 'A new plan',
          price: 29.99,
          billing_interval: 'monthly',
          features: { storage_gb: 20, users: 5 }
        }
      }
    end

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'creates a new plan' do
        expect {
          post '/plans', params: valid_params
        }.to change(Plan, :count).by(1)

        expect(response).to have_http_status(:created)
      end

      it 'returns the created plan' do
        post '/plans', params: valid_params

        json = JSON.parse(response.body)
        expect(json['name']).to eq('New Plan')
        expect(json['price']).to eq('29.99')
        expect(json['features']['storage_gb']).to eq('20') # JSON returns strings
      end

      it 'sets default status to active' do
        post '/plans', params: valid_params

        plan = Plan.last
        expect(plan.active).to eq(true)
      end

      it 'returns error for missing required fields' do
        post '/plans', params: {
          plan: { name: 'Incomplete' }
        }

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
      end

      it 'returns error for invalid price' do
        post '/plans', params: {
          plan: valid_params[:plan].merge(price: -100)
        }

        expect(response).to have_http_status(:unprocessable_entity)
      end

      it 'returns error for invalid billing period' do
        post '/plans', params: {
          plan: valid_params[:plan].merge(billing_interval: 'invalid')
        }

        expect(response).to have_http_status(:unprocessable_entity)
      end

      it 'allows creating yearly plans' do
        post '/plans', params: {
          plan: valid_params[:plan].merge(billing_interval: 'yearly')
        }

        expect(response).to have_http_status(:created)
        expect(Plan.last.billing_interval).to eq('yearly')
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'returns forbidden' do
        post '/plans', params: valid_params

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        post '/plans', params: valid_params

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        post '/plans', params: valid_params

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'PATCH /plans/:id' do
    let(:plan) { create(:plan) }

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'updates the plan' do
        patch "/plans/#{plan.id}", params: {
          plan: { name: 'Updated Plan' }
        }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['name']).to eq('Updated Plan')
        expect(plan.reload.name).to eq('Updated Plan')
      end

      it 'updates price' do
        patch "/plans/#{plan.id}", params: {
          plan: { price: 39.99 }
        }

        expect(response).to have_http_status(:ok)
        expect(plan.reload.price).to eq(39.99)
      end

      it 'updates features' do
        patch "/plans/#{plan.id}", params: {
          plan: { features: { storage_gb: 100, users: 50 } }
        }

        expect(response).to have_http_status(:ok)
        expect(plan.reload.features['storage_gb']).to eq('100') # JSON returns strings
      end

      it 'can change status' do
        patch "/plans/#{plan.id}", params: {
          plan: { active: false }
        }

        expect(response).to have_http_status(:ok)
        expect(plan.reload.active).to eq(false)
      end

      it 'returns error for invalid data' do
        patch "/plans/#{plan.id}", params: {
          plan: { price: -1000 }
        }

        expect(response).to have_http_status(:unprocessable_entity)
      end

      it 'prevents changing billing period of existing plan' do
        original_period = plan.billing_interval
        
        patch "/plans/#{plan.id}", params: {
          plan: { billing_interval: 'yearly' }
        }

        expect(plan.reload.billing_interval).to eq(original_period)
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'returns forbidden' do
        patch "/plans/#{plan.id}", params: {
          plan: { name: 'Unauthorized' }
        }

        expect(response).to have_http_status(:forbidden)
        expect(plan.reload.name).not_to eq('Unauthorized')
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        patch "/plans/#{plan.id}", params: {
          plan: { name: 'Unauthorized' }
        }

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        patch "/plans/#{plan.id}", params: {
          plan: { name: 'Unauthorized' }
        }

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'DELETE /plans/:id' do
    let(:plan) { create(:plan) }

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'marks plan as inactive instead of deleting' do
        delete "/plans/#{plan.id}"

        expect(response).to have_http_status(:no_content)
        expect(plan.reload.active).to eq(false)
      end

      it 'does not actually delete the plan' do
        plan # create the plan
        expect {
          delete "/plans/#{plan.id}"
        }.not_to change(Plan, :count)
      end

      it 'cannot delete plan with active subscriptions' do
        create(:subscription, plan: plan, status: 'active')
        
        delete "/plans/#{plan.id}"

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['error']).to include('active subscriptions')
        expect(plan.reload.active).to eq(true)
      end

      it 'can delete plan with only canceled subscriptions' do
        create(:subscription, plan: plan, status: 'canceled')
        
        delete "/plans/#{plan.id}"

        expect(response).to have_http_status(:no_content)
        expect(plan.reload.active).to eq(false)
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'returns forbidden' do
        delete "/plans/#{plan.id}"

        expect(response).to have_http_status(:forbidden)
        expect(plan.reload.active).to eq(true)
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        delete "/plans/#{plan.id}"

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        delete "/plans/#{plan.id}"

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'authorization' do
    let(:plan) { create(:plan) }

    it 'only admins can create plans' do
      sign_in(owner_user)
      post '/plans', params: {
        plan: { name: 'Test', price: 10, billing_interval: 'monthly' }
      }

      expect(response).to have_http_status(:forbidden)
    end

    it 'only admins can update plans' do
      sign_in(regular_user)
      patch "/plans/#{plan.id}", params: {
        plan: { name: 'Updated' }
      }

      expect(response).to have_http_status(:forbidden)
    end

    it 'only admins can delete plans' do
      sign_in(regular_user)
      delete "/plans/#{plan.id}"

      expect(response).to have_http_status(:forbidden)
    end

    it 'anyone can view plans' do
      get '/plans'

      expect(response).to have_http_status(:ok)
    end
  end
end
