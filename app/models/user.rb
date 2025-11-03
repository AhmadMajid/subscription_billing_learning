class User < ApplicationRecord
  # Security
  has_secure_password
  validates :password, length: { minimum: 6 }, if: -> { new_record? || !password.nil? }

  # Associations
  belongs_to :tenant
  has_many :subscriptions, dependent: :destroy

  # Validations
  validates :email, presence: true, 
                    format: { with: URI::MailTo::EMAIL_REGEXP },
                    uniqueness: { scope: :tenant_id, case_sensitive: false }
  validates :first_name, length: { maximum: 50 }, allow_blank: true
  validates :last_name, length: { maximum: 50 }, allow_blank: true
  validates :role, inclusion: { in: %w[user admin owner] }
  validates :status, inclusion: { in: %w[active inactive suspended] }
  validates :tenant_id, presence: true

  # Callbacks
  before_validation :normalize_email
  before_validation :set_default_role, on: :create
  after_create :log_creation

  # Scopes
  scope :active, -> { where(status: 'active') }
  scope :inactive, -> { where(status: 'inactive') }
  scope :suspended, -> { where(status: 'suspended') }
  scope :admins, -> { where(role: 'admin') }
  scope :owners, -> { where(role: 'owner') }
  scope :for_tenant, ->(tenant_id) { where(tenant_id: tenant_id) }

  # Serialization
  serialize :preferences, coder: JSON

  def full_name
    [first_name, last_name].compact.join(' ').presence || email
  end

  def active?
    status == 'active'
  end

  def inactive?
    status == 'inactive'
  end

  def suspended?
    status == 'suspended'
  end

  def admin?
    role == 'admin' || role == 'owner'
  end

  def owner?
    role == 'owner'
  end

  def activate!
    update!(status: 'active')
  end

  def deactivate!
    update!(status: 'inactive')
  end

  def suspend!
    update!(status: 'suspended')
  end

  def update_last_login!
    update_column(:last_login_at, Time.current)
  end

  private

  def normalize_email
    self.email = email.downcase.strip if email.present?
  end

  def set_default_role
    self.role ||= 'user'
  end

  def log_creation
    Rails.logger.info("User created: #{email} for tenant #{tenant_id}")
  end
end
