# frozen_string_literal: true

module Engine
  module Game
    module G22Mars
      module Finance
        TAXES = { 60 => 10, 80 => 30, 100 => 50 }.freeze

        def stock_round
          Engine::Round::Stock.new(self, [
            G22Mars::Step::Priority,
            G22Mars::Step::PayTaxes,
            G22Mars::Step::BuySellParShares,
          ])
        end

        def show_game_cert_limit?(_player = nil)
          false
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
          @round.taxes = order.to_h { |player| [player, tax_due(player)] }
          collect_taxes!
        end

        def priority_cards(order)
          order.each_with_index.to_h { |player, index| [player, index + 1] }
        end

        def tax_due(player)
          player.shares_by_corporation.keys.sum { |corp| self.class::TAXES.fetch(player.percent_of(corp), 0) }
        end

        def collect_taxes!
          @round.taxes.keys.each do |player|
            tax = @round.taxes[player]
            return @round.goto_entity!(player) if tax > player.cash

            @round.taxes.delete(player)
            next if tax.zero?

            player.spend(tax, @bank)
            @log << "#{player.name} pays #{format_currency(tax)} in taxes"
          end
          @round.reset_entity_index!
        end

        def sold_out?(corporation)
          corporation.player_share_holders(corporate: true).values.sum == 100
        end

        def can_dump?(entity, bundle)
          return false if bundle.shares.uniq.size != bundle.shares.size
          return true unless bundle.presidents_share

          bundle.percent == entity.percent_of(bundle.corporation) && successor?(entity, bundle.corporation)
        end

        def successor?(entity, corporation)
          corporation.player_share_holders.any? { |player, percent| player != entity && percent >= 40 }
        end

        def can_sell_any?(player, step)
          player.shares_by_corporation.any? do |corp, shares|
            !shares.empty? && bundles_for_corporation(player, corp).any? { |bundle| step.can_sell?(player, bundle) }
          end
        end

        def issuable_shares(entity)
          return [] unless entity.corporation?

          entity.shares_by_corporation.keys.flat_map { |corp| bundles_for_corporation(entity, corp) }
        end
      end
    end
  end
end
