# frozen_string_literal: true

module Engine
  module Game
    module G22Mars
      module Cards
        # Shuffle in rulebook order (§13) so a saved seed reproduces the same deal.
        PERMIT_ORDER = %w[MAA MAG AAP LT PC RF GD IP TA PH].freeze

        attr_reader :opening_permits

        def setup_cards
          revolts, permits = @companies.partition(&:revolt?)
          permits.reject! { |card| card.mining? && !mining_areas.key?(card.id) }
          permits.sort_by! { |card| self.class::PERMIT_ORDER.index(card.id) }
          permits = permits.sort_by { rand }
          @opening_permits = permits.shift(@players.size)
          mines, others = permits.partition(&:mining?)
          remaining = revolts + mines
          remaining.concat(others.take(@corporations.size - remaining.size))
          @companies = @opening_permits + remaining
          remaining.sort_by { rand }.zip(@corporations).each { |card, corp| assign_card!(card, corp) }
        end

        def take_charter_card!(corporation)
          card = corporation.companies.first
          assign_card!(card, corporation.owner) if card
        end

        def assign_card!(card, owner)
          card.owner&.companies&.delete(card)
          owner.companies << card
          card.owner = owner
          @log << "#{owner.name} receives #{card.name}"
          @graph.clear_graph_for_all if card.mining?
        end

        def companies_to_payout(ignore: [])
          super.select { |card| card.owned_by_player? || card.owner.floated? }
        end

        def revolt_cards!
          @companies.each do |card|
            next if card.closed? || card.revolt?
            next if card.mining? && card.owned_by_corporation? && card.owner.floated?
            next if card.id == 'PH' && card.activated?

            card.close!
          end
          @graph.clear_graph_for_all
        end

        def company_status_str(company)
          return 'Available after revolt' if company.revolt? && !revolt_happened?
          return unless company.activated?
          return "Attached to #{@hyperdrive.id}" if company.id == 'PH' && @hyperdrive

          'Activated'
        end

        def attach_hyperdrive!(card, train)
          assign_card!(card, train.owner)
          @hyperdrive = train
          card.revenue = 0
          @log << "#{card.name} is attached to #{train.id}"
        end

        def hyperdrive?(train)
          @hyperdrive == train
        end

        def buy_train(operator, train, price = nil)
          super
          assign_card!(company_by_id('PH'), operator) if hyperdrive?(train)
        end

        def rust(train)
          if hyperdrive?(train)
            company_by_id('PH').close!
            @hyperdrive = nil
          end
          super
        end

        def place_factory!(card, city, extra)
          factory = Corporation.new(sym: card.id, name: card.name, logo: '22Mars/RF', tokens: [])
          @robot_factory = Token.new(factory, type: :robot)
          city.place_token(factory, @robot_factory, free: true, extra_slot: extra, check_tokenable: false)
          @log << "#{card.owner.name} puts #{card.name} #{extra ? 'under a colony' : 'in a slot'} on #{city.hex.id}"
          card.close!
          @graph.clear_graph_for_all
        end

        def remove_colony!(token)
          @log << "Removed #{token.corporation.name} #{token.type} token from #{token.hex.id}"
          token.destroy!
          @graph.clear_graph_for_all
        end
      end
    end
  end
end
