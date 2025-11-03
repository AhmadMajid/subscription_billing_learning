require 'rails_helper'

RSpec.describe Tenant, type: :model do
  describe 'associations' do
    it { should have_many(:users).dependent(:destroy) }
    it { should have_many(:subscriptions).dependent(:destroy) }
  end

  describe 'validations' do
    subject { build(:tenant) }

    it { should validate_presence_of(:name) }
    it { should validate_length_of(:name).is_at_least(2).is_at_most(100) }
    
    describe 'slug validation' do
      it 'validates uniqueness of slug' do
        create(:tenant, slug: 'unique-slug')
        duplicate = build(:tenant, slug: 'unique-slug')
        expect(duplicate).not_to be_valid
        expect(duplicate.errors[:slug]).to include('has already been taken')
      end

      it 'validates slug format' do
        tenant = build(:tenant, slug: 'Invalid Slug')
        expect(tenant).not_to be_valid
      end
    end

    it { should allow_value('valid-slug-123').for(:slug) }
    it { should_not allow_value('Invalid Slug').for(:slug) }
    it { should_not allow_value('invalid_slug').for(:slug) }
    it { should validate_inclusion_of(:status).in_array(%w[active inactive suspended]) }
  end

  describe 'callbacks' do
    context 'before_validation' do
      it 'generates slug from name if slug is blank' do
        tenant = build(:tenant, name: 'Test Company', slug: nil)
        tenant.valid?
        expect(tenant.slug).to eq('test-company')
      end

      it 'does not override existing slug' do
        tenant = build(:tenant, name: 'Test Company', slug: 'custom-slug')
        tenant.valid?
        expect(tenant.slug).to eq('custom-slug')
      end

      it 'normalizes slug to lowercase' do
        tenant = build(:tenant, slug: 'UPPERCASE-SLUG')
        tenant.valid?
        expect(tenant.slug).to eq('uppercase-slug')
      end
    end
  end

  describe 'scopes' do
    let!(:active_tenant) { create(:tenant, status: 'active') }
    let!(:inactive_tenant) { create(:tenant, status: 'inactive') }
    let!(:suspended_tenant) { create(:tenant, status: 'suspended') }

    describe '.active' do
      it 'returns only active tenants' do
        expect(Tenant.active).to contain_exactly(active_tenant)
      end
    end

    describe '.inactive' do
      it 'returns only inactive tenants' do
        expect(Tenant.inactive).to contain_exactly(inactive_tenant)
      end
    end

    describe '.suspended' do
      it 'returns only suspended tenants' do
        expect(Tenant.suspended).to contain_exactly(suspended_tenant)
      end
    end
  end

  describe 'instance methods' do
    describe '#active?' do
      it 'returns true when status is active' do
        tenant = build(:tenant, status: 'active')
        expect(tenant.active?).to be true
      end

      it 'returns false when status is not active' do
        tenant = build(:tenant, status: 'inactive')
        expect(tenant.active?).to be false
      end
    end

    describe '#inactive?' do
      it 'returns true when status is inactive' do
        tenant = build(:tenant, status: 'inactive')
        expect(tenant.inactive?).to be true
      end
    end

    describe '#suspended?' do
      it 'returns true when status is suspended' do
        tenant = build(:tenant, status: 'suspended')
        expect(tenant.suspended?).to be true
      end
    end

    describe '#activate!' do
      it 'updates status to active' do
        tenant = create(:tenant, status: 'inactive')
        tenant.activate!
        expect(tenant.reload.status).to eq('active')
      end
    end

    describe '#deactivate!' do
      it 'updates status to inactive' do
        tenant = create(:tenant, status: 'active')
        tenant.deactivate!
        expect(tenant.reload.status).to eq('inactive')
      end
    end

    describe '#suspend!' do
      it 'updates status to suspended' do
        tenant = create(:tenant, status: 'active')
        tenant.suspend!
        expect(tenant.reload.status).to eq('suspended')
      end
    end
  end
end
