# frozen_string_literal: true

module Engine
  module Game
    module G22Mars
      module Finance
        def stock_round
          Engine::Round::Stock.new(self, [
            G22Mars::Step::Priority,
            Engine::Step::BuySellParShares,
          ])
        end

        def reorder_players(_order = nil); end

        def next_sr_player_order
          :bid
        end

        def player_card_rows(player)
          ['Priority card', @priority_cards ? @priority_cards[player].to_s : 'Hidden']
        end

        def resolve_priority!(bids)
          cards = @priority_cards || priority_cards(@players.sort_by { rand })
          order = bids.keys.sort_by { |p| [-(bids[p] + cards[p]), -bids[p]] }
          @players.replace(order + @players.select(&:bankrupt))
          @round.entities = order
          @priority_cards = priority_cards(order)
          order.each do |player|
            bid = bids[player]
            player.spend(bid, @bank) if bid.positive?
            @log << "#{player.name} bids #{format_currency(bid)} + card #{cards[player]} " \
                    "and receives priority card #{@priority_cards[player]}"
          end
        end

        def priority_cards(order)
          order.each_with_index.to_h { |player, index| [player, index + 1] }
        end

      end
    end
  end
end
