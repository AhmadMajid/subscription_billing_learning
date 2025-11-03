require 'rails_helper'

RSpec.describe 'Users', type: :request do
  let(:tenant) { create(:tenant) }
  let(:admin_user) { create(:user, :admin, tenant: tenant) }
  let(:owner_user) { create(:user, :owner, tenant: tenant) }
  let(:regular_user) { create(:user, tenant: tenant) }
  let(:other_tenant) { create(:tenant) }
  let(:other_tenant_user) { create(:user, tenant: other_tenant) }

  describe 'GET /users' do
    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'returns all users in tenant' do
        users = create_list(:user, 3, tenant: tenant)
        get '/users'

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.length).to eq(4) # 3 + admin_user
        expect(json.map { |u| u['id'] }).to include(admin_user.id)
      end

      it 'does not return users from other tenants' do
        create_list(:user, 2, tenant: other_tenant)
        get '/users'

        json = JSON.parse(response.body)
        user_ids = json.map { |u| u['id'] }
        expect(user_ids).not_to include(other_tenant_user.id)
      end

      it 'returns users with role information' do
        get '/users'

        json = JSON.parse(response.body)
        expect(json.first).to have_key('role')
        expect(json.first).to have_key('status')
      end

      it 'does not expose password_digest' do
        get '/users'

        json = JSON.parse(response.body)
        expect(json.first).not_to have_key('password_digest')
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'returns all users in tenant' do
        create_list(:user, 2, tenant: tenant)
        get '/users'

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json.length).to eq(3) # 2 + owner_user
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        get '/users'

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        get '/users'

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'GET /users/:id' do
    let(:target_user) { create(:user, tenant: tenant) }

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'returns the user' do
        get "/users/#{target_user.id}"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['id']).to eq(target_user.id)
        expect(json['email']).to eq(target_user.email)
      end

      it 'does not expose password_digest' do
        get "/users/#{target_user.id}"

        json = JSON.parse(response.body)
        expect(json).not_to have_key('password_digest')
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'returns the user' do
        get "/users/#{target_user.id}"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['id']).to eq(target_user.id)
      end
    end

    context 'when authenticated as regular user viewing self' do
      before { sign_in(regular_user) }

      it 'returns own user data' do
        get "/users/#{regular_user.id}"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['id']).to eq(regular_user.id)
      end
    end

    context 'when authenticated as regular user viewing others' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        get "/users/#{target_user.id}"

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when accessing user from different tenant' do
      before { sign_in(admin_user) }

      it 'returns not found' do
        get "/users/#{other_tenant_user.id}"

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        get "/users/#{target_user.id}"

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'POST /users' do
    let(:valid_params) do
      {
        user: {
          email: 'newuser@example.com',
          password: 'password123',
          password_confirmation: 'password123',
          first_name: 'New',
          last_name: 'User'
        }
      }
    end

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'creates a new user' do
        expect {
          post '/users', params: valid_params
        }.to change(User, :count).by(1)

        expect(response).to have_http_status(:created)
      end

      it 'associates user with current tenant' do
        post '/users', params: valid_params

        new_user = User.last
        expect(new_user.tenant_id).to eq(tenant.id)
      end

      it 'sets default role to user' do
        post '/users', params: valid_params

        json = JSON.parse(response.body)
        expect(json['role']).to eq('user')
      end

      it 'sets default status to active' do
        post '/users', params: valid_params

        json = JSON.parse(response.body)
        expect(json['status']).to eq('active')
      end

      it 'returns error for duplicate email in tenant' do
        create(:user, email: 'duplicate@example.com', tenant: tenant)
        
        post '/users', params: {
          user: valid_params[:user].merge(email: 'duplicate@example.com')
        }

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']['email']).to be_present
      end

      it 'allows same email in different tenant' do
        create(:user, email: 'same@example.com', tenant: other_tenant)
        
        post '/users', params: {
          user: valid_params[:user].merge(email: 'same@example.com')
        }

        expect(response).to have_http_status(:created)
      end

      it 'returns error for invalid email' do
        post '/users', params: {
          user: valid_params[:user].merge(email: 'invalid')
        }

        expect(response).to have_http_status(:unprocessable_entity)
      end

      it 'returns error for short password' do
        post '/users', params: {
          user: valid_params[:user].merge(password: '123', password_confirmation: '123')
        }

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']['password']).to be_present
      end

      it 'does not allow setting role through params' do
        post '/users', params: {
          user: valid_params[:user].merge(role: 'owner')
        }

        new_user = User.last
        expect(new_user.role).to eq('user')
      end

      it 'does not allow setting tenant_id through params' do
        post '/users', params: {
          user: valid_params[:user].merge(tenant_id: other_tenant.id)
        }

        new_user = User.last
        expect(new_user.tenant_id).to eq(tenant.id)
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'creates a new user' do
        expect {
          post '/users', params: valid_params
        }.to change(User, :count).by(1)

        expect(response).to have_http_status(:created)
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        post '/users', params: valid_params

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        post '/users', params: valid_params

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'PATCH /users/:id' do
    let(:target_user) { create(:user, tenant: tenant) }

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'updates the user' do
        patch "/users/#{target_user.id}", params: {
          user: { first_name: 'Updated' }
        }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['first_name']).to eq('Updated')
        expect(target_user.reload.first_name).to eq('Updated')
      end

      it 'updates user email' do
        patch "/users/#{target_user.id}", params: {
          user: { email: 'newemail@example.com' }
        }

        expect(response).to have_http_status(:ok)
        expect(target_user.reload.email).to eq('newemail@example.com')
      end

      it 'can update user status' do
        patch "/users/#{target_user.id}", params: {
          user: { status: 'suspended' }
        }

        expect(response).to have_http_status(:ok)
        expect(target_user.reload.status).to eq('suspended')
      end

      it 'can update user role' do
        patch "/users/#{target_user.id}", params: {
          user: { role: 'admin' }
        }

        expect(response).to have_http_status(:ok)
        expect(target_user.reload.role).to eq('admin')
      end

      it 'returns error for invalid data' do
        patch "/users/#{target_user.id}", params: {
          user: { email: 'invalid' }
        }

        expect(response).to have_http_status(:unprocessable_entity)
      end

      it 'does not allow changing tenant_id' do
        patch "/users/#{target_user.id}", params: {
          user: { tenant_id: other_tenant.id }
        }

        expect(target_user.reload.tenant_id).to eq(tenant.id)
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'updates the user' do
        patch "/users/#{target_user.id}", params: {
          user: { first_name: 'Owner Updated' }
        }

        expect(response).to have_http_status(:ok)
        expect(target_user.reload.first_name).to eq('Owner Updated')
      end

      it 'can update user role' do
        patch "/users/#{target_user.id}", params: {
          user: { role: 'admin' }
        }

        expect(response).to have_http_status(:ok)
        expect(target_user.reload.role).to eq('admin')
      end
    end

    context 'when authenticated as regular user updating self' do
      before { sign_in(regular_user) }

      it 'can update own profile' do
        patch "/users/#{regular_user.id}", params: {
          user: { first_name: 'Self Updated' }
        }

        expect(response).to have_http_status(:ok)
        expect(regular_user.reload.first_name).to eq('Self Updated')
      end

      it 'cannot update own role' do
        patch "/users/#{regular_user.id}", params: {
          user: { role: 'admin' }
        }

        expect(regular_user.reload.role).to eq('user')
      end

      it 'cannot update own status' do
        patch "/users/#{regular_user.id}", params: {
          user: { status: 'suspended' }
        }

        expect(regular_user.reload.status).to eq('active')
      end
    end

    context 'when authenticated as regular user updating others' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        patch "/users/#{target_user.id}", params: {
          user: { first_name: 'Unauthorized' }
        }

        expect(response).to have_http_status(:forbidden)
        expect(target_user.reload.first_name).not_to eq('Unauthorized')
      end
    end

    context 'when accessing user from different tenant' do
      before { sign_in(admin_user) }

      it 'returns not found' do
        patch "/users/#{other_tenant_user.id}", params: {
          user: { first_name: 'Hacked' }
        }

        expect(response).to have_http_status(:not_found)
        expect(other_tenant_user.reload.first_name).not_to eq('Hacked')
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        patch "/users/#{target_user.id}", params: {
          user: { first_name: 'Unauthorized' }
        }

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'DELETE /users/:id' do
    let(:target_user) { create(:user, tenant: tenant) }

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'marks user as inactive' do
        delete "/users/#{target_user.id}"

        expect(response).to have_http_status(:no_content)
        expect(target_user.reload.status).to eq('inactive')
      end

      it 'does not actually delete the user' do
        target_user # create the user
        expect {
          delete "/users/#{target_user.id}"
        }.not_to change(User, :count)
      end

      it 'cannot delete self' do
        delete "/users/#{admin_user.id}"

        expect(response).to have_http_status(:unprocessable_entity)
        expect(admin_user.reload.status).to eq('active')
      end
    end

    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'marks user as inactive' do
        delete "/users/#{target_user.id}"

        expect(response).to have_http_status(:no_content)
        expect(target_user.reload.status).to eq('inactive')
      end

      it 'cannot delete self' do
        delete "/users/#{owner_user.id}"

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden when trying to delete others' do
        delete "/users/#{target_user.id}"

        expect(response).to have_http_status(:forbidden)
        expect(target_user.reload.status).to eq('active')
      end

      it 'returns forbidden when trying to delete self' do
        delete "/users/#{regular_user.id}"

        expect(response).to have_http_status(:forbidden)
        expect(regular_user.reload.status).to eq('active')
      end
    end

    context 'when accessing user from different tenant' do
      before { sign_in(admin_user) }

      it 'returns not found' do
        delete "/users/#{other_tenant_user.id}"

        expect(response).to have_http_status(:not_found)
        expect(other_tenant_user.reload.status).to eq('active')
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        delete "/users/#{target_user.id}"

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'tenant isolation' do
    before { sign_in(admin_user) }

    it 'list does not include users from other tenants' do
      create_list(:user, 3, tenant: other_tenant)
      get '/users'

      json = JSON.parse(response.body)
      user_ids = json.map { |u| u['id'] }
      
      other_tenant.users.each do |user|
        expect(user_ids).not_to include(user.id)
      end
    end

    it 'cannot view users from other tenants' do
      get "/users/#{other_tenant_user.id}"

      expect(response).to have_http_status(:not_found)
    end

    it 'cannot update users from other tenants' do
      patch "/users/#{other_tenant_user.id}", params: {
        user: { first_name: 'Hacked' }
      }

      expect(response).to have_http_status(:not_found)
      expect(other_tenant_user.reload.first_name).not_to eq('Hacked')
    end

    it 'cannot delete users from other tenants' do
      delete "/users/#{other_tenant_user.id}"

      expect(response).to have_http_status(:not_found)
      expect(other_tenant_user.reload.status).to eq('active')
    end
  end
end
