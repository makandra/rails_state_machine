describe RailsStateMachine::StateMachine do

  describe 'updating an object' do
    subject(:parcel) { Parcel.create(weight: 1) }

    before do
      parcel.callbacks.clear
      allow(parcel).to receive(:set_state_from_state_event).and_wrap_original do |original_method, *args, &block|
        parcel.callbacks.push('before_validation set_state_from_state_event (state machine)')
        original_method.call(*args, &block)
      end
    end

    it 'runs all supported callbacks' do
      expect { parcel.pack! }.to change { parcel.callbacks }.from([]).to([
        'before_validation set_state_from_state_event (state machine)',
        'before_validation (model)',
        'before_validation for pack (state machine)',
        'before_save (model)',
        'before_save for pack (state machine)',
        'after_save (model)',
        'after_save for pack (state machine)',
        'after_commit for pack (state machine)',
        'after_commit (model)'
      ])
    end

    context 'when state change is made in an `after_safe` callback' do
      it 'changes the state correctly' do
        expect { parcel.pack_and_ship! }.to change { parcel.reload.state }.from('empty').to('shipped')
      end

      it 'runs the `after_commit` callbacks in the correct order' do
        expect { parcel.pack_and_ship! }.to change { parcel.callbacks }.from([]).to([
          'before_validation set_state_from_state_event (state machine)',
          'before_validation (model)',
          'before_save (model)',
          'after_save (model)',
          'after_save for pack_and_ship (state machine)',
          # "pack_and_ship" calls "ship" which saves the model again (and performs validations again)
          'before_validation set_state_from_state_event (state machine)',
          'before_validation (model)',
          'before_save (model)',
          'after_save (model)',
          'after_save for ship (state machine)',
          'after_commit for pack_and_ship (state machine)',
          'after_commit for ship (state machine)',
          'after_commit (model)'
        ])
      end

    end

    context 'when `after_save` transitions another state machine' do
      it 'changes the state correctly' do
        expect { parcel.payment_succeeds! }.to change { [parcel.reload.state, parcel.payment_state] }.from(['empty', 'pending']).to(['shipped', 'paid'])
      end

      it 'runs the all callbacks in the correct order' do
        parcel.payment_succeeds!
        expect(parcel.callbacks).to eq [
          'before_validation set_state_from_state_event (state machine)',
          'before_validation (model)',
          'before_save (model)',
          'before_save for payment_succeeds (state machine)',
          'after_save (model)',
          'after_save for payment_succeeds (state machine)',
          # transitions other machine
          'before_validation set_state_from_state_event (state machine)',
          'before_validation (model)',
          'before_save (model)',
          'after_save (model)',
          'after_save for pack_and_ship (state machine)',
          # transitions again
          'before_validation set_state_from_state_event (state machine)',
          'before_validation (model)',
          'before_save (model)',
          'after_save (model)',
          'after_save for ship (state machine)',
          'after_commit for payment_succeeds (state machine)',
          'after_commit for pack_and_ship (state machine)',
          'after_commit for ship (state machine)',
          'after_commit (model)'
        ]
      end
    end

  end

  describe 'saving again after validation refused an event' do
    subject(:parcel) { Parcel.create! }

    before do
      parcel.pack # refused: a filled parcel needs a weight
      parcel.callbacks.clear
    end

    it 'does not run the callbacks of the refused event when saving without it' do
      parcel.state_event = nil

      expect(parcel.save).to eq(true)

      expect(parcel.reload.state).to eq('empty')
      expect(parcel.callbacks.grep(/for pack \(/)).to eq([])
    end

    it 'runs the callbacks of the event once when saving with it again' do
      parcel.weight = 1

      expect(parcel.save).to eq(true)

      expect(parcel.reload.state).to eq('filled')
      expect(parcel.callbacks.grep(/for pack \(/)).to eq([
        'before_validation for pack (state machine)',
        'before_save for pack (state machine)',
        'after_save for pack (state machine)',
        'after_commit for pack (state machine)'
      ])
    end
  end

end
