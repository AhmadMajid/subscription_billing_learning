class Payment < ApplicationRecord
  belongs_to :tenant
  belongs_to :invoice

  validates :amount, presence: true, numericality: true # Allow negative for refunds
  validates :payment_method, presence: true, inclusion: { in: %w[manual credit_card bank_transfer paypal stripe cash check] }
  validates :status, presence: true, inclusion: { in: %w[pending completed failed refunded canceled] }
  
  before_validation :set_payment_date, on: :create

  scope :for_tenant, ->(tenant_id) { where(tenant_id: tenant_id) }
  scope :pending, -> { where(status: 'pending') }
  scope :completed, -> { where(status: 'completed') }
  scope :failed, -> { where(status: 'failed') }
  scope :refunded, -> { where(status: 'refunded') }

  def complete!
    return false unless pending?
    
    self.status = 'completed'
    self.payment_date = Time.current
    save
  end

  def fail!(reason: nil)
    return false unless pending?
    
    self.status = 'failed'
    self.notes = [notes, reason].compact.join("\n")
    save
  end

  def refund!
    return false unless completed?
    
    self.status = 'refunded'
    save
  end

  def pending?
    status == 'pending'
  end

  def completed?
    status == 'completed'
  end

  def failed?
    status == 'failed'
  end

  def refunded?
    status == 'refunded'
  end

  private

  def set_payment_date
    self.payment_date ||= Time.current if status == 'completed'
  end
end
