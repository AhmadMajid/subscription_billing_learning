class Subscription < ApplicationRecord
  # Associations
  belongs_to :tenant
  belongs_to :plan
  belongs_to :user

  # Validations
  validates :tenant_id, presence: true
  validates :plan_id, presence: true
  validates :user_id, presence: true
  validates :status, inclusion: { in: %w[active canceled suspended expired trial] }
  validates :current_period_start, presence: true
  validates :current_period_end, presence: true
  validate :period_end_after_start
  validate :one_active_subscription_per_tenant

  # Callbacks
  before_validation :set_initial_period, on: :create, if: -> { current_period_start.blank? }
  before_validation :set_status, on: :create, if: -> { status.blank? }

  # Scopes
  scope :active, -> { where(status: 'active') }
  scope :canceled, -> { where(status: 'canceled') }
  scope :suspended, -> { where(status: 'suspended') }
  scope :expired, -> { where(status: 'expired') }
  scope :trial, -> { where(status: 'trial') }
  scope :for_tenant, ->(tenant_id) { where(tenant_id: tenant_id) }
  scope :expiring_soon, ->(days = 7) { where('current_period_end <= ?', days.days.from_now) }

  def active?
    status == 'active'
  end

  def canceled?
    status == 'canceled'
  end

  def suspended?
    status == 'suspended'
  end

  def expired?
    status == 'expired'
  end

  def trial?
    status == 'trial'
  end

  def activate!
    update!(status: 'active')
  end

  def cancel!
    update!(status: 'canceled', canceled_at: Time.current)
  end

  def suspend!
    update!(status: 'suspended')
  end

  def expire!
    update!(status: 'expired')
  end

  def renew!(new_period_end = nil)
    new_start = current_period_end
    new_end = new_period_end || calculate_next_period_end(new_start)
    
    update!(
      current_period_start: new_start,
      current_period_end: new_end,
      status: 'active'
    )
  end

  def change_plan!(new_plan)
    update!(plan: new_plan)
  end

  def days_remaining
    return 0 if expired? || canceled?
    ((current_period_end - Time.current) / 1.day).ceil
  end

  def expired_period?
    current_period_end < Time.current
  end

  private

  def set_initial_period
    self.current_period_start = Time.current
    self.current_period_end = calculate_next_period_end(current_period_start)
  end

  def set_status
    self.status = 'trial'
  end

  def calculate_next_period_end(start_date)
    case plan&.billing_interval
    when 'monthly'
      start_date + 1.month
    when 'yearly'
      start_date + 1.year
    else
      start_date + 1.month # default
    end
  end

  def period_end_after_start
    return unless current_period_start && current_period_end
    
    if current_period_end <= current_period_start
      errors.add(:current_period_end, 'must be after period start')
    end
  end

  def one_active_subscription_per_tenant
    return unless tenant_id && active?
    
    existing = Subscription.where(tenant_id: tenant_id, status: 'active')
                          .where.not(id: id)
    
    if existing.exists?
      errors.add(:base, 'Tenant already has an active subscription')
    end
  end
end
