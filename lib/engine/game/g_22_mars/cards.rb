# frozen_string_literal: true

module Engine
  module Game
    module G22Mars
      module Cards
        ASSIGNMENT_TOKENS = { 'PC' => '/icons/22Mars/paradise.svg' }.freeze
        REVOLT_COST = 20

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

        def card_bonus(corporation, stop)
          value = 0
          if stop.city?
            value += 10 if stop.hex.assigned?('PC')
            value += 10 if stop == @robot_factory&.city
            value += 10 * stop.tokens.count { |t| t&.type == :tourist } if @vip_evacuation
          end
          if labor_stop?(stop)
            card = company_by_id('LT')
            value += 10 if card&.owner == corporation && (card.activated? || @round.labor_transports)
          end
          value
        end

        def labor_stop?(stop)
          stop.tile&.name == 'AAP' || (stop.city? && (stop.hex.assigned?('PC') || stop == @robot_factory&.city))
        end

        def use_labor_transports!(corporation, routes)
          return unless @round.labor_transports
          return unless routes.any? { |r| r.visited_stops.any? { |stop| labor_stop?(stop) } }

          card = company_by_id('LT')
          card.revenue = 0
          @log << "#{corporation.name} activates #{card.name}"
        end

        def place_paradise!(card, hex)
          hex.assign!(card.id)
          @log << "#{card.owner.name} puts #{card.name} on #{hex.id}"
          card.close!
        end

        def place_factory!(card, city, extra)
          factory = Corporation.new(sym: card.id, name: card.name, logo: '22Mars/RF', tokens: [])
          @robot_factory = Token.new(factory, type: :robot)
          city.place_token(factory, @robot_factory, free: true, extra_slot: extra, check_tokenable: false)
          @log << "#{card.owner.name} puts #{card.name} #{extra ? 'under a colony' : 'in a slot'} on #{city.hex.id}"
          card.close!
          @graph.clear_graph_for_all
        end

        def remove_depot_train!(card, train)
          @depot.forget_train(train)
          @depot.forget_train(@depot.upcoming.find { |t| t.name == '4R' }) if train.name == '4'
          @log << "#{card.owner.name} uses #{card.name} to remove a #{train.name} train"
          card.close!
        end

        def move_colony!(card, token, city)
          @log << "#{card.name} moves the #{token.corporation.name} #{token.type} token from #{token.hex.id} to #{city.hex.id}"
          if token.type == :normal
            @relocated_corporation = token.corporation
            @vacated_home = token.city
          end
          token.remove!
          city.place_token(token.corporation, token, free: true, check_tokenable: false)
          card.close!
          @graph.clear_graph_for_all
        end

        def evacuate_vips!(card)
          @log << "#{card.owner.name} activates #{card.name}. Each tourist token is worth an extra 10c"
          @vip_evacuation = card
          card.close!
        end

        def show_map_legend?
          !!@vip_evacuation
        end

        def map_legend(*_args)
          [
            { style: { margin: '0.5rem 0', border: '1px solid' } },
            [{ text: @vip_evacuation.name }],
            [{ text: 'All trains earn +10c per tourist token' }],
          ]
        end

        def use_revolt_card!(card, token, flip: false)
          card.owner.spend(REVOLT_COST, @bank)
          @log << "#{card.owner.name} pays #{format_currency(REVOLT_COST)} for #{card.name}"
          case card.id
          when 'SFO'
            token.city.tokens.compact.select { |t| t.type == :revolt }.each { |t| remove_colony!(t) }
          when 'SR'
            if flip
              token.type = :convict
              token.status = nil
              @log << "#{token.corporation.name} restores a convict token on #{token.hex.id}"
              @graph.clear_graph_for_all
            else
              remove_colony!(token)
            end
          when 'TE'
            remove_colony!(token)
          end
          card.close!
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
