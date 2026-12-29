# frozen_string_literal: true

module DiscourseBrevoEvents
  class Event < ActiveRecord::Base
    self.table_name = "brevo_events"

    # Brevo's own names. Opens and clicks are left out on purpose.
    BOUNCES = %w[soft_bounce hard_bounce invalid_email blocked].freeze
    OPT_OUTS = %w[unsubscribed spam].freeze
    PROBLEMS = (BOUNCES + OPT_OUTS + %w[error]).freeze
    KEPT = (%w[request delivered deferred] + PROBLEMS).freeze

    belongs_to :user

    scope :problems, -> { where(event: PROBLEMS) }
  end
end

# == Schema Information
#
# Table name: brevo_events
#
#  id          :bigint           not null, primary key
#  email       :string(513)      not null
#  event       :string(50)       not null
#  occurred_at :datetime         not null
#  reason      :string(1000)
#  subject     :string(500)
#  created_at  :datetime         not null
#  message_id  :string(1000)     default(""), not null
#  user_id     :integer
#
# Indexes
#
#  idx_on_message_id_event_email_occurred_at_6d49ff9a79  (message_id,event,email,occurred_at) UNIQUE
#  index_brevo_events_on_occurred_at                     (occurred_at)
#  index_brevo_events_on_user_id                         (user_id)
#
