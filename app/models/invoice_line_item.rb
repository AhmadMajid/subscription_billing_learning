class InvoiceLineItem < ApplicationRecord
  belongs_to :invoice

  validates :description, presence: true
  validates :quantity, :unit_price, :tax_rate, :tax_amount, :total, 
            presence: true, numericality: true
  validates :amount, presence: true, numericality: true # Allow negative for credits

  before_validation :calculate_amounts

  private

  def calculate_amounts
    self.amount = ((quantity || 0) * (unit_price || 0)).round(2)
    self.tax_amount = (amount * ((tax_rate || 0) / 100.0)).round(2)
    self.total = (amount + tax_amount).round(2)
  end
end
