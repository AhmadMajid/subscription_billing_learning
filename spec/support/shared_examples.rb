# Shared examples for multi-tenant models
RSpec.shared_examples 'a multi-tenant model' do
  it 'belongs to a tenant' do
    expect(subject.class.reflect_on_association(:tenant)).to be_present
  end

  it 'validates presence of tenant_id' do
    subject.tenant = nil
    subject.valid?
    expect(subject.errors[:tenant_id]).to include("can't be blank")
  end

  it 'scopes queries by tenant' do
    expect(subject.class).to respond_to(:by_tenant)
  end
end

# Shared examples for status-based models
RSpec.shared_examples 'a status-based model' do |valid_statuses|
  it 'validates status inclusion' do
    valid_statuses.each do |status|
      subject.status = status
      expect(subject).to be_valid, "Expected #{status} to be valid"
    end
  end

  it 'provides status predicate methods' do
    valid_statuses.each do |status|
      method_name = "#{status}?"
      expect(subject).to respond_to(method_name)
    end
  end
end

# Shared examples for models with slugs
RSpec.shared_examples 'a sluggable model' do
  it 'generates slug from name if not present' do
    subject.name = 'Test Name'
    subject.slug = nil
    subject.validate
    expect(subject.slug).to eq('test-name')
  end

  it 'validates slug uniqueness' do
    existing = create(described_class.name.underscore.to_sym, slug: 'unique-slug')
    subject.slug = existing.slug
    expect(subject).not_to be_valid
  end

  it 'normalizes slug to lowercase' do
    subject.slug = 'UPPER-CASE'
    subject.validate
    expect(subject.slug).to eq('upper-case')
  end
end

# Helper methods for testing
module SpecHelpers
  def freeze_time(&block)
    freeze_time = Time.current
    allow(Time).to receive(:current).and_return(freeze_time)
    allow(Time).to receive(:now).and_return(freeze_time)
    block.call if block_given?
  ensure
    allow(Time).to receive(:current).and_call_original
    allow(Time).to receive(:now).and_call_original
  end

  def with_tenant(tenant, &block)
    Current.tenant = tenant
    block.call if block_given?
  ensure
    Current.tenant = nil
  end

  def expect_email_sent(mailer_class, method_name)
    expect(mailer_class).to receive(method_name).and_call_original
  end

  def expect_no_email_sent(mailer_class, method_name)
    expect(mailer_class).not_to receive(method_name)
  end
end

RSpec.configure do |config|
  config.include SpecHelpers
end