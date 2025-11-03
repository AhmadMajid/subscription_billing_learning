require 'rails_helper'

RSpec.describe 'Registrations', type: :request do
  let(:tenant) { create(:tenant) }
  let(:valid_params) do
    {
      user: {
        email: 'newuser@example.com',
        password: 'Password123!',
        password_confirmation: 'Password123!',
        first_name: 'John',
        last_name: 'Doe',
        tenant_id: tenant.id
      }
    }
  end

  describe 'POST /signup' do
    context 'with valid parameters' do
      it 'creates a new user' do
        expect {
          post '/signup', params: valid_params
        }.to change(User, :count).by(1)
      end

      it 'returns created status' do
        post '/signup', params: valid_params

        expect(response).to have_http_status(:created)
      end

      it 'returns user data without password' do
        post '/signup', params: valid_params

        json = JSON.parse(response.body)
        expect(json['user']['email']).to eq('newuser@example.com')
        expect(json['user']['first_name']).to eq('John')
        expect(json['user']['last_name']).to eq('Doe')
        expect(json['user']).not_to have_key('password_digest')
        expect(json['user']).not_to have_key('password')
      end

      it 'logs in the user automatically' do
        post '/signup', params: valid_params

        expect(session[:user_id]).to be_present
        created_user = User.find_by(email: 'newuser@example.com')
        expect(session[:user_id]).to eq(created_user.id)
      end

      it 'sets default role to user' do
        post '/signup', params: valid_params

        created_user = User.find_by(email: 'newuser@example.com')
        expect(created_user.role).to eq('user')
      end

      it 'sets default status to active' do
        post '/signup', params: valid_params

        created_user = User.find_by(email: 'newuser@example.com')
        expect(created_user.status).to eq('active')
      end

      it 'normalizes email to lowercase' do
        params = valid_params
        params[:user][:email] = 'NewUser@EXAMPLE.COM'
        post '/signup', params: params

        created_user = User.last
        expect(created_user.email).to eq('newuser@example.com')
      end
    end

    context 'with invalid parameters' do
      it 'returns unprocessable entity with missing email' do
        params = valid_params
        params[:user].delete(:email)
        post '/signup', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to include('email')
      end

      it 'returns unprocessable entity with invalid email format' do
        params = valid_params
        params[:user][:email] = 'invalid-email'
        post '/signup', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to include('email')
      end

      it 'returns unprocessable entity with duplicate email for same tenant' do
        existing_user = create(:user, tenant: tenant, email: 'duplicate@example.com')
        params = valid_params
        params[:user][:email] = 'duplicate@example.com'
        
        post '/signup', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to include('email')
      end

      it 'allows duplicate email for different tenants' do
        other_tenant = create(:tenant)
        create(:user, tenant: other_tenant, email: 'duplicate@example.com')
        
        params = valid_params
        params[:user][:email] = 'duplicate@example.com'
        params[:user][:tenant_id] = tenant.id

        expect {
          post '/signup', params: params
        }.to change(User, :count).by(1)

        expect(response).to have_http_status(:created)
      end

      it 'returns unprocessable entity with missing password' do
        params = valid_params
        params[:user].delete(:password)
        post '/signup', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to include('password')
      end

      it 'returns unprocessable entity with short password' do
        params = valid_params
        params[:user][:password] = 'short'
        params[:user][:password_confirmation] = 'short'
        post '/signup', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to include('password')
      end

      it 'returns unprocessable entity with mismatched password confirmation' do
        params = valid_params
        params[:user][:password_confirmation] = 'DifferentPassword123!'
        post '/signup', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to include('password_confirmation')
      end

      it 'returns unprocessable entity with missing tenant_id' do
        params = valid_params
        params[:user].delete(:tenant_id)
        post '/signup', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to include('tenant')
      end

      it 'returns unprocessable entity with non-existent tenant' do
        params = valid_params
        params[:user][:tenant_id] = 99999
        post '/signup', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to include('tenant')
      end

      it 'does not create user on validation failure' do
        params = valid_params
        params[:user][:email] = 'invalid-email'

        expect {
          post '/signup', params: params
        }.not_to change(User, :count)
      end

      it 'does not log in user on validation failure' do
        params = valid_params
        params[:user][:email] = 'invalid-email'
        post '/signup', params: params

        expect(session[:user_id]).to be_nil
      end
    end

    context 'with inactive tenant' do
      let(:inactive_tenant) { create(:tenant, :inactive) }

      it 'allows registration but user inherits tenant status concerns' do
        params = valid_params
        params[:user][:tenant_id] = inactive_tenant.id

        post '/signup', params: params

        expect(response).to have_http_status(:created)
        created_user = User.last
        expect(created_user.tenant).to eq(inactive_tenant)
      end
    end

    context 'with optional name fields' do
      it 'allows registration without first_name and last_name' do
        params = valid_params
        params[:user].delete(:first_name)
        params[:user].delete(:last_name)

        expect {
          post '/signup', params: params
        }.to change(User, :count).by(1)

        expect(response).to have_http_status(:created)
      end
    end

    context 'security considerations' do
      it 'does not allow setting role through registration' do
        params = valid_params
        params[:user][:role] = 'admin'
        post '/signup', params: params

        created_user = User.last
        expect(created_user.role).to eq('user')
      end

      it 'does not allow setting status through registration' do
        params = valid_params
        params[:user][:status] = 'suspended'
        post '/signup', params: params

        created_user = User.last
        expect(created_user.status).to eq('active')
      end

      it 'does not expose password_digest in response' do
        post '/signup', params: valid_params

        json = JSON.parse(response.body)
        expect(json.to_s).not_to include('password_digest')
      end
    end
  end

  describe 'POST /signup with tenant creation' do
    let(:signup_with_tenant_params) do
      {
        user: {
          email: 'owner@newcompany.com',
          password: 'Password123!',
          password_confirmation: 'Password123!',
          first_name: 'Jane',
          last_name: 'Smith'
        },
        tenant: {
          name: 'New Company Inc'
        }
      }
    end

    context 'when creating user with new tenant' do
      it 'creates both tenant and user' do
        expect {
          post '/signup', params: signup_with_tenant_params
        }.to change(Tenant, :count).by(1).and change(User, :count).by(1)
      end

      it 'sets user as owner of new tenant' do
        post '/signup', params: signup_with_tenant_params

        created_user = User.last
        expect(created_user.role).to eq('owner')
      end

      it 'generates slug from tenant name' do
        post '/signup', params: signup_with_tenant_params

        created_tenant = Tenant.last
        expect(created_tenant.slug).to eq('new-company-inc')
      end

      it 'returns both tenant and user data' do
        post '/signup', params: signup_with_tenant_params

        json = JSON.parse(response.body)
        expect(json['user']).to be_present
        expect(json['tenant']).to be_present
        expect(json['tenant']['name']).to eq('New Company Inc')
      end

      it 'associates user with created tenant' do
        post '/signup', params: signup_with_tenant_params

        created_user = User.last
        created_tenant = Tenant.last
        expect(created_user.tenant_id).to eq(created_tenant.id)
      end
    end

    context 'with invalid tenant data' do
      it 'returns error when tenant name is too short' do
        params = signup_with_tenant_params
        params[:tenant][:name] = 'A'
        post '/signup', params: params

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to include('tenant')
      end

      it 'rolls back user creation if tenant creation fails' do
        params = signup_with_tenant_params
        params[:tenant][:name] = 'A'

        expect {
          post '/signup', params: params
        }.not_to change(User, :count)
      end
    end
  end
end
