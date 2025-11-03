require 'rails_helper'

RSpec.describe PaymentService do
  let(:tenant) { create(:tenant) }
  let(:plan) { create(:plan, price: 99.99) }
  let(:subscription) { create(:subscription, tenant: tenant, plan: plan) }
  let(:invoice) do
    inv = create(:invoice, :open, tenant: tenant, subscription: subscription)
    # Create a line item to set the total amount to 99.99
    create(:invoice_line_item, invoice: inv, description: 'Test item', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
    inv.save! # Save to trigger calculate_totals callback
    inv.reload # Reload to get calculated totals
  end
  let(:service) { PaymentService.new(tenant) }

  describe '#record_payment' do
    context 'when recording a manual payment' do
      it 'creates a payment record' do
        result = service.record_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'manual'
        )

        expect(result[:success]).to be true
        expect(result[:payment]).to be_persisted
        expect(result[:payment].invoice).to eq(invoice)
        expect(result[:payment].tenant).to eq(tenant)
      end

      it 'sets payment status to completed' do
        result = service.record_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'manual'
        )

        expect(result[:payment].status).to eq('completed')
      end

      it 'sets payment date to current time' do
        result = service.record_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'manual'
        )

        expect(result[:payment].payment_date).to be_within(1.second).of(Time.current)
      end

      it 'updates invoice status to paid' do
        result = service.record_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'manual'
        )

        expect(invoice.reload.status).to eq('paid')
      end

      it 'sets invoice paid_at timestamp' do
        result = service.record_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'manual'
        )

        expect(invoice.reload.paid_at).to be_within(1.second).of(Time.current)
      end

      it 'allows optional transaction_id' do
        result = service.record_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'bank_transfer',
          transaction_id: 'BT-123456'
        )

        expect(result[:payment].transaction_id).to eq('BT-123456')
      end

      it 'allows optional notes' do
        result = service.record_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'manual',
          notes: 'Payment received via check'
        )

        expect(result[:payment].notes).to eq('Payment received via check')
      end
    end

    context 'when payment amount does not match invoice total' do
      it 'allows partial payments' do
        result = service.record_payment(
          invoice: invoice,
          amount: 50.00,
          payment_method: 'manual'
        )

        expect(result[:success]).to be true
        expect(result[:payment].amount).to eq(50.00)
      end

      it 'does not mark invoice as paid for partial payment' do
        result = service.record_payment(
          invoice: invoice,
          amount: 50.00,
          payment_method: 'manual'
        )

        expect(invoice.reload.status).to eq('open')
      end

      it 'marks invoice as paid when total payments equal invoice total' do
        # First partial payment
        service.record_payment(
          invoice: invoice,
          amount: 50.00,
          payment_method: 'manual'
        )

        # Second payment to complete
        result = service.record_payment(
          invoice: invoice,
          amount: 49.99,
          payment_method: 'manual'
        )

        expect(invoice.reload.status).to eq('paid')
      end
    end

    context 'when invoice is already paid' do
      let(:invoice) { create(:invoice, :paid, tenant: tenant, total_amount: 99.99) }

      it 'returns error' do
        result = service.record_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'manual'
        )

        expect(result[:success]).to be false
        expect(result[:error]).to include('already paid')
      end
    end

    context 'when invoice is void' do
      let(:invoice) { create(:invoice, :void, tenant: tenant) }

      it 'returns error' do
        result = service.record_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'manual'
        )

        expect(result[:success]).to be false
        expect(result[:error]).to include('void')
      end
    end

    context 'when amount is invalid' do
      it 'returns error for zero amount' do
        result = service.record_payment(
          invoice: invoice,
          amount: 0,
          payment_method: 'manual'
        )

        expect(result[:success]).to be false
        expect(result[:error]).to be_present
      end

      it 'returns error for negative amount' do
        result = service.record_payment(
          invoice: invoice,
          amount: -50,
          payment_method: 'manual'
        )

        expect(result[:success]).to be false
        expect(result[:error]).to be_present
      end
    end
  end

  describe '#record_failed_payment' do
    context 'when payment attempt fails' do
      it 'creates a failed payment record' do
        result = service.record_failed_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'credit_card',
          reason: 'Card declined'
        )

        expect(result[:success]).to be true
        expect(result[:payment]).to be_persisted
        expect(result[:payment].status).to eq('failed')
      end

      it 'includes failure reason in notes' do
        result = service.record_failed_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'credit_card',
          reason: 'Insufficient funds'
        )

        expect(result[:payment].notes).to include('Insufficient funds')
      end

      it 'does not mark invoice as paid' do
        service.record_failed_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'credit_card',
          reason: 'Card declined'
        )

        expect(invoice.reload.status).to eq('open')
      end

      it 'allows tracking transaction_id for failed attempts' do
        result = service.record_failed_payment(
          invoice: invoice,
          amount: 99.99,
          payment_method: 'credit_card',
          transaction_id: 'FAIL-123',
          reason: 'Card declined'
        )

        expect(result[:payment].transaction_id).to eq('FAIL-123')
      end
    end
  end

  describe '#refund_payment' do
    let(:payment) { create(:payment, :completed, tenant: tenant, invoice: invoice, amount: 99.99) }

    context 'when refunding a completed payment' do
      it 'marks payment as refunded' do
        result = service.refund_payment(payment)

        expect(result[:success]).to be true
        expect(payment.reload.status).to eq('refunded')
      end

      it 'reverts invoice status to open' do
        invoice.update(status: 'paid', paid_at: Time.current)
        
        result = service.refund_payment(payment)

        expect(invoice.reload.status).to eq('open')
        expect(invoice.paid_at).to be_nil
      end

      it 'allows optional refund notes' do
        result = service.refund_payment(payment, reason: 'Customer requested refund')

        expect(payment.reload.notes).to include('Customer requested refund')
      end

      it 'handles partial refunds by creating negative payment' do
        result = service.refund_payment(payment, amount: 50.00)

        expect(result[:success]).to be true
        # Original payment should remain completed
        expect(payment.reload.status).to eq('completed')
        # New refund payment should be created
        refund_payment = Payment.last
        expect(refund_payment.amount).to eq(-50.00)
        expect(refund_payment.status).to eq('completed')
      end
    end

    context 'when payment is not completed' do
      let(:payment) { create(:payment, tenant: tenant, invoice: invoice, status: 'pending') }

      it 'returns error for pending payment' do
        result = service.refund_payment(payment)

        expect(result[:success]).to be false
        expect(result[:error]).to include('Cannot refund')
      end
    end

    context 'when payment is already refunded' do
      let(:payment) { create(:payment, :refunded, tenant: tenant, invoice: invoice) }

      it 'returns error' do
        result = service.refund_payment(payment)

        expect(result[:success]).to be false
        expect(result[:error]).to include('already refunded')
      end
    end
  end

  describe '#get_payment_status' do
    let(:payment) { create(:payment, :completed, tenant: tenant, invoice: invoice) }

    it 'returns payment details' do
      result = service.get_payment_status(payment)

      expect(result[:success]).to be true
      expect(result[:payment]).to eq(payment)
      expect(result[:status]).to eq('completed')
    end

    it 'includes invoice information' do
      result = service.get_payment_status(payment)

      expect(result[:invoice]).to eq(invoice)
    end
  end

  describe '#calculate_outstanding_balance' do
    context 'when invoice has no payments' do
      it 'returns full invoice amount' do
        balance = service.calculate_outstanding_balance(invoice)

        expect(balance).to eq(99.99)
      end
    end

    context 'when invoice has partial payment' do
      before do
        create(:payment, :completed, tenant: tenant, invoice: invoice, amount: 50.00)
      end

      it 'returns remaining balance' do
        balance = service.calculate_outstanding_balance(invoice)

        expect(balance).to eq(49.99)
      end
    end

    context 'when invoice is fully paid' do
      before do
        create(:payment, :completed, tenant: tenant, invoice: invoice, amount: 99.99)
      end

      it 'returns zero' do
        balance = service.calculate_outstanding_balance(invoice)

        expect(balance).to eq(0.0)
      end
    end

    context 'when invoice has overpayment' do
      before do
        create(:payment, :completed, tenant: tenant, invoice: invoice, amount: 150.00)
      end

      it 'returns negative balance' do
        balance = service.calculate_outstanding_balance(invoice)

        expect(balance).to eq(-50.01)
      end
    end

    context 'when invoice has refunds' do
      before do
        create(:payment, :completed, tenant: tenant, invoice: invoice, amount: 99.99)
        create(:payment, :refunded, tenant: tenant, invoice: invoice, amount: 30.00)
      end

      it 'accounts for refunded amounts' do
        balance = service.calculate_outstanding_balance(invoice)

        # Original payment 99.99, refund 30.00, so still overpaid by (99.99 - 99.99 invoice) = 0
        # But we need to handle this correctly in the service
        expect(balance).to eq(0.0)
      end
    end

    context 'when invoice has failed payments' do
      before do
        create(:payment, :failed, tenant: tenant, invoice: invoice, amount: 50.00)
      end

      it 'does not count failed payments' do
        balance = service.calculate_outstanding_balance(invoice)

        expect(balance).to eq(99.99)
      end
    end
  end

  describe 'tenant isolation' do
    let(:other_tenant) { create(:tenant) }
    let(:other_invoice) { create(:invoice, :open, tenant: other_tenant) }

    it 'does not allow payment for invoice from different tenant' do
      result = service.record_payment(
        invoice: other_invoice,
        amount: 99.99,
        payment_method: 'manual'
      )

      expect(result[:success]).to be false
      expect(result[:error]).to include('tenant')
    end

    it 'does not allow refund of payment from different tenant' do
      other_payment = create(:payment, :completed, tenant: other_tenant, invoice: other_invoice)
      
      result = service.refund_payment(other_payment)

      expect(result[:success]).to be false
      expect(result[:error]).to include('tenant')
    end
  end

  describe 'payment method validation' do
    it 'accepts valid payment methods' do
      %w[manual credit_card bank_transfer paypal stripe cash check].each do |method|
        test_invoice = create(:invoice, :open, tenant: tenant, subscription: subscription)
        create(:invoice_line_item, invoice: test_invoice, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        test_invoice.save!
        test_invoice.reload
        
        result = service.record_payment(
          invoice: test_invoice,
          amount: 99.99,
          payment_method: method
        )

        expect(result[:success]).to be true
      end
    end

    it 'rejects invalid payment methods' do
      result = service.record_payment(
        invoice: invoice,
        amount: 99.99,
        payment_method: 'invalid_method'
      )

      expect(result[:success]).to be false
      expect(result[:error]).to be_present
    end
  end
end
