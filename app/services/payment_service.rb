class PaymentService
  attr_reader :tenant

  def initialize(tenant)
    @tenant = tenant
  end

  # Record a payment for an invoice
  def record_payment(invoice:, amount:, payment_method:, transaction_id: nil, notes: nil)
    # Validate tenant ownership
    unless invoice.tenant_id == tenant.id
      return error_response('Invoice does not belong to this tenant')
    end

    # Validate invoice status
    if invoice.paid?
      return error_response('Invoice is already paid')
    end

    if invoice.void?
      return error_response('Cannot record payment for void invoice')
    end

    # Validate amount (must be positive for regular payments)
    if amount <= 0
      return error_response('Payment amount must be greater than zero')
    end

    # Create and complete payment
    payment = Payment.new(
      tenant: tenant,
      invoice: invoice,
      amount: amount,
      payment_method: payment_method,
      transaction_id: transaction_id,
      notes: notes,
      status: 'pending'
    )

    unless payment.valid?
      return error_response(payment.errors.full_messages.join(', '))
    end

    # Mark payment as completed
    payment.complete!

    # Check if invoice is now fully paid
    update_invoice_status(invoice)

    success_response(payment: payment)
  rescue => e
    error_response(e.message)
  end

  # Record a failed payment attempt
  def record_failed_payment(invoice:, amount:, payment_method:, transaction_id: nil, reason:)
    # Validate tenant ownership
    unless invoice.tenant_id == tenant.id
      return error_response('Invoice does not belong to this tenant')
    end

    # Create failed payment
    payment = Payment.create!(
      tenant: tenant,
      invoice: invoice,
      amount: amount,
      payment_method: payment_method,
      transaction_id: transaction_id,
      status: 'pending'
    )

    # Mark as failed with reason
    payment.fail!(reason: reason)

    success_response(payment: payment)
  rescue => e
    error_response(e.message)
  end

  # Refund a payment
  def refund_payment(payment, amount: nil, reason: nil)
    # Validate tenant ownership
    unless payment.tenant_id == tenant.id
      return error_response('Payment does not belong to this tenant')
    end

    # Check if payment can be refunded
    if payment.refunded?
      return error_response('Payment is already refunded')
    end

    unless payment.completed?
      return error_response('Cannot refund payment that is not completed')
    end

    invoice = payment.invoice

    # Handle partial refund
    if amount.present? && amount < payment.amount
      # Create a negative payment for partial refund
      refund = Payment.create!(
        tenant: tenant,
        invoice: invoice,
        amount: -amount,
        payment_method: payment.payment_method,
        notes: "Partial refund of payment ##{payment.id}#{reason.present? ? ": #{reason}" : ''}",
        status: 'pending'
      )
      refund.complete!

      # Update invoice status
      update_invoice_status(invoice)

      return success_response(payment: refund)
    end

    # Full refund
    payment.refund!
    
    # Add refund reason to notes if provided
    if reason.present?
      current_notes = payment.notes || ''
      payment.update!(notes: "#{current_notes}\nRefund reason: #{reason}")
    end

    # Revert invoice status if it was paid
    if invoice.paid?
      invoice.update!(status: 'open', paid_at: nil)
    end

    success_response(payment: payment)
  rescue => e
    error_response(e.message)
  end

  # Get payment status with details
  def get_payment_status(payment)
    success_response(
      payment: payment,
      status: payment.status,
      invoice: payment.invoice
    )
  end

  # Calculate outstanding balance for an invoice
  def calculate_outstanding_balance(invoice)
    # Reload to get latest payments
    invoice = invoice.reload if invoice.persisted?
    
    total_payments = invoice.payments
                           .where(status: 'completed')
                           .sum(:amount)
    
    invoice.total_amount - total_payments
  end

  private

  def update_invoice_status(invoice)
    outstanding = calculate_outstanding_balance(invoice)
    
    if outstanding <= 0.01 # Allow small rounding differences
      invoice.update!(status: 'paid', paid_at: Time.current)
    elsif invoice.paid? && outstanding > 0.01
      # If there's an outstanding balance and invoice was marked as paid, revert to open
      invoice.update!(status: 'open', paid_at: nil)
    end
  end

  def success_response(data = {})
    { success: true }.merge(data)
  end

  def error_response(message)
    { success: false, error: message }
  end
end
