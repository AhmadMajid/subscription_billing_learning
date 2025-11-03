require 'rails_helper'

RSpec.describe User, type: :model do
  describe 'associations' do
    it { should belong_to(:tenant) }
    it { should have_many(:subscriptions).dependent(:destroy) }
  end

  describe 'validations' do
    subject { build(:user) }

    it { should validate_presence_of(:email) }
    it { should validate_presence_of(:tenant_id) }
    it { should allow_value('user@example.com').for(:email) }
    it { should_not allow_value('invalid-email').for(:email) }
    it { should validate_length_of(:first_name).is_at_most(50) }
    it { should validate_length_of(:last_name).is_at_most(50) }
    it { should validate_inclusion_of(:role).in_array(%w[user admin owner]) }
    it { should validate_inclusion_of(:status).in_array(%w[active inactive suspended]) }

    describe 'email uniqueness' do
      it 'validates uniqueness scoped to tenant' do
        tenant1 = create(:tenant)
        tenant2 = create(:tenant)
        user1 = create(:user, email: 'test@example.com', tenant: tenant1)

        # Same email in different tenant should be allowed
        user2 = build(:user, email: 'test@example.com', tenant: tenant2)
        expect(user2).to be_valid

        # Same email in same tenant should not be allowed
        user3 = build(:user, email: 'test@example.com', tenant: tenant1)
        expect(user3).not_to be_valid
      end
    end
  end

  describe 'callbacks' do
    context 'before_validation' do
      it 'normalizes email to lowercase' do
        user = build(:user, email: 'USER@EXAMPLE.COM')
        user.valid?
        expect(user.email).to eq('user@example.com')
      end

      it 'sets default role on create' do
        user = build(:user, role: nil)
        user.valid?
        expect(user.role).to eq('user')
      end
    end

    context 'after_create' do
      it 'logs user creation' do
        expect(Rails.logger).to receive(:info).with(/User created/)
        create(:user)
      end
    end
  end

  describe 'scopes' do
    let(:tenant) { create(:tenant) }
    let!(:active_user) { create(:user, status: 'active', tenant: tenant) }
    let!(:inactive_user) { create(:user, status: 'inactive', tenant: tenant) }
    let!(:suspended_user) { create(:user, status: 'suspended', tenant: tenant) }
    let!(:admin_user) { create(:user, :admin, tenant: tenant) }
    let!(:owner_user) { create(:user, :owner, tenant: tenant) }

    describe '.active' do
      it 'returns only active users' do
        expect(User.active).to include(active_user)
        expect(User.active).not_to include(inactive_user, suspended_user)
      end
    end

    describe '.inactive' do
      it 'returns only inactive users' do
        expect(User.inactive).to contain_exactly(inactive_user)
      end
    end

    describe '.suspended' do
      it 'returns only suspended users' do
        expect(User.suspended).to contain_exactly(suspended_user)
      end
    end

    describe '.admins' do
      it 'returns only admin users' do
        expect(User.admins).to contain_exactly(admin_user)
      end
    end

    describe '.owners' do
      it 'returns only owner users' do
        expect(User.owners).to contain_exactly(owner_user)
      end
    end

    describe '.for_tenant' do
      it 'returns users for specific tenant' do
        other_tenant = create(:tenant)
        other_user = create(:user, tenant: other_tenant)

        expect(User.for_tenant(tenant.id)).to include(active_user)
        expect(User.for_tenant(tenant.id)).not_to include(other_user)
      end
    end
  end

  describe 'instance methods' do
    describe '#full_name' do
      it 'returns first and last name combined' do
        user = build(:user, first_name: 'John', last_name: 'Doe')
        expect(user.full_name).to eq('John Doe')
      end

      it 'returns email when name is not present' do
        user = build(:user, first_name: nil, last_name: nil, email: 'test@example.com')
        expect(user.full_name).to eq('test@example.com')
      end
    end

    describe '#active?' do
      it 'returns true when status is active' do
        user = build(:user, status: 'active')
        expect(user.active?).to be true
      end
    end

    describe '#inactive?' do
      it 'returns true when status is inactive' do
        user = build(:user, status: 'inactive')
        expect(user.inactive?).to be true
      end
    end

    describe '#suspended?' do
      it 'returns true when status is suspended' do
        user = build(:user, status: 'suspended')
        expect(user.suspended?).to be true
      end
    end

    describe '#admin?' do
      it 'returns true for admin role' do
        user = build(:user, :admin)
        expect(user.admin?).to be true
      end

      it 'returns true for owner role' do
        user = build(:user, :owner)
        expect(user.admin?).to be true
      end

      it 'returns false for user role' do
        user = build(:user, role: 'user')
        expect(user.admin?).to be false
      end
    end

    describe '#owner?' do
      it 'returns true for owner role' do
        user = build(:user, :owner)
        expect(user.owner?).to be true
      end
    end

    describe '#activate!' do
      it 'updates status to active' do
        user = create(:user, :inactive)
        user.activate!
        expect(user.reload.status).to eq('active')
      end
    end

    describe '#deactivate!' do
      it 'updates status to inactive' do
        user = create(:user, status: 'active')
        user.deactivate!
        expect(user.reload.status).to eq('inactive')
      end
    end

    describe '#suspend!' do
      it 'updates status to suspended' do
        user = create(:user, status: 'active')
        user.suspend!
        expect(user.reload.status).to eq('suspended')
      end
    end

    describe '#update_last_login!' do
      it 'updates last_login_at timestamp' do
        user = create(:user)
        expect {
          user.update_last_login!
        }.to change { user.reload.last_login_at }
      end
    end
  end

  describe 'password authentication' do
    it 'authenticates with correct password' do
      user = create(:user)
      expect(user.authenticate('Password123!')).to eq(user)
    end

    it 'does not authenticate with incorrect password' do
      user = create(:user)
      expect(user.authenticate('WrongPassword')).to be false
    end
  end
end
