class Invoice < ApplicationRecord
  belongs_to :tenant
  belongs_to :subscription, optional: true
  has_many :line_items, class_name: 'InvoiceLineItem', dependent: :destroy
  has_many :payments, dependent: :restrict_with_error

  validates :invoice_number, presence: true, uniqueness: true
  validates :amount, :tax_amount, :total_amount, presence: true, numericality: true # Allow negative for credits
  validates :status, presence: true, inclusion: { in: %w[draft open paid void uncollectible] }
  
  before_validation :generate_invoice_number, on: :create
  before_save :calculate_totals

  scope :for_tenant, ->(tenant_id) { where(tenant_id: tenant_id) }
  scope :draft, -> { where(status: 'draft') }
  scope :open, -> { where(status: 'open') }
  scope :paid, -> { where(status: 'paid') }
  scope :overdue, -> { where(status: 'open').where('due_date < ?', Time.current) }
  scope :due_soon, ->(days = 7) { where(status: 'open').where('due_date BETWEEN ? AND ?', Time.current, days.days.from_now) }

  def finalize!
    return false unless draft?
    
    # Reload line items to ensure we have the latest data
    line_items.reload if persisted?
    calculate_totals
    self.status = 'open'
    self.due_date ||= 30.days.from_now
    save
  end

  def mark_paid!(paid_at: Time.current)
    return false unless open?
    
    self.status = 'paid'
    self.paid_at = paid_at
    save
  end

  def mark_void!
    return false if paid?
    
    self.status = 'void'
    save
  end

  def draft?
    status == 'draft'
  end

  def open?
    status == 'open'
  end

  def paid?
    status == 'paid'
  end

  def void?
    status == 'void'
  end

  def overdue?
    open? && due_date.present? && due_date < Time.current
  end

  private

  def generate_invoice_number
    return if invoice_number.present?
    
    # Generate format: INV-YYYYMMDD-XXXX
    date_part = Time.current.strftime('%Y%m%d')
    last_invoice = Invoice.where('invoice_number LIKE ?', "INV-#{date_part}-%").order(:invoice_number).last
    
    sequence = if last_invoice
                 last_invoice.invoice_number.split('-').last.to_i + 1
               else
                 1
               end
    
    self.invoice_number = "INV-#{date_part}-#{sequence.to_s.rjust(4, '0')}"
  end

  def calculate_totals
    # Reload association if persisted to get latest line items
    line_items.reload if persisted?
    
    self.amount = line_items.sum(&:amount).round(2)
    self.tax_amount = line_items.sum(&:tax_amount).round(2)
    self.total_amount = (amount + tax_amount).round(2)
  end
end
