class Tenant < ApplicationRecord
  # Associations
  has_many :users, dependent: :destroy
  has_many :subscriptions, dependent: :destroy

  # Validations
  validates :name, presence: true, length: { minimum: 2, maximum: 100 }
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9-]+\z/ }
  validates :status, inclusion: { in: %w[active inactive suspended] }

  # Callbacks
  before_validation :generate_slug, on: :create, if: -> { slug.blank? }
  before_validation :normalize_slug

  # Scopes
  scope :active, -> { where(status: 'active') }
  scope :inactive, -> { where(status: 'inactive') }
  scope :suspended, -> { where(status: 'suspended') }

  # Serialization
  serialize :settings, coder: JSON

  def active?
    status == 'active'
  end

  def inactive?
    status == 'inactive'
  end

  def suspended?
    status == 'suspended'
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

  private

  def generate_slug
    self.slug = name.parameterize if name.present?
  end

  def normalize_slug
    self.slug = slug.downcase.strip if slug.present?
  end
end
