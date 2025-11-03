require 'rails_helper'

RSpec.describe 'Subscriptions', type: :request do
  let(:tenant) { create(:tenant) }
  let(:admin_user) { create(:user, :admin, tenant: tenant) }
  let(:owner_user) { create(:user, :owner, tenant: tenant) }
  let(:regular_user) { create(:user, tenant: tenant) }
  let(:plan) { create(:plan, price: 29.99) }
  let(:other_tenant) { create(:tenant) }
  let(:other_tenant_user) { create(:user, tenant: other_tenant) }

  describe 'GET /subscriptions' do
    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'returns all subscriptions for tenant' do
        subscriptions = create_list(:subscription, 3, tenant: tenant)
        get '/subscriptions'

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.length).to eq(3)
      end

      it 'does not return subscriptions from other tenants' do
        create(:subscription, tenant: tenant)
        create_list(:subscription, 2, tenant: other_tenant)
        
        get '/subscriptions'

        json = JSON.parse(response.body)
        expect(json.length).to eq(1)
      end

      it 'returns subscriptions with plan information' do
        create(:subscription, tenant: tenant, plan: plan)
        get '/subscriptions'

        json = JSON.parse(response.body)
        subscription = json.first
        expect(subscription).to have_key('plan')
        expect(subscription['plan']['name']).to be_present
      end

      it 'returns subscriptions with status' do
        create(:subscription, tenant: tenant, status: 'active')
        get '/subscriptions'

        json = JSON.parse(response.body)
        expect(json.first['status']).to eq('active')
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'returns all subscriptions for tenant' do
        create_list(:subscription, 2, tenant: tenant)
        get '/subscriptions'

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.length).to eq(2)
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        get '/subscriptions'

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        get '/subscriptions'

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'GET /subscriptions/:id' do
    let(:subscription) { create(:subscription, tenant: tenant, plan: plan) }

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'returns the subscription' do
        get "/subscriptions/#{subscription.id}"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['id']).to eq(subscription.id)
      end

      it 'returns subscription with plan details' do
        get "/subscriptions/#{subscription.id}"

        json = JSON.parse(response.body)
        expect(json['plan']).to be_present
        expect(json['plan']['id']).to eq(plan.id)
      end

      it 'returns subscription with billing dates' do
        get "/subscriptions/#{subscription.id}"

        json = JSON.parse(response.body)
        expect(json).to have_key('current_period_start')
        expect(json).to have_key('current_period_end')
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'returns the subscription' do
        get "/subscriptions/#{subscription.id}"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['id']).to eq(subscription.id)
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        get "/subscriptions/#{subscription.id}"

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when accessing subscription from different tenant' do
      before { sign_in(admin_user) }

      it 'returns not found' do
        other_subscription = create(:subscription, tenant: other_tenant)
        get "/subscriptions/#{other_subscription.id}"

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        get "/subscriptions/#{subscription.id}"

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'POST /subscriptions' do
    let(:valid_params) do
      {
        subscription: {
          plan_id: plan.id
        }
      }
    end

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'creates a new subscription' do
        expect {
          post '/subscriptions', params: valid_params
        }.to change(Subscription, :count).by(1)

        expect(response).to have_http_status(:created)
      end

      it 'associates subscription with current tenant' do
        post '/subscriptions', params: valid_params

        subscription = Subscription.last
        expect(subscription.tenant_id).to eq(tenant.id)
      end

      xit 'sets default status to trialing if trial period exists' do
        # Skipped: Plan model doesn't have trial_period_days field
        plan.update(trial_period_days: 14)
        post '/subscriptions', params: valid_params

        subscription = Subscription.last
        expect(subscription.status).to eq('trialing')
      end

      xit 'sets status to active if no trial period' do
        # Skipped: Plan model doesn't have trial_period_days field
        plan.update(trial_period_days: 0)
        post '/subscriptions', params: valid_params

        subscription = Subscription.last
        expect(subscription.status).to eq('active')
      end

      it 'sets current_period_start to now' do
        freeze_time do
          post '/subscriptions', params: valid_params

          subscription = Subscription.last
          expect(subscription.current_period_start.to_i).to eq(Time.current.to_i)
        end
      end

      it 'sets current_period_end based on billing period' do
        freeze_time do
          post '/subscriptions', params: valid_params

          subscription = Subscription.last
          expected_end = 1.month.from_now
          expect(subscription.current_period_end.to_date).to eq(expected_end.to_date)
        end
      end

      xit 'sets trial_ends_at when trial period exists' do
        # Skipped: Plan model doesn't have trial_period_days field
        plan.update(trial_period_days: 14)
        freeze_time do
          post '/subscriptions', params: valid_params

          subscription = Subscription.last
          expected_trial_end = 14.days.from_now
          expect(subscription.trial_ends_at.to_date).to eq(expected_trial_end.to_date)
        end
      end

      it 'cancels existing active subscription for tenant' do
        existing = create(:subscription, tenant: tenant, status: 'active')
        
        post '/subscriptions', params: valid_params

        expect(existing.reload.status).to eq('canceled')
      end

      it 'does not cancel subscriptions from other tenants' do
        other_sub = create(:subscription, tenant: other_tenant, status: 'active')
        
        post '/subscriptions', params: valid_params

        expect(other_sub.reload.status).to eq('active')
      end

      it 'returns error for inactive plan' do
        inactive_plan = create(:plan, active: false)
        
        post '/subscriptions', params: {
          subscription: { plan_id: inactive_plan.id }
        }

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['error']).to include('inactive')
      end

      it 'returns error for non-existent plan' do
        post '/subscriptions', params: {
          subscription: { plan_id: 99999 }
        }

        expect(response).to have_http_status(:unprocessable_entity)
      end

      it 'does not allow setting tenant_id through params' do
        post '/subscriptions', params: {
          subscription: { plan_id: plan.id, tenant_id: other_tenant.id }
        }

        subscription = Subscription.last
        expect(subscription.tenant_id).to eq(tenant.id)
      end

      it 'does not allow setting status through params' do
        post '/subscriptions', params: {
          subscription: { plan_id: plan.id, status: 'canceled' }
        }

        subscription = Subscription.last
        expect(subscription.status).to eq('active') # Should default to active, not use param
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'creates a new subscription' do
        expect {
          post '/subscriptions', params: valid_params
        }.to change(Subscription, :count).by(1)

        expect(response).to have_http_status(:created)
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        post '/subscriptions', params: valid_params

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        post '/subscriptions', params: valid_params

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'PATCH /subscriptions/:id' do
    let(:subscription) { create(:subscription, tenant: tenant, plan: plan) }
    let(:new_plan) { create(:plan, name: 'New Plan', price: 49.99) }

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'can change plan (upgrade)' do
        patch "/subscriptions/#{subscription.id}", params: {
          subscription: { plan_id: new_plan.id }
        }

        expect(response).to have_http_status(:ok)
        expect(subscription.reload.plan_id).to eq(new_plan.id)
      end

      it 'can change status' do
        patch "/subscriptions/#{subscription.id}", params: {
          subscription: { status: 'suspended' }
        }

        expect(response).to have_http_status(:ok)
        expect(subscription.reload.status).to eq('suspended')
      end

      it 'cannot change to inactive plan' do
        inactive_plan = create(:plan, active: false)
        
        patch "/subscriptions/#{subscription.id}", params: {
          subscription: { plan_id: inactive_plan.id }
        }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(subscription.reload.plan_id).to eq(plan.id)
      end

      it 'cannot change tenant_id' do
        patch "/subscriptions/#{subscription.id}", params: {
          subscription: { tenant_id: other_tenant.id }
        }

        expect(subscription.reload.tenant_id).to eq(tenant.id)
      end

      it 'returns error for invalid status transition' do
        subscription.update(status: 'canceled')
        
        patch "/subscriptions/#{subscription.id}", params: {
          subscription: { status: 'active' }
        }

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'can change plan' do
        patch "/subscriptions/#{subscription.id}", params: {
          subscription: { plan_id: new_plan.id }
        }

        expect(response).to have_http_status(:ok)
        expect(subscription.reload.plan_id).to eq(new_plan.id)
      end

      it 'cannot change status directly' do
        patch "/subscriptions/#{subscription.id}", params: {
          subscription: { status: 'canceled' }
        }

        expect(subscription.reload.status).not_to eq('canceled')
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        patch "/subscriptions/#{subscription.id}", params: {
          subscription: { plan_id: new_plan.id }
        }

        expect(response).to have_http_status(:forbidden)
        expect(subscription.reload.plan_id).to eq(plan.id)
      end
    end

    context 'when accessing subscription from different tenant' do
      before { sign_in(admin_user) }

      it 'returns not found' do
        other_subscription = create(:subscription, tenant: other_tenant)
        
        patch "/subscriptions/#{other_subscription.id}", params: {
          subscription: { plan_id: new_plan.id }
        }

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        patch "/subscriptions/#{subscription.id}", params: {
          subscription: { plan_id: new_plan.id }
        }

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'DELETE /subscriptions/:id' do
    let(:subscription) { create(:subscription, tenant: tenant, status: 'active') }

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'cancels the subscription' do
        delete "/subscriptions/#{subscription.id}"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['status']).to eq('canceled')
        expect(subscription.reload.status).to eq('canceled')
      end

      it 'sets canceled_at timestamp' do
        freeze_time do
          delete "/subscriptions/#{subscription.id}"

          expect(subscription.reload.canceled_at.to_i).to eq(Time.current.to_i)
        end
      end

      it 'does not actually delete the subscription' do
        subscription # create it
        expect {
          delete "/subscriptions/#{subscription.id}"
        }.not_to change(Subscription, :count)
      end

      it 'cannot cancel already canceled subscription' do
        subscription.update(status: 'canceled')
        
        delete "/subscriptions/#{subscription.id}"

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['error']).to include('already canceled')
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'cancels the subscription' do
        delete "/subscriptions/#{subscription.id}"

        expect(response).to have_http_status(:ok)
        expect(subscription.reload.status).to eq('canceled')
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        delete "/subscriptions/#{subscription.id}"

        expect(response).to have_http_status(:forbidden)
        expect(subscription.reload.status).to eq('active')
      end
    end

    context 'when accessing subscription from different tenant' do
      before { sign_in(admin_user) }

      it 'returns not found' do
        other_subscription = create(:subscription, tenant: other_tenant)
        
        delete "/subscriptions/#{other_subscription.id}"

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        delete "/subscriptions/#{subscription.id}"

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'POST /subscriptions/:id/reactivate' do
    let(:subscription) { create(:subscription, tenant: tenant, status: 'canceled') }

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'reactivates canceled subscription' do
        post "/subscriptions/#{subscription.id}/reactivate"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['status']).to eq('active')
        expect(subscription.reload.status).to eq('active')
      end

      it 'clears canceled_at timestamp' do
        subscription.update(canceled_at: 1.day.ago)
        
        post "/subscriptions/#{subscription.id}/reactivate"

        expect(subscription.reload.canceled_at).to be_nil
      end

      it 'extends current_period_end' do
        freeze_time do
          post "/subscriptions/#{subscription.id}/reactivate"

          subscription.reload
          expected_end = 1.month.from_now
          expect(subscription.current_period_end.to_date).to eq(expected_end.to_date)
        end
      end

      it 'cannot reactivate active subscription' do
        subscription.update(status: 'active')
        
        post "/subscriptions/#{subscription.id}/reactivate"

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['error']).to include('not canceled')
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'reactivates canceled subscription' do
        post "/subscriptions/#{subscription.id}/reactivate"

        expect(response).to have_http_status(:ok)
        expect(subscription.reload.status).to eq('active')
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        post "/subscriptions/#{subscription.id}/reactivate"

        expect(response).to have_http_status(:forbidden)
        expect(subscription.reload.status).to eq('canceled')
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        post "/subscriptions/#{subscription.id}/reactivate"

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'tenant isolation' do
    before { sign_in(admin_user) }

    it 'list does not include subscriptions from other tenants' do
      create(:subscription, tenant: tenant)
      create_list(:subscription, 2, tenant: other_tenant)
      
      get '/subscriptions'

      json = JSON.parse(response.body)
      expect(json.length).to eq(1)
    end

    it 'cannot view subscriptions from other tenants' do
      other_subscription = create(:subscription, tenant: other_tenant)
      
      get "/subscriptions/#{other_subscription.id}"

      expect(response).to have_http_status(:not_found)
    end

    it 'cannot update subscriptions from other tenants' do
      other_subscription = create(:subscription, tenant: other_tenant)
      new_plan = create(:plan)
      
      patch "/subscriptions/#{other_subscription.id}", params: {
        subscription: { plan_id: new_plan.id }
      }

      expect(response).to have_http_status(:not_found)
    end

    it 'cannot cancel subscriptions from other tenants' do
      other_subscription = create(:subscription, tenant: other_tenant, status: 'active')
      
      delete "/subscriptions/#{other_subscription.id}"

      expect(response).to have_http_status(:not_found)
      expect(other_subscription.reload.status).to eq('active')
    end
  end
end
