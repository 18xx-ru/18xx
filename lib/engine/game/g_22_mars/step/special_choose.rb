# frozen_string_literal: true

require_relative '../../../step/special_choose'

module Engine
  module Game
    module G22Mars
      module Step
        class SpecialChoose < Engine::Step::SpecialChoose
          def round_state
            { labor_transports: false }
          end

          def setup
            @round.labor_transports = false
            @moving = nil
            @evacuations = 0
          end

          def actions(entity)
            return entity == current_entity ? %w[choose pass] : [] if blocks?
            return [] if !entity.company? || choices_ability(entity).empty?

            super
          end

          def blocks?
            !!@moving || @evacuations.positive?
          end

          def description
            @moving ? 'Government Decision' : 'Tourist Evacuation'
          end

          def pass_description
            @moving ? 'Cancel move' : 'Finish evacuation'
          end

          def choice_name
            @moving ? "Move #{@moving.corporation.name} colony to" : "Remove up to #{@evacuations} more tourists"
          end

          def choices
            return tourist_choices unless @moving

            destinations(@moving).to_h { |city| [city.id, location(city)] }
          end

          def process_choose(action)
            raise GameError, 'Invalid colony' unless choices.key?(action.choice)

            if @moving
              @game.move_colony!(@game.company_by_id('GD'), @moving, @game.city_by_id(action.choice))
              @moving = nil
            else
              @game.remove_colony!(colony(action.choice))
              @evacuations -= 1
              @evacuations = 0 if tourist_choices.empty?
            end
          end

          def process_pass(_action)
            @moving = nil
            @evacuations = 0
          end

          def choices_ability(card)
            return {} if !current_entity || !card.owner || card.closed? || card.activated?
            return {} unless [current_entity, current_entity.owner].include?(card.owner)

            return hyperdrive_choices if card.id == 'PH'

            options = card.owned_by_player? ? assignment_choices : {}
            options.merge!(activation_choices(card))
          end

          def process_choose_ability(action)
            card = action.entity
            choice = action.choice
            raise GameError, "Invalid choice for #{card.name}" unless choices_ability(card).key?(choice)

            target, mode = choice.split
            if target == 'assign'
              @game.assign_card!(card, @game.corporation_by_id(mode))
              return
            end

            case card.id
            when 'TA'
              @game.remove_depot_train!(card, @game.train_by_id(target))
            when 'PH'
              @game.attach_hyperdrive!(card, @game.train_by_id(target))
            when 'PC'
              @game.place_paradise!(card, @game.hex_by_id(target))
            when 'RF'
              @game.place_factory!(card, @game.city_by_id(target), mode == 'under')
            when 'GD'
              @moving = colony(target)
            when 'LT'
              @round.labor_transports = !@round.labor_transports
              @log << "#{current_entity.name} #{@round.labor_transports ? 'selects' : 'cancels'} #{card.name}"
            when 'VEP'
              @game.evacuate_vips!(card)
            when 'TE', 'SR', 'SFO'
              @game.use_revolt_card!(card, colony(target), flip: mode == 'flip')
              @evacuations = 2 if card.id == 'TE' && !tourist_choices.empty?
            end
          end

          private

          def activation_choices(card)
            return revolt_choices(card) if card.revolt?

            case card.id
            when 'TA'
              @game.depot.upcoming.select { |t| %w[2 3 4 5].include?(t.name) }.uniq(&:name)
                .to_h { |t| [t.id, "Remove a #{t.name} train"] }
            when 'PC'
              colony_hexes.reject { |h| industrial?(h) }.to_h { |h| [h.id, "Place in #{h.id}"] }
            when 'RF'
              factory_choices
            when 'GD'
              @round.step_passed?(Engine::Step::Dividend) ? government_choices : {}
            when 'LT'
              return {} if card.owner != current_entity || !@round.step_passed?(Track)
              return {} if @round.step_passed?(Engine::Step::Route)

              { 'labor' => @round.labor_transports ? 'Cancel Labor Transports' : 'Use Labor Transports on matching stops' }
            else
              {}
            end
          end

          def controlled_corporations
            @game.corporations.select { |corp| corp.owner == current_entity.owner && !corp.closed? }
          end

          def assignment_choices
            controlled_corporations.to_h { |corp| ["assign #{corp.id}", "Assign to #{corp.name}"] }
          end

          def hyperdrive_choices
            current_entity.trains.to_h do |train|
              [train.id, "Attach to #{train.owner.name} train #{train.id}"]
            end
          end

          def colony_hexes
            @game.hexes.reject { |hex| hex.tile.cities.empty? }
          end

          def industrial?(hex)
            hex.tile.cities.any? { |city| city.tokens.any? { |t| %i[miner convict].include?(t&.type) } }
          end

          def location(city)
            return city.hex.id if city.tile.cities.one?

            "#{city.hex.id} cluster #{city.tile.cities.index(city) + 1}"
          end

          def factory_choices
            choices = {}
            colony_hexes.select { |h| industrial?(h) }.each do |hex|
              hex.tile.cities.each do |city|
                choices["#{city.id} under"] = "Under a token in #{location(city)}" if city.tokened?
                choices["#{city.id} slot"] = "Open slot in #{location(city)}" if city.available_slots.positive?
              end
            end
            choices
          end

          def colony(id)
            hex, city, slot = id.split(':')
            @game.hex_by_id(hex).tile.cities[city.to_i].tokens[slot.to_i]
          end

          def colonies
            colony_hexes.each_with_object({}) do |hex, colonies|
              hex.tile.cities.each_with_index do |city, index|
                city.tokens.each_with_index do |token, slot|
                  colonies["#{hex.id}:#{index}:#{slot}"] = token if token && token.type != :robot
                end
              end
            end
          end

          def destinations(token)
            colony_hexes.flat_map do |hex|
              hex.tile.cities.select { |city| city != token.city && @game.colony_allowed?(token, city) }
            end
          end

          def government_choices
            colonies.each_with_object({}) do |(id, t), options|
              next if t.type == :tourist || current_entity.owner.percent_of(t.corporation).zero? || destinations(t).empty?

              options[id] = "Move #{t.corporation.name} #{t.type} from #{location(t.city)}"
            end
          end

          def tourist_choices
            colonies.select { |_, t| t.type == :tourist }.transform_values do |t|
              "Remove #{t.corporation.name} at #{location(t.city)}"
            end
          end

          def revolt_choices(card)
            return {} if !@game.revolt_happened? || @round.step_passed?(RevoltCards)
            return { 'activate' => 'Activate VIP Evacuation Plan' } if card.id == 'VEP'
            return {} if card.owner.cash < Cards::REVOLT_COST
            return tourist_choices if card.id == 'TE'

            options = {}
            seen = []
            colonies.each do |id, token|
              next unless token.type == :revolt

              city = token.city
              if card.id == 'SR'
                options["#{id} flip"] = "Flip #{token.corporation.name} at #{location(city)}"
                options["#{id} remove"] = "Remove #{token.corporation.name} at #{location(city)}"
              elsif !seen.include?(city)
                options[id] = "Remove all revolt tokens at #{location(city)}"
                seen << city
              end
            end
            options
          end
        end
      end
    end
  end
end
