class CrisisLine < ApplicationRecord
  scope :active, -> { where(active: true).order(:position) }

  validates :name, :phone, presence: true

  def tel_href
    "tel:" + phone.gsub(/[^\d+]/, "")
  end
end
