class Plan < ApplicationRecord
  # Associations
  has_many :subscriptions, dependent: :restrict_with_error

  # Validations
  validates :name, presence: true, uniqueness: true, length: { minimum: 2, maximum: 100 }
  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :billing_interval, presence: true, inclusion: { in: %w[monthly yearly] }
  validates :user_limit, numericality: { greater_than: 0, only_integer: true }, allow_nil: true
  validates :storage_limit_gb, numericality: { greater_than: 0, only_integer: true }, allow_nil: true

  # Callbacks
  before_validation :set_defaults, on: :create

  # Scopes
  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  scope :monthly, -> { where(billing_interval: 'monthly') }
  scope :yearly, -> { where(billing_interval: 'yearly') }
  scope :ordered, -> { order(:sort_order, :price) }

  def monthly_price
    return price if billing_interval == 'monthly'
    (price / 12.0).round(2)
  end

  def yearly_price
    return price if billing_interval == 'yearly'
    (price * 12).round(2)
  end

  def free?
    price.zero?
  end

  def activate!
    update!(active: true)
  end

  def deactivate!
    update!(active: false)
  end

  def has_feature?(feature_key)
    features.is_a?(Hash) && features[feature_key].present?
  end

  def feature_value(feature_key)
    features.is_a?(Hash) ? features[feature_key] : nil
  end

  def allows_users?(count)
    user_limit.nil? || count <= user_limit
  end

  def allows_storage?(gb)
    storage_limit_gb.nil? || gb <= storage_limit_gb
  end

  private

  def set_defaults
    self.sort_order ||= 0
    self.features ||= {}
  end
end
