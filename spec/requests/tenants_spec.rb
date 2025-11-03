require 'rails_helper'

RSpec.describe 'Tenants', type: :request do
  let(:tenant) { create(:tenant) }
  let(:admin_user) { create(:user, :admin, tenant: tenant) }
  let(:owner_user) { create(:user, :owner, tenant: tenant) }
  let(:regular_user) { create(:user, tenant: tenant) }
  let(:other_tenant) { create(:tenant) }
  let(:other_tenant_user) { create(:user, tenant: other_tenant) }

  describe 'GET /tenants/:id' do
    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'returns the tenant' do
        get "/tenants/#{tenant.id}"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['id']).to eq(tenant.id)
        expect(json['name']).to eq(tenant.name)
        expect(json['slug']).to eq(tenant.slug)
      end

      it 'returns tenant with user count' do
        create_list(:user, 3, tenant: tenant)
        get "/tenants/#{tenant.id}"

        json = JSON.parse(response.body)
        expect(json['users_count']).to eq(4) # 3 + owner_user
      end
    end

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'returns the tenant' do
        get "/tenants/#{tenant.id}"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['id']).to eq(tenant.id)
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        get "/tenants/#{tenant.id}"

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when accessing different tenant' do
      before { sign_in(owner_user) }

      it 'returns not found' do
        get "/tenants/#{other_tenant.id}"

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        get "/tenants/#{tenant.id}"

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'PATCH /tenants/:id' do
    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'updates the tenant' do
        patch "/tenants/#{tenant.id}", params: {
          tenant: { name: 'Updated Name' }
        }

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['name']).to eq('Updated Name')
        expect(tenant.reload.name).to eq('Updated Name')
      end

      it 'updates tenant slug' do
        patch "/tenants/#{tenant.id}", params: {
          tenant: { slug: 'new-slug' }
        }

        expect(response).to have_http_status(:ok)
        expect(tenant.reload.slug).to eq('new-slug')
      end

      it 'returns error for invalid data' do
        patch "/tenants/#{tenant.id}", params: {
          tenant: { name: '' }
        }

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
      end

      it 'returns error for duplicate slug' do
        other_tenant = create(:tenant, slug: 'taken-slug')
        
        patch "/tenants/#{tenant.id}", params: {
          tenant: { slug: 'taken-slug' }
        }

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['errors']['slug']).to be_present
      end

      it 'does not update status field' do
        patch "/tenants/#{tenant.id}", params: {
          tenant: { status: 'suspended' }
        }

        expect(tenant.reload.status).to eq('active')
      end
    end

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'updates the tenant' do
        patch "/tenants/#{tenant.id}", params: {
          tenant: { name: 'Admin Updated' }
        }

        expect(response).to have_http_status(:ok)
        expect(tenant.reload.name).to eq('Admin Updated')
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        patch "/tenants/#{tenant.id}", params: {
          tenant: { name: 'Should Not Update' }
        }

        expect(response).to have_http_status(:forbidden)
        expect(tenant.reload.name).not_to eq('Should Not Update')
      end
    end

    context 'when accessing different tenant' do
      before { sign_in(owner_user) }

      it 'returns not found' do
        patch "/tenants/#{other_tenant.id}", params: {
          tenant: { name: 'Unauthorized Update' }
        }

        expect(response).to have_http_status(:not_found)
        expect(other_tenant.reload.name).not_to eq('Unauthorized Update')
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        patch "/tenants/#{tenant.id}", params: {
          tenant: { name: 'Unauthorized' }
        }

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'DELETE /tenants/:id' do
    context 'when authenticated as owner' do
      before { sign_in(owner_user) }

      it 'marks tenant as inactive' do
        delete "/tenants/#{tenant.id}"

        expect(response).to have_http_status(:no_content)
        expect(tenant.reload.status).to eq('inactive')
      end

      it 'does not actually delete the tenant' do
        expect {
          delete "/tenants/#{tenant.id}"
        }.not_to change(Tenant, :count)
      end

      it 'marks all tenant users as inactive' do
        users = create_list(:user, 3, tenant: tenant)
        
        delete "/tenants/#{tenant.id}"

        users.each do |user|
          expect(user.reload.status).to eq('inactive')
        end
        expect(owner_user.reload.status).to eq('inactive')
      end
    end

    context 'when authenticated as admin' do
      before { sign_in(admin_user) }

      it 'returns forbidden' do
        delete "/tenants/#{tenant.id}"

        expect(response).to have_http_status(:forbidden)
        expect(tenant.reload.status).to eq('active')
      end
    end

    context 'when authenticated as regular user' do
      before { sign_in(regular_user) }

      it 'returns forbidden' do
        delete "/tenants/#{tenant.id}"

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when accessing different tenant' do
      before { sign_in(owner_user) }

      it 'returns not found' do
        delete "/tenants/#{other_tenant.id}"

        expect(response).to have_http_status(:not_found)
        expect(other_tenant.reload.status).to eq('active')
      end
    end

    context 'when not authenticated' do
      it 'returns unauthorized' do
        delete "/tenants/#{tenant.id}"

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'tenant isolation' do
    before { sign_in(owner_user) }

    it 'cannot access other tenant data' do
      get "/tenants/#{other_tenant.id}"

      expect(response).to have_http_status(:not_found)
    end

    it 'cannot update other tenant data' do
      patch "/tenants/#{other_tenant.id}", params: {
        tenant: { name: 'Hacked' }
      }

      expect(response).to have_http_status(:not_found)
      expect(other_tenant.reload.name).not_to eq('Hacked')
    end

    it 'cannot delete other tenant' do
      delete "/tenants/#{other_tenant.id}"

      expect(response).to have_http_status(:not_found)
      expect(other_tenant.reload.status).to eq('active')
    end
  end
end
