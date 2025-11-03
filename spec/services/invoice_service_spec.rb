require 'rails_helper'

RSpec.describe InvoiceService do
  let(:tenant) { create(:tenant) }
  let(:user) { create(:user, tenant: tenant) }
  let(:plan) { create(:plan, name: 'Pro Plan', price: 99.99, billing_interval: 'monthly') }
  let(:subscription) { create(:subscription, tenant: tenant, plan: plan, status: 'active') }
  let(:service) { InvoiceService.new(tenant) }

  describe '#create_invoice_for_subscription' do
    context 'when creating invoice for a subscription' do
      it 'creates an invoice with correct subscription reference' do
        result = service.create_invoice_for_subscription(subscription)

        expect(result[:success]).to be true
        expect(result[:invoice]).to be_persisted
        expect(result[:invoice].subscription).to eq(subscription)
        expect(result[:invoice].tenant).to eq(tenant)
      end

      it 'creates invoice with line items for the subscription plan' do
        result = service.create_invoice_for_subscription(subscription)

        invoice = result[:invoice]
        expect(invoice.line_items.count).to eq(1)
        
        line_item = invoice.line_items.first
        expect(line_item.description).to include('Pro Plan')
        expect(line_item.unit_price).to eq(plan.price)
        expect(line_item.quantity).to eq(1.0)
      end

      it 'calculates amounts correctly with default tax rate' do
        result = service.create_invoice_for_subscription(subscription, tax_rate: 10.0)

        invoice = result[:invoice]
        expect(invoice.amount).to eq(99.99)
        expect(invoice.tax_amount).to eq(10.00) # 10% of 99.99 = 9.999, rounds to 10.00
        expect(invoice.total_amount).to eq(109.99)
      end

      it 'calculates amounts correctly with no tax' do
        result = service.create_invoice_for_subscription(subscription)

        invoice = result[:invoice]
        expect(invoice.amount).to eq(99.99)
        expect(invoice.tax_amount).to eq(0.0)
        expect(invoice.total_amount).to eq(99.99)
      end

      it 'sets due date based on subscription billing interval' do
        result = service.create_invoice_for_subscription(subscription)

        invoice = result[:invoice]
        expect(invoice.due_date).to be_within(1.minute).of(30.days.from_now)
      end

      it 'generates unique invoice number' do
        result1 = service.create_invoice_for_subscription(subscription)
        result2 = service.create_invoice_for_subscription(subscription)

        expect(result1[:invoice].invoice_number).not_to eq(result2[:invoice].invoice_number)
      end

      it 'creates invoice in draft status by default' do
        result = service.create_invoice_for_subscription(subscription)

        expect(result[:invoice].status).to eq('draft')
      end
    end

    context 'when subscription has trial period remaining' do
      let(:subscription) { create(:subscription, tenant: tenant, plan: plan, status: 'trial', trial_ends_at: 7.days.from_now) }

      it 'does not create invoice during trial' do
        result = service.create_invoice_for_subscription(subscription)

        expect(result[:success]).to be false
        expect(result[:error]).to include('trial')
      end
    end

    context 'when subscription is not active or trial' do
      let(:subscription) { create(:subscription, tenant: tenant, plan: plan, status: 'canceled') }

      it 'returns error for canceled subscription' do
        result = service.create_invoice_for_subscription(subscription)

        expect(result[:success]).to be false
        expect(result[:error]).to be_present
      end
    end
  end

  describe '#create_proration_invoice' do
    let(:old_plan) { create(:plan, name: 'Basic', price: 49.99) }
    let(:new_plan) { create(:plan, name: 'Pro', price: 99.99) }
    let(:subscription) { create(:subscription, tenant: tenant, plan: old_plan, status: 'active', current_period_start: 15.days.ago, current_period_end: 15.days.from_now) }

    context 'when upgrading plan mid-cycle' do
      it 'creates proration invoice for upgrade' do
        result = service.create_proration_invoice(
          subscription: subscription,
          old_plan: old_plan,
          new_plan: new_plan,
          change_date: Time.current
        )

        puts "Result: #{result.inspect}" if result[:success] == false
        expect(result[:success]).to be true
        expect(result[:invoice]).to be_persisted
      end

      it 'calculates prorated credit for unused time on old plan' do
        result = service.create_proration_invoice(
          subscription: subscription,
          old_plan: old_plan,
          new_plan: new_plan,
          change_date: Time.current
        )

        invoice = result[:invoice]
        credit_line = invoice.line_items.find { |li| li.description.include?('Credit') }
        expect(credit_line).to be_present
        expect(credit_line.amount).to be < 0 # Negative amount for credit
      end

      it 'calculates prorated charge for remaining time on new plan' do
        result = service.create_proration_invoice(
          subscription: subscription,
          old_plan: old_plan,
          new_plan: new_plan,
          change_date: Time.current
        )

        invoice = result[:invoice]
        charge_line = invoice.line_items.find { |li| li.description.include?(new_plan.name) }
        expect(charge_line).to be_present
        expect(charge_line.amount).to be > 0
      end

      it 'calculates net amount correctly' do
        result = service.create_proration_invoice(
          subscription: subscription,
          old_plan: old_plan,
          new_plan: new_plan,
          change_date: Time.current
        )

        invoice = result[:invoice]
        # Net should be positive for upgrade (charge more than credit)
        expect(invoice.total_amount).to be > 0
      end
    end

    context 'when downgrading plan mid-cycle' do
      it 'creates proration invoice for downgrade' do
        result = service.create_proration_invoice(
          subscription: subscription,
          old_plan: new_plan,
          new_plan: old_plan,
          change_date: Time.current
        )

        expect(result[:success]).to be true
      end

      it 'creates credit for downgrade to be applied to next invoice' do
        result = service.create_proration_invoice(
          subscription: subscription,
          old_plan: new_plan,
          new_plan: old_plan,
          change_date: Time.current
        )

        invoice = result[:invoice]
        # Net should be negative for downgrade (credit more than charge)
        expect(invoice.total_amount).to be < 0
      end
    end

    context 'when changing at end of billing period' do
      it 'returns zero proration amount' do
        result = service.create_proration_invoice(
          subscription: subscription,
          old_plan: old_plan,
          new_plan: new_plan,
          change_date: subscription.current_period_end
        )

        expect(result[:success]).to be true
        expect(result[:invoice].total_amount).to be_within(0.01).of(0)
      end
    end
  end

  describe '#finalize_invoice' do
    let(:invoice) { create(:invoice, tenant: tenant, status: 'draft') }

    before do
      create(:invoice_line_item, invoice: invoice, unit_price: 99.99, quantity: 1)
    end

    context 'when invoice is in draft status' do
      it 'changes status to open' do
        result = service.finalize_invoice(invoice)

        expect(result[:success]).to be true
        expect(invoice.reload.status).to eq('open')
      end

      it 'recalculates totals from line items' do
        result = service.finalize_invoice(invoice)

        invoice.reload
        expect(invoice.amount).to eq(99.99)
        expect(invoice.total_amount).to be > 0
      end

      it 'sets due date if not already set' do
        invoice.update(due_date: nil)
        
        result = service.finalize_invoice(invoice)

        expect(invoice.reload.due_date).to be_present
      end

      it 'does not change due date if already set' do
        custom_due_date = 15.days.from_now
        invoice.update(due_date: custom_due_date)
        
        result = service.finalize_invoice(invoice)

        expect(invoice.reload.due_date).to be_within(1.second).of(custom_due_date)
      end
    end

    context 'when invoice is already finalized' do
      let(:invoice) { create(:invoice, tenant: tenant, status: 'open') }

      it 'returns error' do
        result = service.finalize_invoice(invoice)

        expect(result[:success]).to be false
        expect(result[:error]).to include('already')
      end
    end

    context 'when invoice is paid' do
      let(:invoice) { create(:invoice, :paid, tenant: tenant) }

      it 'returns error' do
        result = service.finalize_invoice(invoice)

        expect(result[:success]).to be false
      end
    end
  end

  describe '#void_invoice' do
    let(:invoice) { create(:invoice, tenant: tenant, status: 'open') }

    context 'when invoice can be voided' do
      it 'marks invoice as void' do
        result = service.void_invoice(invoice)

        expect(result[:success]).to be true
        expect(invoice.reload.status).to eq('void')
      end
    end

    context 'when invoice is already paid' do
      let(:invoice) { create(:invoice, :paid, tenant: tenant) }

      it 'returns error' do
        result = service.void_invoice(invoice)

        expect(result[:success]).to be false
        expect(result[:error]).to include('paid')
      end
    end
  end

  describe '#calculate_proration' do
    let(:plan_price) { 100.0 }
    let(:period_start) { 30.days.ago }
    let(:period_end) { Time.current }
    let(:proration_date) { 15.days.ago }

    it 'calculates prorated amount for partial period' do
      amount = service.send(:calculate_proration, plan_price, period_start, period_end, proration_date)

      # 15 days remaining out of 30 days = 50% of price
      expect(amount).to be_within(1.0).of(50.0)
    end

    it 'returns full amount when proration date is at period start' do
      amount = service.send(:calculate_proration, plan_price, period_start, period_end, period_start)

      expect(amount).to be_within(0.01).of(100.0)
    end

    it 'returns zero when proration date is at period end' do
      amount = service.send(:calculate_proration, plan_price, period_start, period_end, period_end)

      expect(amount).to be_within(0.01).of(0.0)
    end

    it 'handles edge case of very short period' do
      short_start = 1.day.ago
      short_end = Time.current
      short_date = 12.hours.ago

      amount = service.send(:calculate_proration, plan_price, short_start, short_end, short_date)

      expect(amount).to be >= 0
      expect(amount).to be <= plan_price
    end
  end

  describe 'tenant isolation' do
    let(:other_tenant) { create(:tenant) }
    let(:other_subscription) { create(:subscription, tenant: other_tenant, plan: plan) }

    it 'does not create invoice for subscription from different tenant' do
      result = service.create_invoice_for_subscription(other_subscription)

      expect(result[:success]).to be false
      expect(result[:error]).to include('tenant')
    end

    it 'does not finalize invoice from different tenant' do
      other_invoice = create(:invoice, tenant: other_tenant, status: 'draft')
      
      result = service.finalize_invoice(other_invoice)

      expect(result[:success]).to be false
      expect(result[:error]).to include('tenant')
    end
  end
end
