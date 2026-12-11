describe RailsStateMachine::StateMachine do

  describe 'taking an event whose may_<event_name>? is overridden' do
    subject(:ticket) { Ticket.create!(state: 'closed') }

    let(:deprecator) { RailsStateMachine.deprecator }

    {
      '#<event_name>' => ->(ticket) { ticket.reopen },
      '#<event_name>!' => ->(ticket) { ticket.reopen! },
      'saving with <state_name>_event' => ->(ticket) { ticket.update(state_event: 'reopen') },
    }.each do |description, take_event|
      context "via #{description}" do
        it 'warns and still takes the event if the override returns false' do
          ticket.reopening_allowed = false
          expect(deprecator).to receive(:warn).with(/\ATicket#may_reopen\? returned false while taking the reopen event\./)

          take_event.call(ticket)

          expect(ticket.reload.state).to eq('open')
        end

        it 'does not warn if the override returns true' do
          ticket.reopening_allowed = true
          expect(deprecator).not_to receive(:warn)

          take_event.call(ticket)

          expect(ticket.reload.state).to eq('open')
        end
      end
    end

    it 'warns and still takes the event if the override raises an error' do
      allow(ticket).to receive(:may_reopen?).and_raise(NoMethodError)
      expect(deprecator).to receive(:warn).with(/\ATicket#may_reopen\? raised NoMethodError while taking the reopen event\./)

      expect(ticket.reopen).to eq(true)

      expect(ticket.reload.state).to eq('open')
    end

    it 'does not recurse endlessly if the override validates the record' do
      ticket.reopening_allowed = true
      ticket.define_singleton_method(:may_reopen?) { valid? && super() }
      expect(deprecator).not_to receive(:warn)

      expect(ticket.reopen).to eq(true)

      expect(ticket.reload.state).to eq('open')
    end

    it 'warns when the record is saved, not when it is only validated' do
      ticket.reopening_allowed = false
      ticket.state_event = 'reopen'
      allow(deprecator).to receive(:warn)

      expect(ticket.validate).to eq(true)
      expect(deprecator).not_to have_received(:warn)

      expect(ticket.save).to eq(true)
      expect(deprecator).to have_received(:warn).once
      expect(ticket.reload.state).to eq('open')
    end

    it 'does not warn if validation refuses the event, not even when the record is saved later' do
      ticket.update!(state: 'open')
      ticket.closing_forbidden = true
      expect(ticket).to receive(:may_close?).and_return(false)
      expect(deprecator).not_to receive(:warn)

      expect(ticket.close).to eq(false)
      expect(ticket.errors[:state_event]).to contain_exactly('is invalid')

      ticket.state_event = nil
      ticket.closing_forbidden = false
      expect(ticket.save).to eq(true)

      expect(ticket.reload.state).to eq('open')
    end

    it 'prints the warning to stderr by default' do
      ticket.reopening_allowed = false

      expect { ticket.reopen }.to output(/DEPRECATION WARNING: Ticket#may_reopen\? returned false/).to_stderr

      expect(ticket.reload.state).to eq('open')
    end

    it 'does not warn if the from: states do not allow the event' do
      ticket.update!(state: 'open')
      ticket.reopening_allowed = false
      expect(deprecator).not_to receive(:warn)

      expect(ticket.reopen).to eq(false)

      expect(ticket.errors[:state_event]).to contain_exactly('is invalid')
      expect(ticket.reload.state).to eq('open')
    end
  end

  it 'does not warn when taking an event whose may_<event_name>? is not overridden' do
    ticket = Ticket.create!
    expect(RailsStateMachine.deprecator).not_to receive(:warn)

    expect(ticket.close).to eq(true)

    expect(ticket.reload.state).to eq('closed')
  end

  it 'refuses the event if its before_validation block adds an error to <state_name>_event' do
    ticket = Ticket.create!
    ticket.closing_forbidden = true

    expect(ticket.close).to eq(false)

    expect(ticket.errors[:state_event]).to contain_exactly('is invalid')
    expect(ticket.state).to eq('open')
    expect(ticket.reload.state).to eq('open')
  end

end
