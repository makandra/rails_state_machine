module RailsStateMachine
  class StateManager
    attr_accessor :next_event, :state_before_state_event
    attr_reader :state_attribute

    def initialize(record, state_machine, state_attribute)
      @record = record
      @state_machine = state_machine
      @state_attribute = state_attribute
    end

    def state
      @record.public_send(@state_attribute)
    end

    def state_in_database
      @record.public_send(:"#{@state_attribute}_in_database").to_s
    end

    def state=(value)
      @record.public_send(:"#{@state_attribute}=", value)
    end

    def revert
      if @next_event
        self.state = @state_before_state_event
        self.state_event = @next_event.name
        @may_method_warning = nil
      end
    end

    def source_state
      if @record.new_record?
        state
      else
        state_in_database
      end
    end

    def state_event
      @record.public_send(:"#{@state_machine.state_attribute}_event")
    end

    def state_event=(value)
      @record.public_send(:"#{@state_machine.state_attribute}_event=", value)
    end

    def transition_allowed_for?(event_name)
      !!@state_machine.find_event(event_name)&.allowed_from?(state)
    end

    def transition_to(event_name)
      if transition_allowed_for?(event_name)
        # An override of may_<event>? that validates the record would otherwise take the event again, endlessly.
        self.state_event = nil
        # Must run before the state changes, or every `... && super` override would answer false.
        @may_method_warning = may_method_warning(event_name)
        self.state_before_state_event = source_state
        event = @state_machine.find_event(event_name)
        self.state = event.future_state_name(state).to_s
        @next_event = event

        true
      else
        false
      end
    end

    def warn_if_may_method_refused
      RailsStateMachine.deprecator.warn(@may_method_warning) if @may_method_warning
    end

    private

    # Without an override, may_<event>? repeats the from: check that has just passed,
    # so only an override can refuse here.
    def may_method_warning(event_name)
      may_method = "#{@record.class.name}#may_#{event_name}?"

      unless @record.public_send(:"may_#{event_name}?")
        "#{may_method} returned false while taking the #{event_name} event. " \
          "rails_state_machine 3.x ignores this and only checks the event's from: states. " \
          "Starting with rails_state_machine 4.0, the transition will be refused. " \
          "If the condition must hold, also check it in the event's before_validation block. " \
          "If the transition is wanted here, make #{may_method} return true."
      end
    rescue StandardError => e
      # Only the exception class: messages of older Rubies may contain the record's #inspect.
      "#{may_method} raised #{e.class} while taking the #{event_name} event. " \
        "rails_state_machine 3.x ignores this. " \
        "Starting with rails_state_machine 4.0, the error will no longer be rescued, so taking the event will fail. " \
        "Make #{may_method} work wherever the event is taken."
    end
  end
end
