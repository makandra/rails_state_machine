require 'active_support'
require 'active_support/deprecation'
require 'rails_state_machine/version'
require 'rails_state_machine/state'
require 'rails_state_machine/event'
require 'rails_state_machine/callbacks'
require 'rails_state_machine/state_machine'
require 'rails_state_machine/state_manager'
require 'rails_state_machine/model'

module RailsStateMachine
  def self.deprecator
    @deprecator ||= ActiveSupport::Deprecation.new('4.0', 'rails_state_machine')
  end
end
