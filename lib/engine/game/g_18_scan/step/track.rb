# frozen_string_literal: true

require_relative '../../../step/track'

module Engine
  module Game
    module G18Scan
      module Step
        class Track < Engine::Step::Track
          def setup
            super
            @sjs = false
          end

          def actions(entity)
            result = super
            return result if result.empty? || @sjs || !@game.company_by_id('SJS').owned_by_player?

            hex = @game.hex_by_id(@game.class::COPENHAGEN)
            return result if hex.tile.color == :green || !available_hex(entity, hex) || potential_tiles(entity, hex).empty?

            result + ['choose']
          end

          def choice_name
            'Copenhagen'
          end

          def choices
            { 'SJS' => 'Use SJS to build for free' }
          end

          def process_choose(action)
            raise GameError, 'Invalid choice' unless action.choice == 'SJS'

            @sjs = true
            @log << "#{action.entity.name} uses SJS to build in Copenhagen"
          end

          def pay_tile_cost!(entity, tile, rotation, hex, spender, cost, extra_cost)
            cost = 0 if @sjs && hex.id == @game.class::COPENHAGEN
            super
          end

          def legal_tile_rotation?(entity, hex, tile)
            return super if hex.tile.name != '403' || tile.name != '121'

            tile.exits.all? { |edge| hex.neighbors[edge] } &&
              tile.exits.intersect?(hex_neighbors(entity, hex) || []) &&
              (hex.tile.exits - tile.exits).empty?
          end

          def process_lay_tile(action)
            super
            if action.tile.name == '622'
              tokens = action.tile.cities.first.tokens.compact.select { |token| token.corporation == @game.sj }
              tokens.last.remove! if tokens.size > 1
            end
            @game.check_destinations!(action.entity)
          end
        end
      end
    end
  end
end
