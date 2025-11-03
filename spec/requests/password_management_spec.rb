require 'rails_helper'

RSpec.describe 'Password Management', type: :request do
  let(:tenant) { create(:tenant) }
  let(:user) { create(:user, tenant: tenant, email: 'user@example.com', password: 'OldPassword123!', password_confirmation: 'OldPassword123!') }

  describe 'POST /password/reset-request' do
    context 'with valid email' do
      it 'returns success message' do
        post '/password/reset-request', params: { email: user.email }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['message']).to eq('If that email exists, we sent password reset instructions')
      end

      it 'does not reveal if email exists (security)' do
        post '/password/reset-request', params: { email: 'nonexistent@example.com' }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['message']).to eq('If that email exists, we sent password reset instructions')
      end
    end

    context 'with missing email' do
      it 'returns bad request' do
        post '/password/reset-request', params: {}

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Email is required')
      end
    end
  end

  describe 'POST /password/change' do
    before do
      post '/login', params: {
        email: user.email,
        password: 'OldPassword123!'
      }
    end

    context 'when authenticated' do
      context 'with valid passwords' do
        it 'changes the password' do
          post '/password/change', params: {
            current_password: 'OldPassword123!',
            new_password: 'NewPassword123!',
            new_password_confirmation: 'NewPassword123!'
          }

          expect(response).to have_http_status(:ok)
          json = JSON.parse(response.body)
          expect(json['message']).to eq('Password changed successfully')
        end

        it 'allows login with new password' do
          post '/password/change', params: {
            current_password: 'OldPassword123!',
            new_password: 'NewPassword123!',
            new_password_confirmation: 'NewPassword123!'
          }

          delete '/logout'

          post '/login', params: {
            email: user.email,
            password: 'NewPassword123!'
          }

          expect(response).to have_http_status(:ok)
          expect(session[:user_id]).to eq(user.id)
        end

        it 'prevents login with old password' do
          post '/password/change', params: {
            current_password: 'OldPassword123!',
            new_password: 'NewPassword123!',
            new_password_confirmation: 'NewPassword123!'
          }

          delete '/logout'

          post '/login', params: {
            email: user.email,
            password: 'OldPassword123!'
          }

          expect(response).to have_http_status(:unauthorized)
        end
      end

      context 'with invalid current password' do
        it 'returns unauthorized' do
          post '/password/change', params: {
            current_password: 'WrongPassword',
            new_password: 'NewPassword123!',
            new_password_confirmation: 'NewPassword123!'
          }

          expect(response).to have_http_status(:unauthorized)
          json = JSON.parse(response.body)
          expect(json['error']).to eq('Current password is incorrect')
        end

        it 'does not change the password' do
          post '/password/change', params: {
            current_password: 'WrongPassword',
            new_password: 'NewPassword123!',
            new_password_confirmation: 'NewPassword123!'
          }

          delete '/logout'

          post '/login', params: {
            email: user.email,
            password: 'OldPassword123!'
          }

          expect(response).to have_http_status(:ok)
        end
      end

      context 'with mismatched new password confirmation' do
        it 'returns unprocessable entity' do
          post '/password/change', params: {
            current_password: 'OldPassword123!',
            new_password: 'NewPassword123!',
            new_password_confirmation: 'DifferentPassword123!'
          }

          expect(response).to have_http_status(:unprocessable_entity)
          json = JSON.parse(response.body)
          expect(json['errors']).to include('password_confirmation')
        end
      end

      context 'with weak new password' do
        it 'returns unprocessable entity for short password' do
          post '/password/change', params: {
            current_password: 'OldPassword123!',
            new_password: 'short',
            new_password_confirmation: 'short'
          }

          expect(response).to have_http_status(:unprocessable_entity)
          json = JSON.parse(response.body)
          expect(json['errors']).to include('password')
        end
      end

      context 'with missing parameters' do
        it 'returns bad request when current_password is missing' do
          post '/password/change', params: {
            new_password: 'NewPassword123!',
            new_password_confirmation: 'NewPassword123!'
          }

          expect(response).to have_http_status(:bad_request)
        end

        it 'returns bad request when new_password is missing' do
          post '/password/change', params: {
            current_password: 'OldPassword123!',
            new_password_confirmation: 'NewPassword123!'
          }

          expect(response).to have_http_status(:bad_request)
        end
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        delete '/logout'

        post '/password/change', params: {
          current_password: 'OldPassword123!',
          new_password: 'NewPassword123!',
          new_password_confirmation: 'NewPassword123!'
        }

        expect(response).to have_http_status(:unauthorized)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Not authenticated')
      end
    end
  end
end
