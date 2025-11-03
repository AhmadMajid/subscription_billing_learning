require 'rails_helper'

RSpec.describe 'Sessions', type: :request do
  let(:tenant) { create(:tenant) }
  let(:user) { create(:user, tenant: tenant, email: 'user@example.com', password: 'Password123!', password_confirmation: 'Password123!') }

  describe 'POST /login' do
    context 'with valid credentials' do
      it 'logs in the user and returns user data' do
        post '/login', params: {
          email: user.email,
          password: 'Password123!'
        }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['user']['id']).to eq(user.id)
        expect(json['user']['email']).to eq(user.email)
        expect(json['user']).not_to have_key('password_digest')
      end

      it 'creates a session' do
        post '/login', params: {
          email: user.email,
          password: 'Password123!'
        }

        expect(session[:user_id]).to eq(user.id)
      end

      it 'updates last_login_at timestamp' do
        expect {
          post '/login', params: {
            email: user.email,
            password: 'Password123!'
          }
        }.to change { user.reload.last_login_at }
      end

      it 'handles case-insensitive email' do
        post '/login', params: {
          email: user.email.upcase,
          password: 'Password123!'
        }

        expect(response).to have_http_status(:ok)
        expect(session[:user_id]).to eq(user.id)
      end
    end

    context 'with invalid credentials' do
      it 'returns unauthorized with wrong password' do
        post '/login', params: {
          email: user.email,
          password: 'WrongPassword'
        }

        expect(response).to have_http_status(:unauthorized)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Invalid email or password')
        expect(session[:user_id]).to be_nil
      end

      it 'returns unauthorized with non-existent email' do
        post '/login', params: {
          email: 'nonexistent@example.com',
          password: 'Password123!'
        }

        expect(response).to have_http_status(:unauthorized)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Invalid email or password')
      end

      it 'returns bad request with missing email' do
        post '/login', params: {
          password: 'Password123!'
        }

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Email and password are required')
      end

      it 'returns bad request with missing password' do
        post '/login', params: {
          email: user.email
        }

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Email and password are required')
      end
    end

    context 'with inactive user' do
      let(:inactive_user) { create(:user, :inactive, tenant: tenant, password: 'Password123!', password_confirmation: 'Password123!') }

      it 'returns forbidden for inactive user' do
        post '/login', params: {
          email: inactive_user.email,
          password: 'Password123!'
        }

        expect(response).to have_http_status(:forbidden)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Account is not active')
      end
    end

    context 'with suspended user' do
      let(:suspended_user) { create(:user, :suspended, tenant: tenant, password: 'Password123!', password_confirmation: 'Password123!') }

      it 'returns forbidden for suspended user' do
        post '/login', params: {
          email: suspended_user.email,
          password: 'Password123!'
        }

        expect(response).to have_http_status(:forbidden)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Account is suspended')
      end
    end
  end

  describe 'DELETE /logout' do
    context 'when logged in' do
      before do
        post '/login', params: {
          email: user.email,
          password: 'Password123!'
        }
      end

      it 'logs out the user' do
        delete '/logout'

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['message']).to eq('Logged out successfully')
      end

      it 'clears the session' do
        delete '/logout'

        expect(session[:user_id]).to be_nil
      end
    end

    context 'when not logged in' do
      it 'returns ok even if not logged in' do
        delete '/logout'

        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe 'GET /me' do
    context 'when logged in' do
      before do
        post '/login', params: {
          email: user.email,
          password: 'Password123!'
        }
      end

      it 'returns current user data' do
        get '/me'

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['user']['id']).to eq(user.id)
        expect(json['user']['email']).to eq(user.email)
        expect(json['user']).not_to have_key('password_digest')
      end

      it 'includes tenant information' do
        get '/me'

        json = JSON.parse(response.body)
        expect(json['user']['tenant_id']).to eq(tenant.id)
      end
    end

    context 'when not logged in' do
      it 'returns unauthorized' do
        get '/me'

        expect(response).to have_http_status(:unauthorized)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Not authenticated')
      end
    end
  end
end
